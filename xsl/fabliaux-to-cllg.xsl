<?xml version="1.0" encoding="UTF-8"?>
<!--
  fabliaux-to-cllg.xsl - Fabliaux TEI P5 (gitlab.huma-num.fr/fabliaux, directory TEI; one file per manuscript witness)
  -> CLLG TEI profile (schema/cllg-tei.rng + schema/cllg-tei.sch.xml), Dapytains-ready.

  XSLT 2.0 (Saxon-HE / saxonche).

    saxon -xsl:xsl/fabliaux-to-cllg.xsl -s:TEI/Estula_BnF-837.xml -o:out.xml registry=registry/registry.xml

  Principles
  * The text is the Fabliaux edition. Nothing is rewritten, only re-tagged. Tokens (w, pc) are unwrapped; blanks between
    tokens follow w/@join and the punctuation, apostrophes and hyphens. Lemma / POS are not in the source.
  * Edition vs base text. The source encodes editorial work as <choice><orig/><reg/></choice> (graphy, punctuation,
    capitals, u/v, i/j), <corr>/<sic>, <ex>, <supplied>, <surplus>, <space type="degl"/> (word division of the
    manuscript) and <subst>/<del>/<add>. The profile has none of the first ones, so
      <choice><orig>u</orig><reg>v</reg></choice>   becomes
      <seg type="choice"><seg type="base-text" subtype="orig">u</seg><seg type="edition" subtype="reg">v</seg></seg>
    "edition" is the reading of the editor, "base-text" the reading of the manuscript. xsl/fabliaux-reading-view.xsl
    turns the result into a pure "edition" or a pure "base-text" reading.
  * The sourceDesc of the source lists every manuscript of the corpus. Only the witness of the file (type="main") and the
    other witnesses of the same fabliau are kept, as <bibl type="witness|other-witness">, with locus, shelfmark and the
    Biblissima / Arlima / Jonas / IIIF links of the manuscript.
  * A <citeStructure> addresses the verse lines (l/@n, unique in each file). head, prose and notes stay in the text.
