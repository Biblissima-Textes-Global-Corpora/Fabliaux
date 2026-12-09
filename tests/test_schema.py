"""The fixture conversion and the committed corpus must satisfy the Biblissima RNG and Schematron rules."""
import pytest
from lxml import etree

from conftest import ROOT
import validate


@pytest.fixture(scope="module")
def rng():
    return validate.load_rng()


def test_fixture_is_valid(estula, rng):
    assert rng.validate(etree.ElementTree(estula)), rng.error_log


def test_committed_corpus_is_valid(rng):
    files = sorted((ROOT / "data").rglob("*.xml"))
    assert files, "data/ is empty"
    bad = [str(f.relative_to(ROOT)) for f in files if not rng.validate(etree.parse(str(f)))]
    assert not bad, bad[:10]


def test_fixture_satisfies_the_schematron(estula, tmp_path):
    f = tmp_path / "estula.xml"
    f.write_bytes(etree.tostring(estula))
    assert validate.Schematron().check(f) == []
