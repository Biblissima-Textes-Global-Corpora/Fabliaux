"""Build the Dapytains corpus from the Fabliaux TEI P5 files (one file per manuscript witness).

    python scripts/fetch_upstream.py
    python scripts/build_corpus.py [--upstream upstream/TEI] [--workers 4] [--only roland,cnn] [--check]

  1. reads the header of every upstream file                      (fab_lib.read_header)
  2. completes registry/authors.tsv and registry/works.tsv        (new author / work -> a row to curate)
  3. writes registry/registry.xml, the lookup table given to the stylesheet
  4. converts every file with xsl/fabliaux-convert.xsl, then xsl/biblissima/adapters/Fabliaux-to-biblissima.xsl
                                                                  -> data/<author>/<work>/<author>.<work>.<version>.xml
  5. writes the Dapytains collection file                          -> fabliaux-catalog.xml
  6. removes the data files of texts that are gone upstream

Output only depends on upstream content, the registry and the stylesheet (the conversion date is the date of the
upstream commit), so a run without upstream change rewrites nothing. --check writes nothing and exits 1 if
anything would change.
"""
import argparse
import json
import sys
import xml.etree.ElementTree as ET
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from fab_lib import (AUTHORS_TSV, AUTHOR_COLS, ROOT, WORKS_TSV, WORK_COLS, config, read_header, read_tsv, slug, write_tsv)

XSL = ROOT / "xsl" / "fabliaux-convert.xsl"                                   # stage 1: Fabliaux TEI -> corpus TEI
PROFILE_XSL = ROOT / "xsl" / "biblissima" / "adapters" / "Fabliaux-to-biblissima.xsl"  # stage 2: Biblissima profile
REGISTRY_XML = ROOT / "registry" / "registry.xml"
DCT = "http://purl.org/dc/terms/"
BIB = "https://textes.biblissima.fr"
XMLNS = "http://www.w3.org/XML/1998/namespace"


# ---------------------------------------------------------------- registry
def sync_registry(texts):
    """Add the missing authors / works to the TSV registries. Returns (authors, works, added).
    An author is identified by the slug of its name, a work by (author, fabliau code = file name before `_`)."""
    authors = read_tsv(AUTHORS_TSV, AUTHOR_COLS)
    works = read_tsv(WORKS_TSV, WORK_COLS)
    by_id = {a["id"]: a for a in authors}
    wkey = {(w["author_id"], w["code"]): w for w in works}
    wslugs = {(w["author_id"], w["slug"]) for w in works}
    added = []
    for t in texts:
        name = t["author_name"] or "Anonyme"
        aid = slug(name)
        t["author_key"] = aid
        if aid not in by_id:
            kind = "anonymous" if aid in ("anonyme", "anonymous") else "author"
            row = dict(id=aid, name=name, slug=aid, kind=kind, biblissima="", method="", review="" if kind == "anonymous" else "new")
            authors.append(row)
            by_id[aid] = row
            added.append(f"author {aid} ({name})")
        k = (aid, t["code"])
        if k not in wkey:
            s = slug(t["title"]) or slug(t["code"])
            while (aid, s) in wslugs:
                s += "-2"
            row = dict(author_id=aid, code=t["code"], title=t["title"], slug=s, biblissima="", method="", review="new")
            works.append(row)
            wkey[k] = row
            wslugs.add((aid, s))
            added.append(f"work {t['title']} ({aid})")
        t["work_row"] = wkey[k]
        t["author_row"] = by_id[aid]
    return authors, works, added


def version_id(t):
    return slug(t["witness"])


def urn(cfg, t):
    return f"urn:cts:{cfg['namespace']}:{t['author_row']['slug']}.{t['work_row']['slug']}.{version_id(t)}"


def data_path(cfg, t):
    a, w = t["author_row"]["slug"], t["work_row"]["slug"]
    return Path("data") / a / w / f"{a}.{w}.{version_id(t)}.xml"


def registry_xml(cfg, authors, works, texts):
    root = ET.Element("registry")
    for a in authors:
        ET.SubElement(root, "author", id=a["id"], slug=a["slug"], name=a["name"], biblissima=a["biblissima"])
    for w in works:
        ET.SubElement(root, "work", id=f"{w['author_id']}|{w['code']}", slug=w["slug"], title=w["title"],
                      biblissima=w["biblissima"])
    for t in texts:
        ET.SubElement(root, "text", id=t["id"], author=t["author_key"],
                      work=f"{t['work_row']['author_id']}|{t['work_row']['code']}",
                      urn=urn(cfg, t), file=str(data_path(cfg, t)))
    ET.indent(root, space="  ")
    return ET.tostring(root, encoding="unicode", xml_declaration=False) + "\n"


