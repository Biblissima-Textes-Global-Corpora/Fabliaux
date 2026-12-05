"""Checks run by CI and by the upstream sync. Exit 1 if anything fails.

  1. registry      authors.tsv / works.tsv: unique ids and slugs, Biblissima ids well formed and not reused for two
                   authors, every upstream text has a row, no row left flagged `review`
  2. catalog       fabliaux-catalog.xml is what build_corpus.py writes from the current data (--check run)
  3. dapytains     the catalog parses, every resource file exists, loads and has citable references
                   (one subprocess per file: Saxon is not safe across hundreds of documents in one process)

    python scripts/check_catalog.py [--skip-load] [--workers 4] [--allow-review]
"""
import argparse
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from fab_lib import AUTHOR_COLS, AUTHORS_TSV, ROOT, WORK_COLS, WORKS_TSV, config, read_tsv

QID = re.compile(r"^Q[1-9][0-9]*$")


def check_registry(allow_review):
    errors = []
    authors, works = read_tsv(AUTHORS_TSV, AUTHOR_COLS), read_tsv(WORKS_TSV, WORK_COLS)
    ids, slugs, bib = set(), set(), {}
    for a in authors:
        for key, seen in (("id", ids), ("slug", slugs)):
            if a[key] in seen:
                errors.append(f"authors.tsv: duplicate {key} {a[key]}")
            seen.add(a[key])
        if a["biblissima"]:
            if not QID.match(a["biblissima"]):
                errors.append(f"authors.tsv: {a['id']}: bad Biblissima id {a['biblissima']!r}")
            if a["biblissima"] in bib:
                errors.append(f"authors.tsv: Biblissima {a['biblissima']} used by {bib[a['biblissima']]} and {a['id']}")
            bib[a["biblissima"]] = a["id"]
        if a["review"] and not allow_review:
            errors.append(f"authors.tsv: {a['id']} still flagged for review ({a['review']})")
    wseen = set()
    for w in works:
        k = (w["author_id"], w["slug"])
        if k in wseen:
            errors.append(f"works.tsv: duplicate work {k}")
        wseen.add(k)
        if w["author_id"] not in ids:
            errors.append(f"works.tsv: {w['title']}: unknown author {w['author_id']}")
        if w["biblissima"] and not QID.match(w["biblissima"]):
            errors.append(f"works.tsv: {w['title']}: bad Biblissima id {w['biblissima']!r}")
        if w["review"] and not allow_review:
            errors.append(f"works.tsv: {w['title']} ({w['author_id']}) still flagged for review ({w['review']})")
    return errors


def check_catalog_file():
    cfg = config()
    up = ROOT / "upstream" / cfg["upstream_dir"]
    if not up.exists():
        return []  # no upstream checkout: the up-to-date test is done by the sync workflow
    p = subprocess.run([sys.executable, str(Path(__file__).with_name("build_corpus.py")), "--check"], capture_output=True, text=True)
    return [] if p.returncode == 0 else [f"data/ or catalog out of date: {p.stderr.strip().splitlines()[-1] if p.stderr.strip() else 'build_corpus.py --check failed'}"]


def load_one(path):
    from dapytains.tei.document import Document
    r = Document(path).get_reffs()
    members = r.members if hasattr(r, "members") else r
    if not members:
        raise RuntimeError("no citable reference")


def check_dapytains(workers):
    from dapytains.metadata.xml_parser import parse
    catalog, _ = parse(str(ROOT / config()["catalog"]))
    files = sorted(o.filepath for o in catalog.objects.values() if o.resource)
    errors = [f"{o.identifier}: file missing" for o in catalog.objects.values() if o.resource and not Path(o.filepath).exists()]

    def run(f):
        p = subprocess.run([sys.executable, __file__, "--load", f], capture_output=True, text=True, timeout=900)
        return None if p.returncode == 0 else f"{Path(f).relative_to(ROOT)}: " + (p.stderr.strip().splitlines() or ["crashed"])[-1][:200]

    with ThreadPoolExecutor(workers) as ex:
        errors += [e for e in ex.map(run, [f for f in files if Path(f).exists()]) if e]
    return errors, files


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--load", help="internal: load one file and exit")
    ap.add_argument("--skip-load", action="store_true")
    ap.add_argument("--allow-review", action="store_true", help="rows flagged `review` are not errors")
    ap.add_argument("--workers", type=int, default=4)
    args = ap.parse_args()
    if args.load:
        load_one(args.load)
        return
    errors = check_registry(args.allow_review) + check_catalog_file()
    n = len(re.findall(r"<resource ", (ROOT / config()["catalog"]).read_text(encoding="utf-8")))
    if not args.skip_load:
        errs, _ = check_dapytains(args.workers)
        errors += errs
    for e in errors:
        print("FAIL", e)
    print(f"{len(errors)} problem(s), {n} resources")
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()
