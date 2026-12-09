from conftest import NS, ROOT


def x(tree, path):
    return tree.xpath(path, namespaces=NS)


def edition_text(tree):
    return "".join(x(tree, "//t:div[@type='edition']")[0].itertext())


def test_edition_div_and_citation(estula):
    ed = x(estula, "//t:body/t:div[@type='edition']")
    assert len(ed) == 1 and ed[0].get("{http://www.w3.org/XML/1998/namespace}lang") == "fro"


def test_tokens_unwrapped(estula):
    assert not x(estula, "//t:w | //t:pc | //t:choice")


def test_one_reading_per_editorial_choice(estula):
    """The editor's reading is kept under its own tag; the manuscript's half of a pair is not."""
    assert x(estula, "//t:reg")
    assert not x(estula, "//t:orig | //t:abbr | //t:seg")
    assert not x(estula, "//t:sic[following-sibling::t:corr or preceding-sibling::t:corr]")
    assert "jadis" in edition_text(estula).replace("  ", " ") and "iadis" not in edition_text(estula)


def test_stage_one_keeps_both_readings_in_tei(convert):
    """Before the profile is applied the pairs are still choice/orig|reg: nothing is encoded with seg."""
    stage1 = convert(ROOT / "tests" / "fixtures" / "Estula_BnF-837.xml", stage=1)
    assert x(stage1, "//t:choice[t:orig and t:reg]")
    assert not x(stage1, "//t:seg[@type='choice' or @type='edition' or @type='base-text']")


def test_punctuation_is_glued_to_the_previous_word(estula):
    text = edition_text(estula)
    assert " ," not in text and " ." not in text
    assert "mere," in text


def test_manuscript_word_divisions_are_not_kept(estula):
    assert not x(estula, "//t:space[@type='degl']")
    assert "l’estable" in edition_text(estula) and "e stable" not in edition_text(estula)


def test_verse_lines_and_citation(estula):
    assert len(x(estula, "//t:l[@n]")) == 9
    cs = x(estula, "//t:refsDecl/t:citeStructure")[0]
    assert cs.get("unit") == "line" and cs.get("use") == "@n"
    assert cs.get("match") == "/TEI/text/body/div[@type='edition']/descendant::l"


def test_source_description_is_the_manuscript_of_the_file(estula):
    b = x(estula, "//t:sourceDesc/t:bibl")[0]
    assert b.xpath("string(t:biblScope[@unit='folio'])", namespaces=NS).startswith("f.")
    assert not x(estula, "//t:msDesc")


def test_link_to_the_bfm_catalogue(estula):
    assert any(u.startswith("http://catalog.bfm-corpus.org/fabliaux/") for u in x(estula, "//t:publicationStmt/t:idno/text()"))


def test_licence_is_cc_by_nc_sa_4(estula):
    assert x(estula, "//t:licence/@target") == ["http://creativecommons.org/licenses/by-nc-sa/4.0/"]


def test_output_is_deterministic(convert):
    from lxml import etree
    src = ROOT / "tests" / "fixtures" / "Estula_BnF-837.xml"
    assert etree.tostring(convert(src)) == etree.tostring(convert(src))