# ---------------------------------------------------------------- conversion
_proc = {}


def _executable():
    if "x" not in _proc:
        import saxonche
        p = saxonche.PySaxonProcessor(license=False)
        _proc["p"] = p
        xp = p.new_xslt30_processor()
        _proc["x"] = xp.compile_stylesheet(stylesheet_file=str(XSL))
        _proc["profile"] = xp.compile_stylesheet(stylesheet_file=str(PROFILE_XSL))
    return _proc["p"], _proc["x"], _proc["profile"]


def convert(job):
    src, params = job
    p, x, profile = _executable()
    for k, v in params.items():
        x.set_parameter(k, p.make_string_value(v))
    stage1 = p.parse_xml(xml_text=x.transform_to_string(source_file=str(src)))
    return profile.transform_to_string(xdm_node=stage1)


def write_if_changed(path, content, check, changed):
    path = Path(path)
    old = path.read_text(encoding="utf-8") if path.exists() else None
    if old != content:
        changed.append(str(path.relative_to(ROOT)) if path.is_absolute() else str(path))
        if not check:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content, encoding="utf-8")


# ---------------------------------------------------------------- catalog
def sub(parent, tag, text=None, **attrs):
    e = ET.SubElement(parent, tag, {k: v for k, v in attrs.items() if v is not None})
    if text is not None:
        e.text = text
    return e


def dct(parent, name, value, lang=None):
    if not value:
        return
    e = ET.SubElement(parent, f"{{{DCT}}}{name}")
    e.text = value
    if lang:
        e.set(f"{{{XMLNS}}}lang", lang)


def build_catalog(cfg, authors, works, texts):
    ET.register_namespace("dcterms", DCT)
    ET.register_namespace("biblissima", BIB)
    ns = cfg["namespace"]
    root = ET.Element("collection", identifier=f"urn:cts:{ns}")
    sub(root, "title", cfg["catalog_title"])
    members = sub(root, "members")
    used = set()

    def ident(cid):  # a Dapytains identifier must be unique in the catalog
        n, k = cid, 2
        while n in used:
            n, k = f"{cid}-{k}", k + 1
        used.add(n)
        return n

    by_author = {}
    for t in texts:
        by_author.setdefault(t["author_row"]["id"], {}).setdefault(t["work_row"]["slug"], []).append(t)
    for a in sorted(authors, key=lambda a: (a["kind"] == "anonymous", slug(a["name"]))):
        if a["id"] not in by_author:
            continue
        a_urn = f"urn:cts:{ns}:{a['slug']}"
        a_id = ident(a["biblissima"] or a_urn)
        ac = sub(members, "collection", identifier=a_id)
        sub(ac, "title", a["name"])
        dc = sub(ac, "dublinCore")
        dct(dc, "identifier", a_urn)
        if a["biblissima"]:
            dct(dc, "identifier", f"biblissima:{a['biblissima']}")
            dct(dc, "source", cfg["biblissima_entity"] + a["biblissima"])
        refs = sorted({t["author_ref"] for ts in by_author[a["id"]].values() for t in ts if t["author_ref"]})
        for r in refs:
            for u in r.split():
                dct(dc, "identifier", "idref:" + u.rstrip("/").rsplit("/", 1)[-1] if "idref.fr" in u else u)
        am = sub(ac, "members")
        for wslug, ts in sorted(by_author[a["id"]].items(), key=lambda kv: kv[1][0]["work_row"]["title"].lower()):
            w = ts[0]["work_row"]
            w_urn = f"{a_urn}.{w['slug']}"
            # the same Biblissima work can sit under two authors (Roman de la Rose): the second one keeps its URN
            w_id = ident(w["biblissima"] if w["biblissima"] and w["biblissima"] not in used else w_urn)
            wc = sub(am, "collection", identifier=w_id)
            sub(wc, "title", w["title"])
            dc = sub(wc, "dublinCore")
            dct(dc, "creator", a["name"])
            dct(dc, "identifier", w_urn)
            if w["biblissima"]:
                dct(dc, "identifier", f"biblissima:{w['biblissima']}")
                dct(dc, "source", cfg["biblissima_entity"] + w["biblissima"])
            wm = sub(wc, "members")
            for t in sorted(ts, key=lambda t: t["id"].lower()):
                rid = urn(cfg, t)
                rc = sub(wm, "resource", identifier=ident(rid), filepath=str(data_path(cfg, t)))
                sub(rc, "title", f"{t['title']} ({t['manuscript']})" if t["manuscript"] else t["title"])
                sub(rc, "description", t["cite"])
                dc = sub(rc, "dublinCore")
                dct(dc, "language", t["language"])
                dct(dc, "creator", a["name"])
                dct(dc, "identifier", f"fabliaux:{t['id']}")
                if t["doi"]:
                    dct(dc, "identifier", f"doi:{t['doi']}")
                dct(dc, "source", t["bfm_url"])
                dct(dc, "relation", f"{cfg['upstream_web']}/-/blob/{cfg['upstream_ref']}/{cfg['upstream_dir']}/{t['file']}")
                dct(dc, "created", t["compo"])
                dct(dc, "license", cfg["license"])
                dct(dc, "publisher", "Base de français médiéval, ENS de Lyon / UMR 5317 IHRIM, projet Fabliaux")
                for v in t["genre"]:
                    dct(dc, "subject", v)
                ext = sub(rc, "extensions")
                if t["manuscript"]:
                    e = ET.SubElement(ext, f"{{{BIB}}}witness")
                    e.text = t["manuscript"] + (f", {t['locus']}" if t["locus"] else "")
                    if t["ms_biblissima"]:  # the catalog schema allows no attribute on an extension element
                        ET.SubElement(ext, f"{{{BIB}}}witnessRef").text = cfg["biblissima_entity"] + t["ms_biblissima"]
                sub(rc, "parent", w_id)
    ET.indent(root, space="  ")
    return '<?xml version="1.0" encoding="UTF-8"?>\n' + ET.tostring(root, encoding="unicode") + "\n"


