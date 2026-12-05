from conftest import NS, ROOT


def x(tree, path):
    return tree.xpath(path, namespaces=NS)


def edition_text(tree):
    return "".join(x(tree, "//t:div[@type='edition']")[0].itertext())


def test_edition_div_carries_the_urn(estula):
    ed = x(estula, "//t:body/t:div[@type='edition']")
    assert len(ed) == 1 and ed[0].get("n") == "urn:cts:froLit:anonyme.estula.bnf-837"


def test_tokens_unwrapped(estula):
    assert not x(estula, "//t:w | //t:pc | //t:choice | //t:orig | //t:reg")


def test_orig_reg_become_base_text_and_edition(estula):
    ch = x(estula, "//t:seg[@type='choice'][t:seg[@subtype='reg']]")[0]
    assert ch.xpath("t:seg[@type='base-text']/@subtype", namespaces=NS) == ["orig"]
    assert ch.xpath("t:seg[@type='edition']/@subtype", namespaces=NS) == ["reg"]


def test_no_blank_inside_a_choice(estula):
    for ch in x(estula, "//t:seg[@type='choice']"):
        assert not [t for t in ch.xpath("text()") if t.strip() == "" and t != ""], "blank between the readings"


def test_punctuation_is_glued_to_the_previous_word(estula):
    text = edition_text(estula)
    assert " ," not in text and " ." not in text
    assert "mere," in text


def test_degl_space_is_kept_for_the_manuscript_reading(estula):
    assert x(estula, "//t:space[@type='degl']")


def test_verse_lines_and_citation(estula):
    assert len(x(estula, "//t:l[@n]")) == 9
    cs = x(estula, "//t:refsDecl/t:citeStructure")[0]
    assert cs.get("unit") == "line" and cs.get("use") == "@n"
    assert cs.get("match") == "/TEI/text/body/div[@type='edition']/descendant::l"


def test_witness_is_the_manuscript_of_the_file(estula):
    w = x(estula, "//t:sourceDesc/t:bibl[@type='witness']")[0]
    assert w.xpath("string(t:idno[@type='shelfmark'])", namespaces=NS) == "français 837"
    assert w.xpath("string(t:biblScope[@unit='folio'])", namespaces=NS).startswith("f.")
    assert any("data.biblissima.fr/entity/Q" in t for t in w.xpath("t:ref/@target", namespaces=NS))
    assert not x(estula, "//t:msDesc")


def test_links_back_to_the_project(estula):
    refs = {r.get("type"): r.get("target") for r in x(estula, "//t:publicationStmt/t:ref")}
    assert refs["bfm-interface"].startswith("http://catalog.bfm-corpus.org/fabliaux/")
    assert refs["bfm-source"].endswith("/TEI/Estula_BnF-837.xml")
    assert refs["project"] == "https://ciham.cnrs.fr/fabliaux/"
    assert any(u.startswith("urn:cts:froLit:") for u in x(estula, "//t:publicationStmt/t:idno/text()"))


def test_licence_is_cc_by_nc_sa_4(estula):
    assert x(estula, "//t:licence/@target") == ["http://creativecommons.org/licenses/by-nc-sa/4.0/"]


def test_output_is_deterministic(convert):
    from lxml import etree
    src = ROOT / "tests" / "fixtures" / "Estula_BnF-837.xml"
    assert etree.tostring(convert(src)) == etree.tostring(convert(src))


def test_reading_views(convert, estula, tmp_path):
    from lxml import etree
    f = tmp_path / "a.xml"
    f.write_bytes(etree.tostring(estula))
    ed = convert(f, "fabliaux-reading-view.xsl", reading="edition")
    bt = convert(f, "fabliaux-reading-view.xsl", reading="base-text")
    assert not x(ed, "//t:seg[@type='choice']") and not x(bt, "//t:seg[@type='choice']")
    e, b = edition_text(ed), edition_text(bt)
    assert "Il estoient jadis" in e.replace("  ", " ")
    assert "iadis" in b and "jadis" not in b
    assert "l’e stable" in b and "l’estable" in e and "e stable" not in e
