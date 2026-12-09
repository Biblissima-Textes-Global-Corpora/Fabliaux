import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

NS = {"t": "http://www.tei-c.org/ns/1.0"}


@pytest.fixture(scope="session")
def saxon():
    import saxonche
    p = saxonche.PySaxonProcessor(license=False)
    return p, p.new_xslt30_processor()


@pytest.fixture(scope="session")
def convert(saxon):
    """convert(path, stage=2, **params) -> lxml root. Stage 1 is xsl/fabliaux-convert.xsl, stage 2 adds the Biblissima
    profile (xsl/biblissima/adapters/Fabliaux-to-biblissima.xsl), as scripts/build_corpus.py does."""
    from lxml import etree
    p, xp = saxon
    s1 = xp.compile_stylesheet(stylesheet_file=str(ROOT / "xsl" / "fabliaux-convert.xsl"))
    s2 = xp.compile_stylesheet(stylesheet_file=str(ROOT / "xsl" / "biblissima" / "adapters" / "Fabliaux-to-biblissima.xsl"))

    def run(src, stage=2, **params):
        defaults = {"registry": (ROOT / "registry" / "registry.xml").as_uri(), "namespace": "froLit",
                    "conversion-date": "2026-12-03"}
        for k, v in {**defaults, **params}.items():
            s1.set_parameter(k, p.make_string_value(v))
        out = s1.transform_to_string(source_file=str(src))
        if stage == 2:
            out = s2.transform_to_string(xdm_node=p.parse_xml(xml_text=out))
        return etree.fromstring(out.encode())

    return run


@pytest.fixture(scope="session")
def estula(convert):
    return convert(ROOT / "tests" / "fixtures" / "Estula_BnF-837.xml")
