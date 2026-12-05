# Fabliaux → Dapytains / CLLG corpus

The TEI P5 texts of the [Fabliaux project](https://ciham.cnrs.fr/fabliaux/) (Base de français médiéval, ENS de Lyon / IHRIM),
converted to the CLLG TEI profile (`schema/cllg-tei.rng`, `schema/cllg-tei.sch.xml`) and organised as a
[Dapytains](https://github.com/distributed-text-services/dapytains) corpus, with
[Biblissima](https://data.biblissima.fr) identifiers for authors, works and manuscripts when available.

- Source: <https://gitlab.huma-num.fr/fabliaux/public/fabliaux-textes-diffusion> (`TEI/`), commit recorded in `upstream.json`.
- Output: `data/<author>/<work>/<author>.<work>.<manuscript>.xml` (279 texts: 201 fabliaux in 279 manuscript witnesses),
  described by `fabliaux-catalog.xml` (author → work → witness).
- URNs: `urn:cts:froLit:<author>.<work>.<manuscript>`, e.g. `urn:cts:froLit:anonyme.estula.bnf-837`.

## What a file is

One source file is **one fabliau in one manuscript** (`Estula_BnF-837.xml`). In the catalog the fabliau is the work and
the manuscripts are its versions. The header keeps, for the manuscript of the file, shelfmark, folios, date and the
Biblissima / Arlima / Jonas / facsimile / IIIF links (`bibl type="witness"`), and for the other manuscripts of the same
fabliau the same data (`bibl type="other-witness"`). Page images (`pb/@facs`) are kept.

## Links back to the source

`publicationStmt` keeps the BFM interface page (`ref type="bfm-interface"`, `http://catalog.bfm-corpus.org/fabliaux/<id>`),
the GitLab source file (`bfm-source`), the TEI-TXM version (`bfm-tei-txm`), the project page, the BFM identifier and the DOI.

## Edition and base text

The sources record the editor's choices with `choice` (`orig`/`reg` for letters, punctuation, capitals, u/v, i/j;
`sic`/`corr`; `ex` for resolved abbreviations). The CLLG profile has none of these, so both readings are kept:

```xml
<seg type="choice">
  <seg type="base-text" subtype="orig">u</seg>
  <seg type="edition" subtype="reg">v</seg>
</seg>
```

An empty `orig` is a punctuation mark the editor adds; `<space type="degl"/>` is a word division of the manuscript the
edition does not keep. `xsl/fabliaux-reading-view.xsl` (param `reading` = `edition` | `base-text`) produces a single
reading: `del` is dropped in both, `supplied` and `ex` only in the base text, `surplus` only in the edition.
Tokens (`w`, `pc`) are unwrapped; blanks are rebuilt from `w/@join`, apostrophes, hyphens and punctuation.

Citation: verse lines (`l/@n`, unique in each file) through `citeStructure`
(`/TEI/text/body/div[@type='edition']/descendant::l`). Headings, notes and prose stay in the text, without reference.

## Biblissima registry

`registry/authors.tsv` and `registry/works.tsv` are curated by hand. Columns `biblissima` (Q id), `method` and `review`
(`new`, `candidates:Q…|Q…`, `searched:no-match`). The source gives a Jonas / IdRef link for most authors, kept in
`author/@ref`; works have no Biblissima id in the source. `scripts/lookup_biblissima.py` fills new rows only for an
exact label match of a person who lived when the text was composed (±50 years); everything ambiguous stays in `review`.

## Commands

```
pip install -r requirements.txt
python scripts/fetch_upstream.py          # sparse clone into upstream/, writes upstream.json
python scripts/lookup_biblissima.py       # new authors / works
python scripts/build_corpus.py            # convert, rebuild fabliaux-catalog.xml (--check: dry run)
python scripts/check_fidelity.py          # converted text == source text
python scripts/validate.py data --quiet   # RNG + Schematron
python scripts/check_catalog.py           # registry lint, up-to-date check, Dapytains load
hooktest fabliaux-catalog.xml
pytest tests
```

## GitHub workflows

- `ci.yml`: catalog check, RNG/Schematron, HookTest.
- `schema.yml`: pytest (XSL unit tests, schema validity).
- `update.yml`: weekly cron (Monday 04:17 UTC) and manual run; fetches the source, converts, checks and opens a pull
  request when something changed. The conversion date is the date of the source commit: builds are deterministic.

## Licence

All texts are distributed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/), as in the source
(see `availability` in each header).
