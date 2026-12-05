"""Fetch the Fabliaux TEI P5 files (TEI/) from the Fabliaux GitLab into ./upstream/ and record the revision.

    python scripts/fetch_upstream.py            # clone or update
    python scripts/fetch_upstream.py --print    # only print the upstream HEAD sha (no download)

Writes upstream.json: {"commit", "date", "ref", "web", "fetched_files"}, the provenance of the current data/.
"""
import argparse
import json
import subprocess
import sys

from fab_lib import ROOT, config

UP = ROOT / "upstream"


def git(*args, cwd=None):
    return subprocess.run(["git", *args], cwd=cwd, check=True, capture_output=True, text=True).stdout.strip()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--print", action="store_true", help="print the sha of the upstream ref and exit")
    args = ap.parse_args()
    cfg = config()
    ref = cfg["upstream_ref"]
    if args.print:
        out = git("ls-remote", cfg["upstream_git"], f"refs/heads/{ref}")
        print(out.split()[0] if out else "")
        return
    if not (UP / ".git").exists():
        UP.mkdir(exist_ok=True)
        git("clone", "--depth", "1", "--filter=blob:none", "--sparse", "--branch", ref, cfg["upstream_git"], str(UP))
    else:
        git("fetch", "--depth", "1", "origin", ref, cwd=UP)
        git("reset", "--hard", "FETCH_HEAD", cwd=UP)
    git("sparse-checkout", "set", cfg["upstream_dir"], cwd=UP)
    commit = git("rev-parse", "HEAD", cwd=UP)
    date = git("show", "-s", "--format=%cs", commit, cwd=UP)  # committer date, YYYY-MM-DD
    files = sorted(p.name for p in (UP / cfg["upstream_dir"]).glob("*.xml"))
    meta = {"commit": commit, "date": date, "ref": ref, "web": cfg["upstream_web"], "files": len(files)}
    (ROOT / "upstream.json").write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
    print(f"upstream {commit[:10]} ({date}): {len(files)} files", file=sys.stderr)


if __name__ == "__main__":
    main()
