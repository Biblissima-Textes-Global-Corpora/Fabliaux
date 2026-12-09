"""Validate converted files against the Biblissima TEI profile: RelaxNG (schema/biblissima.rng) and the Schematron
rules shipped with it (schema/biblissima.sch). Both are built from the ODD of the schema repository
(https://github.com/Biblissima-Textes-Global-Corpora/schema).

    python scripts/validate.py data/**/*.xml            # exit 1 if anything is invalid
    python scripts/validate.py --quiet data

The Schematron file only holds simple pattern / rule / assert|report constraints (plus two abstract-pattern
instances whose definition lives in the TEI ODD and is not needed here), so the rules are evaluated directly with
Saxon XPath instead of compiling the schema to XSLT.
"""
import argparse
import sys
from pathlib import Path

from lxml import etree

ROOT = Path(__file__).resolve().parent.parent
SCH_NS = {"s": "http://purl.oclc.org/dsdl/schematron"}
TEI_NS = "http://www.tei-c.org/ns/1.0"


def load_rng():
    return etree.RelaxNG(etree.parse(str(ROOT / "schema" / "biblissima.rng")))


def load_rules():
    """[(context, [(kind, test, message, role)], {let name: value})] from the .sch file."""
    sch = etree.parse(str(ROOT / "schema" / "biblissima.sch"))
    rules = []
    for rule in sch.iterfind(".//s:rule", SCH_NS):
        lets = {l.get("name"): l.get("value") for l in rule.iterfind("s:let", SCH_NS)}
        checks = []
        for c in rule:
            if not isinstance(c.tag, str):   # comments
                continue
            kind = etree.QName(c).localname
            if kind in ("assert", "report"):
                checks.append((kind, c.get("test"), " ".join("".join(c.itertext()).split()), c.get("role")))
        rules.append((rule.get("context"), checks, lets))
    return rules


class Schematron:
    def __init__(self):
        import saxonche
        self.proc = saxonche.PySaxonProcessor(license=False)
        self.rules = load_rules()

    def check(self, path):
        errors = []
        xp = self.proc.new_xpath_processor()
        xp.declare_namespace("tei", TEI_NS)
        doc = self.proc.parse_xml(xml_file_name=str(path))
        xp.set_context(xdm_item=doc)
        for context, checks, lets in self.rules:
            nodes = xp.evaluate(f"//({context})" if not context.startswith(("/", "(")) else context)  # context patterns are relative
            if nodes is None:
                continue
            for i in range(nodes.size):
                node = nodes.item_at(i)
                sub = self.proc.new_xpath_processor()
                sub.declare_namespace("tei", TEI_NS)
                sub.set_context(xdm_item=node)
                for kind, test, msg, role in checks:
                    # let variables are written $name in the tests
                    if lets:
                        pre = "".join(f"let ${n} := {e} return " for n, e in lets.items())
                        test = f"{pre}({test})"
                    if "current()" in test:  # XSLT function: the context node of the rule
                        test = "let $cur := . return " + test.replace("current()", "$cur")
                    ok = sub.effective_boolean_value(test)
                    if (kind == "assert" and not ok) or (kind == "report" and ok):
                        line = node.get_line_number() if hasattr(node, "get_line_number") else "?"
                        errors.append(f"{path}:{line}: [{kind}{'/' + role if role else ''}] {msg}")
        return errors


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("paths", nargs="+")
    ap.add_argument("--no-schematron", action="store_true")
    ap.add_argument("--quiet", action="store_true", help="only print the summary")
    ap.add_argument("--max", type=int, default=15, help="messages shown per file")
    args = ap.parse_args()
    files = []
    for p in args.paths:
        p = Path(p)
        files += sorted(p.rglob("*.xml")) if p.is_dir() else [p]
    rng = load_rng()
    sch = None if args.no_schematron else Schematron()
    bad = 0
    for f in files:
        errs = []
        doc = etree.parse(str(f))
        if not rng.validate(doc):
            errs += [f"{f}:{e.line}: [rng] {e.message} @ {e.path}" for e in rng.error_log]
        if sch:
            errs += sch.check(f)
        if errs:
            bad += 1
            if not args.quiet:
                print(f"INVALID {f} ({len(errs)} problem(s))")
                for e in errs[: args.max]:
                    print("   ", e)
    print(f"{len(files) - bad}/{len(files)} valid")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