# ---------------------------------------------------------------- main
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--upstream", default=None, help="directory with the Fabliaux TEI P5 files")
    ap.add_argument("--workers", type=int, default=4)
    ap.add_argument("--only", default="", help="comma separated file ids (default: everything)")
    ap.add_argument("--check", action="store_true", help="write nothing; exit 1 if something would change")
    args = ap.parse_args()
    cfg = config()
    up = Path(args.upstream) if args.upstream else ROOT / "upstream" / cfg["upstream_dir"]
    meta = json.loads((ROOT / "upstream.json").read_text()) if (ROOT / "upstream.json").exists() else {}
    files = sorted(up.glob("*.xml"))
    if not files:
        sys.exit(f"no TEI file in {up}: run scripts/fetch_upstream.py")
    texts = [read_header(f) for f in files]
    ids = [t["id"] for t in texts]
    dup = {i for i in ids if ids.count(i) > 1}
    if dup:
        sys.exit(f"duplicate file ids: {sorted(dup)}")
    authors, works, added = sync_registry(texts)
    changed = []
    if added:
        print("new registry rows (curate registry/*.tsv, then run scripts/lookup_biblissima.py):", *added, sep="\n  ")
    if not args.check:
        write_tsv(AUTHORS_TSV, authors, AUTHOR_COLS)
        write_tsv(WORKS_TSV, works, WORK_COLS)
    write_if_changed(REGISTRY_XML, registry_xml(cfg, authors, works, texts), args.check, changed)
    only = {x for x in args.only.split(",") if x}
    params = {
        "registry": REGISTRY_XML.resolve().as_uri(),
        "upstream-web": cfg["upstream_web"],
        "upstream-ref": cfg["upstream_ref"],
        "upstream-commit": meta.get("commit", ""),
        "conversion-date": meta.get("date", "1970-01-01"),
        "namespace": cfg["namespace"],
    }
    todo = [t for t in texts if not only or t["id"] in only]
    if not args.check or True:
        with ProcessPoolExecutor(args.workers) as ex:
            for t, out in zip(todo, ex.map(convert, [(up / t["file"], params) for t in todo], chunksize=4)):
                write_if_changed(ROOT / data_path(cfg, t), out, args.check, changed)
    if not only:
        write_if_changed(ROOT / cfg["catalog"], build_catalog(cfg, authors, works, texts), args.check, changed)
        keep = {ROOT / data_path(cfg, t) for t in texts}
        for old in sorted((ROOT / "data").rglob("*.xml")) if (ROOT / "data").exists() else []:
            if old not in keep:
                changed.append(f"{old.relative_to(ROOT)} (removed)")
                if not args.check:
                    old.unlink()
        if not args.check:
            for d in sorted((ROOT / "data").rglob("*"), reverse=True):
                if d.is_dir() and not any(d.iterdir()):
                    d.rmdir()
    print(f"{len(texts)} texts, {len(changed)} file(s) {'would change' if args.check else 'written'}", file=sys.stderr)
    if args.check and changed:
        print(*changed[:50], sep="\n  ", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
