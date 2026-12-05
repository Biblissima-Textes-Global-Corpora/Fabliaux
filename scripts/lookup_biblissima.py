"""Find Biblissima identifiers (https://data.biblissima.fr) for the authors and works of registry/*.tsv.

    python scripts/lookup_biblissima.py              # rows flagged `new`
    python scripts/lookup_biblissima.py --retry      # also rows that had no match
    python scripts/lookup_biblissima.py --verify     # check that the identifiers already in the registry still exist

Only unambiguous matches are written (`method` = auto:...). Anything else is left empty with `review` =
`candidates:Q..|Q..` for a person to decide, and the catalog is still built (with the BFM identifier only).

  author  Biblissima person (P2 = Q168) whose label, once its dates are removed, equals the BFM name, and who
          lived when the texts were composed (birth / death vs the composition dates of the BFM header, 50 years
          of margin): a homonym of another century is never accepted
  work    Biblissima work   (P2 = Q282950) whose label equals the title and whose author (P354) is the author
          of the BFM text; for anonymous texts a title match alone is only proposed, never written
"""
import argparse
import json
import re
import sys
import time
import urllib.parse
import urllib.request

from pathlib import Path

from fab_lib import (AUTHOR_COLS, AUTHORS_TSV, ROOT, WORK_COLS, WORKS_TSV, config, read_header, read_tsv, slug,
                     write_tsv)

PERSON, WORK = "Q168", "Q282950"


class Wikibase:
    def __init__(self, api):
        self.api = api
        self.cache = {}

    def call(self, **params):
        params["format"] = "json"
        url = self.api + "?" + urllib.parse.urlencode(params)
        for attempt in range(4):
            try:
                req = urllib.request.Request(url, headers={"User-Agent": "fabliaux-dapytains-registry/1.0"})
                with urllib.request.urlopen(req, timeout=40) as r:
                    return json.load(r)
            except Exception as e:  # network hiccup: retry, then give up on this row
                last = e
                time.sleep(2 * (attempt + 1))
        print(f"  ! {last}", file=sys.stderr)
        return {}

    def entities(self, ids):
        need = [i for i in ids if i not in self.cache]
        for k in range(0, len(need), 40):
            d = self.call(action="wbgetentities", ids="|".join(need[k:k + 40]), props="labels|claims", languages="fr|en|la")
            for i, e in d.get("entities", {}).items():
                self.cache[i] = e
        return [self.cache[i] for i in ids if i in self.cache and "missing" not in self.cache[i]]

    def search(self, text, limit=10):
        d = self.call(action="wbsearchentities", search=text, language="fr", limit=limit, type="item")
        time.sleep(0.15)
        return self.entities([x["id"] for x in d.get("search", [])])


def claim_ids(e, prop):
    return [c["mainsnak"]["datavalue"]["value"]["id"] for c in e.get("claims", {}).get(prop, [])
            if c["mainsnak"].get("datavalue", {}).get("value", {}).get("id")]


def label(e):
    for lang in ("fr", "en", "la"):
        if lang in e.get("labels", {}):
            return e["labels"][lang]["value"]
    return ""


def year(e, prop):
    for c in e.get("claims", {}).get(prop, []):
        t = c["mainsnak"].get("datavalue", {}).get("value", {})
        m = re.match(r"^[+-](\d{4})", t.get("time", "")) if isinstance(t, dict) else None
        if m:
            return int(m.group(1))
    return None


def composition_years(up):
    """{BFM author id: (earliest notBefore, latest notAfter)} from the headers of the upstream files."""
    out = {}
    for f in sorted(Path(up).glob("*.xml")):
        h = read_header(f)
        try:
            lo, hi = int(h["compo_notBefore"][:4]), int(h["compo_notAfter"][:4])
        except ValueError:
            continue
        a = slug(h["author_name"] or "Anonyme")
        out[a] = (min(lo, out.get(a, (lo, hi))[0]), max(hi, out.get(a, (lo, hi))[1]))
    return out


