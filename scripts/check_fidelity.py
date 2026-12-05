"""The conversion must not change the text. For every upstream file, compare the text of <text> (blanks removed)
with the text of the converted file; report the first difference.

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


def squeeze(path):
    root = etree.parse(str(path)).getroot()
    text = root.find(T + "text")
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
