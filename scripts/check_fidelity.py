"""The conversion must not change the text of the edition. For every upstream file, compare the text of <text> (blanks
removed) with the text of the converted file; report the first difference. The source has both readings of each editorial
choice; the profile keeps one (reg, corr, expan), so orig, sic and abbr are left out of the source text when they are one half of a choice (a lone sic is the only reading).

    python scripts/check_fidelity.py [--upstream upstream/TEI] [--workers 4]

Only layout blanks differ on purpose: the tokens (w) are unwrapped and the blanks between them rebuilt.
"""
import argparse
import re
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from lxml import etree

from fab_lib import ROOT, T, config, read_header
from build_corpus import data_path, sync_registry


NOT_KEPT = {T + "orig", T + "sic", T + "abbr"}


def squeeze(path):
    root = etree.parse(str(path)).getroot()
    text = root.find(T + "text")
    for e in [e for e in text.iter() if e.tag in NOT_KEPT and e.getparent().tag == T + "choice"]:   # the other reading of a pair
        tail, parent = e.tail, e.getparent()
        if tail:
            prev = e.getprevious()
            if prev is not None: prev.tail = (prev.tail or "") + tail
            else: parent.text = (parent.text or "") + tail
        parent.remove(e)
    return re.sub(r"\s+", "", "".join(text.itertext()))


def compare(job):
    src, dst = job
    a, b = squeeze(src), squeeze(dst)
    if a == b:
        return None
    i = next((k for k, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))
    return f"{dst.name}: first difference at char {i}: {a[max(0, i - 20):i + 20]!r} != {b[max(0, i - 20):i + 20]!r}"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--upstream", default=None)
    ap.add_argument("--workers", type=int, default=4)
    args = ap.parse_args()
    cfg = config()
    up = Path(args.upstream) if args.upstream else ROOT / "upstream" / cfg["upstream_dir"]
    texts = [read_header(f) for f in sorted(up.glob("*.xml"))]
    sync_registry(texts)
    jobs = [(up / t["file"], ROOT / data_path(cfg, t)) for t in texts]
    with ProcessPoolExecutor(args.workers) as ex:
        errors = [e for e in ex.map(compare, jobs, chunksize=4) if e]
    print(*errors, sep="\n")
    print(f"{len(errors)} file(s) with a different text, {len(jobs)} compared")
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()
