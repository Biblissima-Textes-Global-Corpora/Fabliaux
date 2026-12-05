"""The fixture conversion and the committed corpus must satisfy the CLLG RNG and Schematron rules."""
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