def lived_then(e, span, margin=50):
    """True when the person can have written texts composed within span = (not before, not after)."""
    if not span:
        return True
    born, died = year(e, "P57"), year(e, "P62")
    return (born is None or born <= span[1] + margin) and (died is None or died >= span[0] - margin)


def norm(s, article=True):
    s = slug(re.sub(r"\(.*?\)", "", s))
    return re.sub(r"^(le|la|les|li|l|un|une)-", "", s) if article else s


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--retry", action="store_true", help="look again at rows without match")
    ap.add_argument("--verify", action="store_true", help="only check the identifiers already there")
    ap.add_argument("--upstream", default=str(ROOT / "upstream" / config()["upstream_dir"]),
                    help="Fabliaux TEI P5 files, for the composition dates (the check is skipped without them)")
    args = ap.parse_args()
    wb = Wikibase(config()["biblissima_api"])
    authors, works = read_tsv(AUTHORS_TSV, AUTHOR_COLS), read_tsv(WORKS_TSV, WORK_COLS)

    if args.verify:
        rows = [("author", a["id"], a["biblissima"], PERSON) for a in authors if a["biblissima"]]
        rows += [("work", w["title"], w["biblissima"], WORK) for w in works if w["biblissima"]]
        bad = 0
        for kind, name, q, nature in rows:
            es = wb.entities([q])
            if not es or nature not in claim_ids(es[0], "P2"):
                bad += 1
                print(f"WARN {kind} {name}: {q} missing or not a {'person' if nature == PERSON else 'work'}")
            time.sleep(0.05)
        print(f"{len(rows) - bad}/{len(rows)} identifiers verified")
        return

    spans = composition_years(args.upstream) if Path(args.upstream).exists() else {}
    todo = lambda r: r["review"] == "new" or (args.retry and r["method"] == "searched:no-match" and not r["biblissima"])
    n_auth = n_work = 0
    for a in authors:
        if a["kind"] == "anonymous" or a["biblissima"] or not todo(a):
            continue
        cands = [e for e in wb.search(a["name"]) if PERSON in claim_ids(e, "P2")]
        cands = [e for e in cands if lived_then(e, spans.get(a["id"]))]
        exact = [e for e in cands if norm(label(e), False) == norm(a["name"], False)]
        if len(exact) == 1:
            a.update(biblissima=exact[0]["id"], method="auto:label", review="")
            n_auth += 1
        elif exact or cands:
            a.update(review="candidates:" + "|".join(e["id"] for e in (exact or cands)[:5]))
        else:
            a.update(method="searched:no-match", review="")
    by_id = {a["id"]: a for a in authors}
    for w in works:
        if w["biblissima"] or not todo(w):
            continue
        a = by_id.get(w["author_id"], {})
        cands = [e for e in wb.search(w["title"]) if WORK in claim_ids(e, "P2") and norm(label(e)) == norm(w["title"])]
        if a.get("biblissima"):
            ok = [e for e in cands if a["biblissima"] in claim_ids(e, "P354")]
            if len(ok) == 1:
                w.update(biblissima=ok[0]["id"], method="auto:title+author", review="")
                n_work += 1
                continue
        if cands and not any(claim_ids(e, "P354") and a.get("biblissima") not in claim_ids(e, "P354") for e in cands):
            w.update(review="candidates:" + "|".join(e["id"] for e in cands[:5]))  # a human decides
        else:
            w.update(method="searched:no-match", review="")
    write_tsv(AUTHORS_TSV, authors, AUTHOR_COLS)
    write_tsv(WORKS_TSV, works, WORK_COLS)
    left = [r for r in authors + works if r["review"]]
    print(f"{n_auth} author(s), {n_work} work(s) matched; {len(left)} row(s) left to review")


if __name__ == "__main__":
    main()
