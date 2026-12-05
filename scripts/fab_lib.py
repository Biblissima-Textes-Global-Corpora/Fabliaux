"""Shared helpers: configuration (corpus.json), Fabliaux header reading, slugs, registry TSV files."""
import csv
import json
import re
import unicodedata
from pathlib import Path

from lxml import etree

ROOT = Path(__file__).resolve().parent.parent
TEI = "http://www.tei-c.org/ns/1.0"
XML = "http://www.w3.org/XML/1998/namespace"
T = "{%s}" % TEI

AUTHORS_TSV = ROOT / "registry" / "authors.tsv"
WORKS_TSV = ROOT / "registry" / "works.tsv"
AUTHOR_COLS = ["id", "name", "slug", "kind", "biblissima", "method", "review"]
WORK_COLS = ["author_id", "code", "title", "slug", "biblissima", "method", "review"]


def config():
    return json.loads((ROOT / "corpus.json").read_text(encoding="utf-8"))


def slug(s):
    s = unicodedata.normalize("NFD", s or "")
    s = "".join(c for c in s if unicodedata.category(c) != "Mn")
    return re.sub(r"[^a-z0-9]+", "-", s.lower()).strip("-")


def clean_name(s):
    """'Jean d'Antioche (traducteur)' -> 'Jean d'Antioche'."""
    return re.sub(r"\s+", " ", re.sub(r"\(.*?\)", "", s or "")).strip()


def read_tsv(path, cols):
    if not path.exists():
        return []
    with open(path, encoding="utf-8", newline="") as f:
        return [{c: (r.get(c) or "") for c in cols} for r in csv.DictReader(f, delimiter="\t")]


def write_tsv(path, rows, cols):
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=cols, delimiter="\t", lineterminator="\n")
        w.writeheader()
        for r in rows:
            w.writerow({c: r.get(c, "") for c in cols})


def text(e):
    return " ".join("".join(e.itertext()).split()) if e is not None else ""


def prefix(stem):
    """Fabliau code of a witness file: 'Estula_BnF-837' -> 'Estula'."""
    return stem.split("_")[0]


def witness_id(stem):
    """Manuscript part of the file name: 'Estula_BnF-837' -> 'BnF-837'."""
    return stem.split("_", 1)[1] if "_" in stem else stem


def author_parts(a):
    """(name, [URLs / identifiers]) of a titleStmt/author whose text is 'Name\n  http://jonas...\n  http://idref...'."""
    lines = [" ".join(l.split()) for l in "".join(a.itertext()).splitlines()]
    lines = [l for l in lines if l]
    return (lines[0] if lines else ""), lines[1:]


def read_header(path):
    """Metadata of one Fabliaux TEI P5 file (one manuscript witness of one text), from its teiHeader only."""
    for _, h in etree.iterparse(str(path), tag=T + "teiHeader", events=("end",)):
        ns = {"t": TEI, "xml": XML}
        stem = Path(path).stem
        titles = {t.get("type"): text(t) for t in h.findall("t:fileDesc/t:titleStmt/t:title", ns)}
        a = h.find("t:fileDesc/t:titleStmt/t:author", ns)
        name, refs = author_parts(a) if a is not None else ("", [])
        pub = {i.get("type"): text(i) for i in h.findall("t:fileDesc/t:publicationStmt/t:idno", ns)}
        cite = h.find("t:fileDesc/t:publicationStmt//t:ab[@type='how_to_cite']/t:bibl", ns)
        main = h.find("t:fileDesc/t:sourceDesc/t:msDesc[@type='main']", ns)
        ms = ""
        if main is not None:
            ms = " ".join(text(main.find("t:msIdentifier/" + k, ns)) for k in ("t:repository", "t:idno") if main.find("t:msIdentifier/" + k, ns) is not None)
        msbib = main.find("t:msIdentifier/t:idno[@n='Biblissima']", ns) if main is not None else None
        item = main.find("t:msContents/t:msItem[@xml:id='%s']/t:locus" % stem, ns) if main is not None else None
        creation = h.find("t:profileDesc/t:creation", ns)
        date = creation.find("t:date", ns) if creation is not None else None
        lang = h.find("t:profileDesc/t:langUsage/t:language", ns)
        return {
            "file": Path(path).name,
            "id": stem,
            "code": prefix(stem),
            "witness": witness_id(stem),
            "title": titles.get("main", ""),
            "author_name": clean_name(name),
            "author_ref": " ".join(refs),
            "bfm_url": pub.get("bfm", ""),
            "doi": pub.get("doi", ""),
            "language": lang.get("ident") if lang is not None else "fro",
            "cite": text(cite),
            "manuscript": ms,
            "ms_biblissima": text(msbib).rsplit("/", 1)[-1] if msbib is not None else "",
            "locus": text(item) if item is not None else "",
            "compo": text(date),
            "compo_notBefore": date.get("notBefore", "") if date is not None else "",
            "compo_notAfter": date.get("notAfter", "") if date is not None else "",
            "genre": [text(t) for t in h.findall("t:profileDesc/t:textClass/t:keywords/t:term[@type='genre']", ns)],
            "corpus": text(h.find("t:fileDesc/t:seriesStmt/t:ab[@type='souscorpus']", ns)),
        }
    raise ValueError(f"{path}: no teiHeader")
