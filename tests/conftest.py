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
    """convert(path, xsl='fabliaux-to-cllg.xsl', **params) -> lxml root"""
    from lxml import etree
    p, xp = saxon

    def run(src, xsl="fabliaux-to-cllg.xsl", **params):
        ex = xp.compile_stylesheet(stylesheet_file=str(ROOT / "xsl" / xsl))
        defaults = {"registry": (ROOT / "registry" / "registry.xml").as_uri(), "namespace": "froLit",
                    "conversion-date": "2026-12-03"} if xsl == "fabliaux-to-cllg.xsl" else {}
        for k, v in {**defaults, **params}.items():
            ex.set_parameter(k, p.make_string_value(v))
        return etree.fromstring(ex.transform_to_string(source_file=str(src)).encode())

    return run


@pytest.fixture(scope="session")
def estula(convert):
    return convert(ROOT / "tests" / "fixtures" / "Estula_BnF-837.xml")