-->
<xsl:stylesheet version="2.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xs="http://www.w3.org/2001/XMLSchema"
  xmlns:tei="http://www.tei-c.org/ns/1.0" xmlns="http://www.tei-c.org/ns/1.0"
  xmlns:bfm="https://fabliaux.example/ns/convert"
  exclude-result-prefixes="xs tei bfm">

  <xsl:output method="xml" encoding="UTF-8" indent="no"/>
  <xsl:strip-space elements="tei:teiHeader tei:fileDesc tei:titleStmt tei:editionStmt tei:publicationStmt tei:sourceDesc
    tei:msDesc tei:msIdentifier tei:msContents tei:msItem tei:history tei:additional tei:seriesStmt tei:profileDesc tei:textDesc tei:textClass tei:keywords tei:revisionDesc tei:encodingDesc
    tei:respStmt tei:licence tei:creation tei:langUsage tei:castList tei:list tei:sp"/>

  <!-- ===== parameters ===== -->
  <xsl:param name="registry" select="''"/>            <!-- registry/registry.xml (written by scripts/build_corpus.py) -->
  <xsl:param name="upstream-web" select="'https://gitlab.huma-num.fr/fabliaux/public/fabliaux-textes-diffusion'"/>
  <xsl:param name="upstream-ref" select="'main'"/>
  <xsl:param name="upstream-commit" select="''"/>
  <xsl:param name="conversion-date" select="format-date(current-date(), '[Y0001]-[M01]-[D01]')"/>
  <xsl:param name="namespace" select="'froLit'"/>      <!-- CTS-like namespace of the identifiers -->

  <xsl:variable name="X" select="'http://www.w3.org/XML/1998/namespace'"/>
  <xsl:variable name="reg" select="if ($registry != '' and doc-available($registry)) then doc($registry)/* else ()"/>
  <xsl:variable name="hdr" select="/tei:TEI/tei:teiHeader"/>
  <!-- BFM identifier = file name without extension (title[@type='formal'] is shared by the volumes of a text) -->
  <xsl:variable name="bfmid" select="if (base-uri(/) != '') then replace(tokenize(base-uri(/), '/')[last()], '\.xml$', '')
                                     else normalize-space(($hdr/tei:fileDesc/tei:titleStmt/tei:title[@type='formal'])[1])"/>
  <xsl:variable name="entry" select="$reg/text[@id = $bfmid]"/>
  <xsl:variable name="author-entry" select="$reg/author[@id = $entry/@author]"/>
  <xsl:variable name="work-entry" select="$reg/work[@id = $entry/@work]"/>
  <xsl:variable name="bib-url" select="'https://data.biblissima.fr/entity/'"/>
  <xsl:variable name="blocks" select="('div','ab','p','sp','lg','list')"/>
  <xsl:variable name="code" select="substring-before(concat($bfmid, '_'), '_')"/>

  <!-- token glue. A token is w or pc. Its reading = what the editor reads (no orig / sic / abbr). -->
  <xsl:function name="bfm:reading" as="xs:string">
    <xsl:param name="w" as="element()?"/>
    <xsl:sequence select="normalize-space(string-join($w//text()[not(ancestor::tei:orig or ancestor::tei:sic or ancestor::tei:abbr or ancestor::tei:del)], ''))"/>
  </xsl:function>
  <xsl:function name="bfm:glued-after" as="xs:boolean">
    <xsl:param name="w" as="element()?"/>
    <xsl:sequence select="exists($w) and ($w/@join = ('right', 'both') or matches(bfm:reading($w), '[''’]$|^-$'))"/>
  </xsl:function>
  <xsl:function name="bfm:glued-before" as="xs:boolean">
    <xsl:param name="w" as="element()?"/>
    <xsl:sequence select="exists($w) and ($w/@join = ('left', 'both') or matches(bfm:reading($w), '^([,.]|\.\.\.|…|-.*)$'))"/>
  </xsl:function>

  <!-- ===================================================================== -->
  <!-- document                                                               -->
  <!-- ===================================================================== -->
  <xsl:template match="/tei:TEI">
    <xsl:variable name="edition">
      <div type="edition" xml:lang="{(tei:teiHeader/tei:profileDesc/tei:langUsage/tei:language/@ident, 'fro')[1]}">
        <xsl:if test="$entry/@urn"><xsl:attribute name="n" select="$entry/@urn"/></xsl:if>
        <xsl:apply-templates select="tei:text/tei:body/node()"/>
      </div>
    </xsl:variable>
    <TEI>
      <xsl:copy-of select="@xml:lang"/>
      <xsl:apply-templates select="tei:teiHeader">
        <xsl:with-param name="edition" select="$edition/tei:div" tunnel="yes"/>
      </xsl:apply-templates>
      <text>
        <xsl:copy-of select="tei:text/@xml:lang"/>
        <xsl:apply-templates select="tei:text/node()[following-sibling::tei:body][not(self::tei:front)]"/>
        <body>
          <xsl:apply-templates select="tei:text/tei:front"/>
          <xsl:copy-of select="$edition"/>
          <xsl:apply-templates select="tei:text/tei:back"/>
        </body>
        <xsl:apply-templates select="tei:text/node()[preceding-sibling::tei:body][not(self::tei:back)]"/>
      </text>
    </TEI>
  </xsl:template>

  <!-- text/pb|cb before body: keep; front / back become divs -->
  <xsl:template match="tei:text/tei:front | tei:text/tei:back">
    <div type="{local-name()}">
      <xsl:apply-templates select="@xml:id | @xml:lang | node()"/>
    </div>
  </xsl:template>
  <xsl:template match="tei:text/tei:front/tei:*[self::tei:pb or self::tei:cb or self::tei:milestone]"><xsl:call-template name="plain"/></xsl:template>

  <!-- ===================================================================== -->
  <!-- header                                                                 -->
  <!-- ===================================================================== -->
  <xsl:template match="tei:teiHeader">
    <xsl:param name="edition" tunnel="yes"/>
    <teiHeader xml:lang="fr">
      <fileDesc>
        <titleStmt>
          <xsl:apply-templates select="tei:fileDesc/tei:titleStmt/tei:title"/>
          <xsl:apply-templates select="tei:fileDesc/tei:titleStmt/tei:author"/>
          <xsl:apply-templates select="tei:fileDesc/tei:editionStmt/tei:respStmt"/>
          <xsl:apply-templates select="tei:fileDesc/tei:titleStmt/tei:funder"/>
        </titleStmt>
        <xsl:apply-templates select="tei:fileDesc/tei:extent"/>
        <publicationStmt>
          <xsl:apply-templates select="tei:fileDesc/tei:publicationStmt/tei:publisher"/>
          <xsl:if test="tei:fileDesc/tei:publicationStmt/tei:address">
            <pubPlace><xsl:value-of select="string-join(tei:fileDesc/tei:publicationStmt/tei:address/tei:addrLine[not(matches(., '^(Tél|Mèl)'))], ', ')"/></pubPlace>
          </xsl:if>
          <xsl:if test="$entry/@urn"><idno type="cts-urn"><xsl:value-of select="$entry/@urn"/></idno></xsl:if>
          <xsl:apply-templates select="tei:fileDesc/tei:publicationStmt/tei:idno"/>
          <!-- trace of the original BFM interface and of the upstream file -->
          <xsl:for-each select="tei:fileDesc/tei:publicationStmt/tei:idno[@type='bfm']">
            <ref type="bfm-interface" target="{normalize-space(.)}">Interface BFM (catalogue)</ref>
          </xsl:for-each>
          <ref type="bfm-source" target="{$upstream-web}/-/blob/{$upstream-ref}/TEI/{$bfmid}.xml">Source TEI P5 (GitLab Huma-Num)</ref>
          <ref type="bfm-tei-txm" target="{$upstream-web}/-/blob/{$upstream-ref}/TEI-TXM/{$bfmid}.xml">TEI-TXM (mots)</ref>
          <ref type="project" target="https://ciham.cnrs.fr/fabliaux/">Projet Fabliaux</ref>
          <date type="conversion" when="{$conversion-date}"/>
          <xsl:apply-templates select="tei:fileDesc/tei:publicationStmt/tei:availability"/>
        </publicationStmt>
        <sourceDesc>
          <xsl:apply-templates select="tei:fileDesc/tei:sourceDesc/tei:msDesc"/>
          <xsl:apply-templates select="tei:profileDesc/tei:creation"/>
        </sourceDesc>
      </fileDesc>
      <encodingDesc>
        <xsl:for-each select="tei:fileDesc/tei:editionStmt/tei:edition">
          <p>Édition : <xsl:value-of select="normalize-space(.)"/></p>
        </xsl:for-each>
        <xsl:for-each select="tei:fileDesc/tei:seriesStmt/tei:ab">
          <p><xsl:value-of select="normalize-space(.)"/></p>
        </xsl:for-each>
        <p>Conversion : ce fichier est dérivé du fichier TEI P5 du projet Fabliaux (<xsl:value-of select="$upstream-web"/>, branche <xsl:value-of select="$upstream-ref"/><xsl:if test="$upstream-commit != ''">, révision <xsl:value-of select="$upstream-commit"/></xsl:if>) par xsl/fabliaux-to-cllg.xsl. Le texte n'est pas modifié. Les mots (w) et signes de ponctuation (pc) ne sont pas conservés comme éléments ; les blancs sont reconstruits d'après w/@join.</p>
        <p>Édition et texte de base : les choix éditoriaux sont explicités par seg/@type. seg[@type='choice'] regroupe seg[@type='edition'] (lecture de l'éditeur : reg, corr) et seg[@type='base-text'] (lecture du manuscrit : orig, sic). seg[@type='ex'] marque les lettres d'une abréviation résolue ; space[@type='degl'] marque une séparation de mots du manuscrit (déglutination) que l'édition ne reproduit pas ; supplied et surplus signalent ce que l'éditeur a ajouté ou jugé superflu.</p>
        <xsl:call-template name="refsDecl"><xsl:with-param name="edition" select="$edition"/></xsl:call-template>
        <xsl:call-template name="classDecl"/>
      </encodingDesc>
      <profileDesc>
        <xsl:apply-templates select="tei:profileDesc/tei:langUsage"/>
        <xsl:call-template name="particDesc"/>
      </profileDesc>
      <revisionDesc>
        <xsl:apply-templates select="tei:revisionDesc/tei:change"/>
        <change when="{$conversion-date}">Conversion vers le profil CLLG / Dapytains (xsl/fabliaux-to-cllg.xsl).</change>
      </revisionDesc>
    </teiHeader>
  </xsl:template>

  <xsl:template match="tei:titleStmt/tei:title">
    <title>
      <xsl:copy-of select="@type | @xml:lang"/>
      <xsl:if test="@type='main' and $work-entry/@biblissima != ''">
        <xsl:attribute name="ref" select="concat($bib-url, $work-entry/@biblissima)"/>
      </xsl:if>
      <xsl:value-of select="normalize-space(.)"/>
    </title>
  </xsl:template>

  <xsl:template match="tei:titleStmt/tei:author">
    <xsl:variable name="lines" select="for $l in tokenize(string(.), '\n') return normalize-space($l)[. != '']"/>
    <author>
      <xsl:variable name="refs" as="xs:string*" select="(
         if ($author-entry/@biblissima != '') then concat($bib-url, $author-entry/@biblissima) else (),
         $lines[position() gt 1][matches(., '^https?://')])"/>
      <xsl:if test="exists($refs)"><xsl:attribute name="ref" select="string-join($refs, ' ')"/></xsl:if>
      <xsl:value-of select="$lines[1]"/>
    </author>
  </xsl:template>
  <xsl:template match="tei:titleStmt/tei:editor | tei:titleStmt/tei:funder">
    <xsl:element name="{local-name()}"><xsl:value-of select="normalize-space(.)"/></xsl:element>
  </xsl:template>
  <xsl:template match="tei:editionStmt/tei:respStmt">
    <respStmt><xsl:copy-of select="@xml:id"/>
      <xsl:apply-templates select="tei:resp"/>
      <xsl:apply-templates select="tei:name"/>
    </respStmt>
  </xsl:template>
  <xsl:template match="tei:respStmt/tei:resp"><resp><xsl:copy-of select="@xml:id"/><xsl:value-of select="normalize-space(.)"/></resp></xsl:template>
  <xsl:template match="tei:respStmt/tei:name"><name><xsl:copy-of select="@xml:id | @type"/><xsl:value-of select="normalize-space(.)"/></name></xsl:template>

  <xsl:template match="tei:fileDesc/tei:extent">
    <extent><xsl:apply-templates select="node()" mode="hdr"/></extent>
  </xsl:template>
  <xsl:template match="tei:num" mode="hdr"><num><xsl:copy-of select="@xml:id"/><xsl:value-of select="."/></num></xsl:template>
  <xsl:template match="text()" mode="hdr"><xsl:value-of select="replace(., '\s+', ' ')"/></xsl:template>

  <xsl:template match="tei:publicationStmt/tei:publisher">
    <publisher><xsl:value-of select="normalize-space(.)"/></publisher>
  </xsl:template>
  <xsl:template match="tei:publicationStmt/tei:idno">
    <idno type="{@type}"><xsl:value-of select="normalize-space(.)"/></idno>
  </xsl:template>
  <xsl:template match="tei:availability">
    <availability>
      <xsl:copy-of select="@status"/>
      <xsl:apply-templates select="tei:licence | tei:p"/>
    </availability>
  </xsl:template>
  <xsl:template match="tei:licence">
    <licence><xsl:copy-of select="@target"/><xsl:apply-templates select="node()" mode="lic"/></licence>
  </xsl:template>
  <xsl:template match="tei:ab" mode="lic"><ab><xsl:copy-of select="@type | @subtype"/><xsl:apply-templates select="node()" mode="lic"/></ab></xsl:template>
  <xsl:template match="tei:label | tei:bibl" mode="lic"><xsl:element name="{local-name()}"><xsl:apply-templates select="node()" mode="lic"/></xsl:element></xsl:template>
  <xsl:template match="text()" mode="lic"><xsl:value-of select="replace(., '\s+', ' ')"/></xsl:template>
  <xsl:template match="tei:availability/tei:p"><p><xsl:apply-templates select="node()" mode="lic"/></p></xsl:template>
  <xsl:template match="tei:ref" mode="lic"><ref target="{@target}"><xsl:apply-templates select="node()" mode="lic"/></ref></xsl:template>

  <!-- msDesc -> bibl (manuscript of this file, and the other witnesses of the same fabliau) -->
  <xsl:template match="tei:msDesc">
    <bibl type="{if (@type = 'main') then 'witness' else 'other-witness'}" xml:id="ms-{bfm:slug(@xml:id)}">
      <xsl:for-each select="tei:msIdentifier/tei:settlement"><name type="settlement"><xsl:value-of select="normalize-space(.)"/></name></xsl:for-each>
      <xsl:for-each select="tei:msIdentifier/tei:repository"><name type="repository"><xsl:value-of select="normalize-space(.)"/></name></xsl:for-each>
      <xsl:for-each select="tei:msIdentifier/tei:idno[not(@type)]"><idno type="shelfmark"><xsl:value-of select="normalize-space(.)"/></idno></xsl:for-each>
      <xsl:for-each select="tei:msContents/tei:msItem[starts-with(@xml:id, concat($code, '_'))]">
        <title><xsl:value-of select="normalize-space(tei:title)"/></title>
        <xsl:for-each select="tei:locus"><biblScope unit="folio"><xsl:value-of select="normalize-space(.)"/></biblScope></xsl:for-each>
      </xsl:for-each>
      <xsl:for-each select="tei:history/tei:origin">
        <date><xsl:copy-of select="@notBefore | @notAfter"/><xsl:value-of select="normalize-space(tei:p)"/></date>
      </xsl:for-each>
      <xsl:for-each select="tei:msIdentifier/tei:idno[@type='URI'][matches(normalize-space(.), '^https?://')]">
        <ref type="{bfm:slug((@n, @subtype)[1])}" target="{normalize-space(.)}"><xsl:value-of select="(@n, @subtype)[1]"/></ref>
      </xsl:for-each>
    </bibl>
  </xsl:template>

  <!-- profileDesc/creation (not in the profile) -> a bibl of the composition of the work -->
  <xsl:template match="tei:creation">
    <bibl type="composition">
      <xsl:for-each select="tei:name"><author><xsl:value-of select="normalize-space(.)"/></author></xsl:for-each>
      <xsl:for-each select="tei:title"><title><xsl:copy-of select="@type | @xml:lang"/><xsl:value-of select="normalize-space(.)"/></title></xsl:for-each>
      <xsl:for-each select="tei:date">
        <date>
          <xsl:copy-of select="@type | @n"/>
          <xsl:choose>
            <!-- CLLG schematron: @when cannot sit with @notBefore / @notAfter; the BFM midpoint goes to @when-iso -->
            <xsl:when test="@notBefore or @notAfter"><xsl:copy-of select="@notBefore | @notAfter"/><xsl:if test="@when"><xsl:attribute name="when-iso" select="@when"/></xsl:if></xsl:when>
            <xsl:otherwise><xsl:copy-of select="@when"/></xsl:otherwise>
          </xsl:choose>
          <xsl:value-of select="normalize-space(.)"/></date>
      </xsl:for-each>
      <xsl:for-each select="tei:idno[@type='INV']"><idno type="inventory"><xsl:value-of select="normalize-space(.)"/></idno></xsl:for-each>
      <xsl:for-each select="tei:idno[@type='URI'][matches(normalize-space(.), '^https?://')]"><ref type="{bfm:slug((@n, 'uri')[1])}" target="{normalize-space(.)}"><xsl:value-of select="(@n, 'uri')[1]"/></ref></xsl:for-each>
      <xsl:for-each select="tei:region"><note type="{@type}"><xsl:value-of select="normalize-space(.)"/></note></xsl:for-each>
    </bibl>
  </xsl:template>

  <xsl:template match="tei:encodingDesc/tei:projectDesc/tei:p">
    <p><xsl:apply-templates select="node()" mode="proj"/></p>
  </xsl:template>
  <xsl:template match="tei:address" mode="proj"><xsl:value-of select="string-join(tei:addrLine, ', ')"/></xsl:template>
  <xsl:template match="tei:name" mode="proj"><name><xsl:copy-of select="@type"/><xsl:value-of select="normalize-space(.)"/></name></xsl:template>
  <xsl:template match="text()" mode="proj"><xsl:value-of select="replace(., '\s+', ' ')"/></xsl:template>
  <xsl:template match="tei:editorialDecl/tei:p">
    <p><xsl:apply-templates select="node()" mode="lic"/></p>
  </xsl:template>

  <xsl:template match="tei:langUsage">
    <langUsage>
      <xsl:for-each select="tei:language">
        <language ident="{@ident}"><xsl:copy-of select="@usage"/><xsl:value-of select="normalize-space(.)"/></language>
      </xsl:for-each>
    </langUsage>
  </xsl:template>
  <xsl:template match="tei:revisionDesc/tei:change">
    <change><xsl:copy-of select="@who | @n"/><xsl:if test="@when"><xsl:attribute name="when" select="substring(@when, 1, 10)"/></xsl:if><xsl:value-of select="normalize-space(.)"/></change>
  </xsl:template>

  <!-- textDesc / textClass keywords -> classDecl taxonomy -->
  <xsl:template name="classDecl">
    <xsl:variable name="cats" as="element()*">
      <xsl:for-each select="$hdr/tei:profileDesc/tei:textClass/tei:keywords/tei:term">
        <category xml:id="fab-{@type}-{bfm:slug(.)}" n="{@type}"><catDesc><xsl:value-of select="normalize-space(.)"/></catDesc></category>
      </xsl:for-each>
    </xsl:variable>
    <xsl:variable name="desc" as="element()*">
      <xsl:for-each select="$hdr/tei:profileDesc/tei:textDesc/*">
        <category xml:id="bfm-textdesc-{local-name()}-{bfm:slug((@type, @mode)[1])}" n="{local-name()}"><catDesc><xsl:value-of select="(@type, @mode)[1]"/></catDesc></category>
      </xsl:for-each>
    </xsl:variable>
    <classDecl>
      <xsl:if test="$cats"><taxonomy xml:id="fab-textclass"><xsl:copy-of select="$cats"/></taxonomy></xsl:if>
      <xsl:if test="$desc"><taxonomy xml:id="bfm-textdesc"><xsl:copy-of select="$desc"/></taxonomy></xsl:if>
    </classDecl>
  </xsl:template>

  <!-- speakers: sp/@who must point to an xml:id (CLLG schematron) -->
  <xsl:template name="particDesc">
    <xsl:variable name="whos" select="/tei:TEI/tei:text//tei:sp/@who/normalize-space(.)[. != '']"/>
    <xsl:if test="exists($whos)">
      <particDesc>
        <listPerson type="speakers">
          <xsl:for-each select="distinct-values(for $w in $whos return bfm:who-id($w))">
            <xsl:variable name="id" select="."/>
            <person xml:id="{$id}"><persName><xsl:value-of select="($whos[bfm:who-id(.) = $id])[1]"/></persName></person>
          </xsl:for-each>
        </listPerson>
      </particDesc>
    </xsl:if>
  </xsl:template>

  <xsl:function name="bfm:slug" as="xs:string">
    <xsl:param name="s" as="xs:string?"/>
    <xsl:sequence select="lower-case(replace(replace(normalize-unicode(normalize-space($s), 'NFD'), '\p{M}', ''), '[^A-Za-z0-9]+', '-'))"/>
  </xsl:function>
  <xsl:function name="bfm:who-id" as="xs:string">
    <xsl:param name="s" as="xs:string"/>
    <xsl:sequence select="concat('sp-', replace(bfm:slug($s), '^-+|-+$', ''))"/>
  </xsl:function>

  <!-- ===================================================================== -->
  <!-- citeStructure: verse lines (l/@n, unique in the file), reached through the edition div -->
  <!-- ===================================================================== -->
  <xsl:template name="refsDecl">
    <xsl:param name="edition"/>
    <xsl:variable name="ls" select="$edition//tei:l[@n]"/>
    <refsDecl>
      <citeStructure match="/TEI/text/body/div[@type='edition']/descendant::l" unit="line"
        use="{if (exists($ls) and count(distinct-values($ls/@n)) = count($ls) and not($ls/@n[matches(., '[.\s'']')])) then '@n' else 'position()'}"/>
    </refsDecl>
  </xsl:template>

  <!-- ===================================================================== -->
  <!-- body                                                                   -->
  <!-- ===================================================================== -->
  <!-- default for elements that exist in the profile: copy, with the attributes of the profile -->
  <xsl:template name="plain">
    <xsl:element name="{local-name()}">
      <xsl:apply-templates select="@*"/>
      <xsl:apply-templates select="node()"/>
    </xsl:element>
  </xsl:template>

  <xsl:template match="tei:*">
    <xsl:call-template name="plain"/>
  </xsl:template>

  <!-- attributes -->
  <xsl:template match="@*"/>
  <xsl:template match="@xml:id | @n | @rend | @style | @xml:space | @corresp | @facs | @resp | @cert | @type | @subtype
                       | @part | @org | @sample | @break | @ed | @unit | @place | @quantity | @extent | @when | @from | @to
                       | @notBefore | @notAfter | @target | @anchored | @status | @scheme">
    <xsl:copy/>
  </xsl:template>
  <xsl:template match="@xml:lang"><xsl:attribute name="xml:lang" select="if (. = 'AN') then 'xno' else if (. = 'gr') then 'grc' else if (. = 'lat') then 'la' else if (. = 'fra') then 'fr' else if (. = 'AN') then 'xno' else ."/></xsl:template>
  <xsl:template match="@who">
    <xsl:attribute name="who" select="concat('#', bfm:who-id(normalize-space(.)))"/>
  </xsl:template>
  <!-- the profile has a closed list for these -->
  <xsl:template match="tei:gap/@reason">
    <xsl:attribute name="reason" select="
      if (. = ('lost','illegible','lacuna','omitted','damage')) then .
      else if (. = ('déchirure')) then 'damage'
      else if (. = ('unreadable')) then 'illegible'
      else 'omitted'"/>
  </xsl:template>
  <xsl:template match="tei:gap/@unit">
    <xsl:attribute name="unit" select="if (. = 'lines') then 'line' else if (. = 'chars') then 'char' else ."/>
  </xsl:template>
  <xsl:template match="tei:supplied/@reason">
    <xsl:attribute name="reason" select="if (. = ('lost','omitted')) then . else if (. = ('mot_omis','mots_omis')) then 'omitted' else 'lost'"/>
  </xsl:template>
  <xsl:template match="tei:unclear/@reason">
    <xsl:attribute name="reason" select="if (. = ('illegible','inaudible','faded','background_noise','eccentric_ductus')) then . else 'illegible'"/>
  </xsl:template>
  <xsl:template match="tei:gap/@rend | tei:gap/@resp | tei:gap/@instant | tei:supplied/@instant | tei:supplied/@source | tei:supplied/@resp"><xsl:copy/></xsl:template>

  <!-- tokens and sentences are unwrapped -->
  <!-- line numbers like 3950.b become 3950b: a "." in @n would clash with the citation delimiter -->
  <xsl:template match="tei:lb[matches(@n, '^[0-9]+\.[a-z]$')]">
    <lb n="{replace(@n, '\.', '')}"><xsl:copy-of select="@* except @n"/></lb>
  </xsl:template>

  <xsl:template match="tei:w | tei:pc | tei:s | tei:c[not(@rend)]">
    <xsl:apply-templates select="node()"/>
  </xsl:template>
  <xsl:template match="tei:c"><seg type="c"><xsl:apply-templates select="@rend | node()"/></seg></xsl:template>

  <!-- spacing between tokens -->
  <xsl:template match="text()[not(normalize-space())]">
    <xsl:variable name="prev" select="(preceding-sibling::*[1]/descendant-or-self::*[self::tei:w or self::tei:pc])[last()]"/>
    <xsl:variable name="next" select="(following-sibling::*[1]/descendant-or-self::*[self::tei:w or self::tei:pc])[1]"/>
    <xsl:choose>
      <xsl:when test="empty(preceding-sibling::node()) or empty(following-sibling::node())"/>
      <xsl:when test="bfm:glued-after($prev) or bfm:glued-before($next)"/>
      <xsl:when test="exists($prev) and (preceding-sibling::node()[1] is $prev/ancestor-or-self::*[parent::* is current()/parent::*]) and exists($next)"><xsl:text> </xsl:text></xsl:when>
      <xsl:otherwise><xsl:text> </xsl:text></xsl:otherwise>
    </xsl:choose>
  </xsl:template>
  <xsl:template match="text()[normalize-space()]">
    <xsl:value-of select="replace(., '\s+', ' ')"/>
  </xsl:template>

  <!-- direct speech and quotations -->
  <xsl:template match="tei:q">
    <quote type="speech">
      <xsl:if test="@type"><xsl:attribute name="subtype" select="@type"/></xsl:if>
      <xsl:apply-templates select="@* except @type | node()"/>
    </quote>
  </xsl:template>
  <xsl:template match="tei:quote"><quote><xsl:apply-templates select="@* | node()"/></quote></xsl:template>
  <xsl:template match="tei:emph"><hi rend="emph"><xsl:apply-templates select="@* except @rend | node()"/></hi></xsl:template>

  <!-- editorial work: edition vs base text -->
  <xsl:template match="tei:choice">
    <seg type="choice">
      <xsl:apply-templates select="tei:corr | tei:reg | tei:expan | tei:ex | tei:sic | tei:orig | tei:abbr | text()[normalize-space()]" mode="choice"/>
    </seg>
  </xsl:template>
  <xsl:template match="tei:corr | tei:reg | tei:expan" mode="choice"><xsl:apply-templates select="."/></xsl:template>
  <xsl:template match="tei:sic | tei:orig" mode="choice"><xsl:apply-templates select="."/></xsl:template>
  <xsl:template match="tei:abbr" mode="choice"><seg type="base-text"><xsl:apply-templates select="@* | node()"/></seg></xsl:template>
  <xsl:template match="tei:ex" mode="choice"><xsl:apply-templates select="."/></xsl:template>
  <xsl:template match="text()" mode="choice"><xsl:apply-templates select="."/></xsl:template>
  <xsl:template match="tei:corr | tei:reg | tei:expan">
    <seg type="edition">
      <xsl:attribute name="subtype" select="local-name()"/>
      <xsl:apply-templates select="@xml:id | @resp | @cert | @source | @rend | @n"/>
      <xsl:if test="@type"><xsl:attribute name="ana" select="concat('#', bfm:slug(@type))"/></xsl:if>
      <xsl:apply-templates select="node()"/>
    </seg>
  </xsl:template>
  <xsl:template match="tei:sic | tei:orig">
    <seg type="base-text">
      <xsl:attribute name="subtype" select="local-name()"/>
      <xsl:apply-templates select="@xml:id | @resp | @cert | @source | @rend | @n"/>
      <xsl:apply-templates select="node()"/>
    </seg>
  </xsl:template>
  <xsl:template match="tei:ex"><seg type="ex"><xsl:apply-templates select="node()"/></seg></xsl:template>
  <xsl:template match="tei:add"><seg type="add"><xsl:if test="@place"><xsl:attribute name="subtype" select="@place"/></xsl:if><xsl:apply-templates select="node()"/></seg></xsl:template>
  <xsl:template match="tei:subst"><seg type="subst"><xsl:apply-templates select="@xml:id | node()"/></seg></xsl:template>
  <xsl:template match="tei:damage"><seg type="damage"><xsl:apply-templates select="@xml:id | node()"/></seg></xsl:template>
  <xsl:template match="tei:soCalled | tei:mentioned | tei:cit">
    <seg type="{local-name()}"><xsl:apply-templates select="@xml:id | @xml:lang | @rend | node()"/></seg>
  </xsl:template>
  <xsl:template match="tei:rs"><name type="rs"><xsl:apply-templates select="@xml:id | @key | node()"/></name></xsl:template>
  <xsl:template match="tei:placeName"><name type="place"><xsl:apply-templates select="@xml:id | node()"/></name></xsl:template>

  <!-- seg already in the BFM file: keep its type -->
  <xsl:template match="tei:seg"><seg><xsl:apply-templates select="@* | node()"/></seg></xsl:template>

  <!-- stage directions -->
  <xsl:template match="tei:stage[parent::tei:div or parent::tei:sp or parent::tei:body or parent::tei:front or parent::tei:back]">
    <p rend="stage"><xsl:apply-templates select="@xml:id | @xml:lang | node()"/></p>
  </xsl:template>
  <xsl:template match="tei:stage"><seg type="stage"><xsl:apply-templates select="@xml:id | @xml:lang | node()"/></seg></xsl:template>

  <!-- cast list -->
  <xsl:template match="tei:castList"><list type="castList"><xsl:apply-templates select="node()"/></list></xsl:template>
  <xsl:template match="tei:castItem"><item><xsl:apply-templates select="@xml:id | node()"/></item></xsl:template>

  <!-- anchors, pointers, figures -->
  <xsl:template match="tei:anchor"><milestone unit="anchor"><xsl:apply-templates select="@xml:id | @n"/></milestone></xsl:template>
  <xsl:template match="tei:ptr"><ref><xsl:apply-templates select="@type | @target"/></ref></xsl:template>
  <xsl:template match="tei:figure">
    <figure>
      <xsl:apply-templates select="@xml:id | @n | @rend"/>
      <xsl:for-each select="tei:graphic">
        <ab type="graphic"><ref type="graphic" target="{@url}"><xsl:value-of select="normalize-space(../tei:figDesc)"/></ref></ab>
      </xsl:for-each>
      <xsl:apply-templates select="* except (tei:graphic, tei:figDesc)"/>
    </figure>
  </xsl:template>

  <!-- p inside p (nested BFM paragraphs) -->
  <xsl:template match="tei:p[ancestor::tei:p or ancestor::tei:ab]">
    <seg type="p"><xsl:apply-templates select="@xml:id | @n | @rend | @xml:lang | node()"/></seg>
  </xsl:template>
</xsl:stylesheet>
