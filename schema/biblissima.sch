<?xml version='1.0' encoding='UTF-8'?>
<schema xmlns="http://purl.oclc.org/dsdl/schematron" queryBinding="xslt2">
   <title>ISO Schematron rules</title>
   <!-- This file generated 2026-12-09T12:53:25Z by 'extract-isosch.xsl'. -->
   <!-- ********************* -->
   <!-- namespaces, declared: -->
   <!-- ********************* -->

   <!-- ********************* -->
   <!-- namespaces, implicit: -->
   <!-- ********************* -->
   <ns prefix="tei" uri="http://www.tei-c.org/ns/1.0"/>
   <!-- ************ -->
   <!-- constraints: -->
   <!-- ************ -->

   <pattern id="bib-header-core-1">
      <rule context="tei:teiHeader/tei:fileDesc">
         <assert test="tei:publicationStmt and tei:sourceDesc">fileDesc exige publicationStmt et sourceDesc. / fileDesc needs publicationStmt and sourceDesc.</assert>
      </rule>
   </pattern>
              
   <pattern id="bib-header-core-2">
      <rule context="tei:teiHeader">
         <assert test="tei:encodingDesc and tei:profileDesc and tei:revisionDesc">teiHeader exige encodingDesc, profileDesc et revisionDesc. / teiHeader needs encodingDesc, profileDesc and revisionDesc.</assert>
      </rule>
   </pattern>
              
   <pattern id="bib-header-core-1">
      <rule context="tei:titleStmt">
         <assert test="tei:title and tei:author">titleStmt exige title et author. / titleStmt needs title and author.</assert>
      </rule>
   </pattern>
              
   <pattern id="bib-header-respstmt-2">
      <rule context="tei:titleStmt">
         <assert test="tei:respStmt">titleStmt exige au moins un respStmt. / titleStmt needs at least one respStmt.</assert>
      </rule>
   </pattern>
              
   <pattern id="bib-header-core-1">
      <rule context="tei:publicationStmt">
         <assert test="tei:publisher and tei:availability/tei:licence/@target">publicationStmt exige publisher et availability/licence@target. / publicationStmt needs publisher and availability/licence@target.</assert>
      </rule>
   </pattern>
              
   <pattern id="bib-header-refsdecl-1">
      <rule context="tei:encodingDesc">
         <assert test="tei:refsDecl/tei:citeStructure">encodingDesc exige refsDecl/citeStructure. / encodingDesc needs refsDecl/citeStructure.</assert>
      </rule>
   </pattern>
   <pattern id="schematron-constraint-biblissima-p-abstractModel-structure-p-in-ab-or-p-8">
      <rule context="tei:p">
         <report test="(ancestor::tei:ab or ancestor::tei:p) and                        not( ancestor::tei:floatingText                           | parent::tei:exemplum                           | parent::tei:item                           | parent::tei:note                           | parent::tei:q                           | parent::tei:quote                           | parent::tei:remarks                           | parent::tei:said                           | parent::tei:sp                           | parent::tei:stage                           | parent::tei:cell                           | parent::tei:figure )">
          Abstract model violation: Paragraphs may not occur inside other paragraphs or &lt;ab&gt; elements.
        </report>
      </rule>
   </pattern>
   <pattern id="schematron-constraint-biblissima-p-abstractModel-structure-p-in-l-9">
      <rule context="tei:l//tei:p">
         <assert test="ancestor::tei:floatingText | parent::tei:figure | parent::tei:note">
          Abstract model violation: Metrical lines (&lt;l&gt; elements) may not contain higher-level structural elements such as &lt;div&gt;, &lt;p&gt;, or &lt;ab&gt;, unless &lt;p&gt; is a child of &lt;figure&gt; or &lt;note&gt;, or is a descendant of &lt;floatingText&gt;.
        </assert>
      </rule>
   </pattern>
   <pattern id="schematron-constraint-biblissima-ref-refAtts-10">
      <rule context="tei:ref">
         <report test="@target and @cRef">Only one of the attributes @target and @cRef may be supplied on &lt;<name/>&gt;.</report>
      </rule>
   </pattern>
   <pattern id="bib-header-respstmt-1">
      <rule context="tei:respStmt">
         <assert test="tei:resp and tei:name[@type = ('person', 'org')]">respStmt exige resp et un name de type person ou org. / respStmt needs resp and a name of type person or org.</assert>
      </rule>
   </pattern>
              
   <pattern id="bib-header-sourcedesc-1">
      <rule context="tei:sourceDesc">
         <assert test="count(tei:bibl | tei:msDesc) = 1 and not(tei:p)">sourceDesc doit contenir exactement un bibl ou un msDesc, et aucun p libre. / sourceDesc must contain exactly one bibl or one msDesc, and no free p.</assert>
      </rule>
   </pattern>
              
   <pattern id="schematron-constraint-biblissima-msDesc-one_ms_singleton_max-15">
      <rule context="tei:msContents|tei:physDesc|tei:history|tei:additional">
        <!-- Note: This rule applies to <msContents>, <physDesc>,
             <history>, and <additional> wherever they occur. Luckily
             they are only allowed in places where they are
             constrained to 0 or 1 occurrence. If that changes someday,
             this constraint may will likely need to be updated,
             too. -->
        <!-- Also worth noting that
             a) if & when we can use abstract patterns, this would be
             better handled as a single abstract rule somewhere, and
             concrete rules in the individual <elementSpec>s; and
             b) I did not test for the existence of "../*[name(.) eq
             $gi][2]" because then an error would be generated for
             each of the multiple occurrences of $gi. -->
         <let name="gi" value="name(.)"/>
         <report test="preceding-sibling::*[ name(.) eq $gi ]                           and                           not( following-sibling::*[ name(.) eq $gi ] )">
          Only one &lt;<name/>&gt; is allowed as a child of &lt;<value-of select="name(..)"/>&gt;.
        </report>
      </rule>
   </pattern>
   <pattern id="schematron-constraint-biblissima-msIdentifier-msId_minimal-16">
      <rule context="tei:msIdentifier">
         <report test="not( parent::tei:msPart )                           and                           ( child::*[1]/self::idno  or  child::*[1]/self::altIdentifier  or  normalize-space(.) eq '')">An &lt;msIdentifier&gt; must contain either a &lt;repository&gt; or &lt;location&gt;.</report>
      </rule>
   </pattern>
   <pattern id="bib-header-langusage-1">
      <rule context="tei:langUsage">
         <assert test="tei:language">langUsage exige au moins une language. / langUsage needs at least one language.</assert>
      </rule>
   </pattern>
              
   <pattern id="bib-header-langusage-1">
      <rule context="@xml:lang | tei:language/@ident">
         <assert test="not(. = ('lat','eng','fra','deu','greek','grk','gre','lt','xgrc','lalt','abbr','xx'))">Code de langue invalide ou non préféré : utilisez la, en, fr, de, grc, … (BCP 47). / Invalid or non-preferred language code: use la, en, fr, de, grc, ... (BCP47).</assert>
      </rule>
   </pattern>
              
   <pattern id="schematron-constraint-biblissima-citeStructure-match-citestructure-outer-match-22">
      <rule context="tei:citeStructure[not(parent::tei:citeStructure)]">
         <assert test="starts-with(@match,'/')">An XPath in @match on the outer &lt;<name/>&gt; must start with '/'.</assert>
      </rule>
   </pattern>
   <pattern id="schematron-constraint-biblissima-citeStructure-match-citestructure-inner-match-23">
      <rule context="tei:citeStructure[parent::tei:citeStructure]">
         <assert test="not(starts-with(@match,'/'))">An XPath in @match must not start with '/' except on the outer &lt;<name/>&gt;.</assert>
      </rule>
   </pattern>
   <pattern id="bib-structure-text-1">
      <rule context="tei:div/@n | tei:body/@n">
         <assert test="not(starts-with(., 'urn:cts:'))">Un URN CTS n'est pas permis dans @n ; utilisez la valeur locale de citation. / CTS URN is not allowed in @n; use the local citation value.</assert>
      </rule>
   </pattern>
              
   <pattern id="bib-structure-verse-2">
      <rule context="tei:div">
         <assert test="not(tei:l and tei:p)">Avertissement : une div ne devrait pas mêler directement vers (l) et prose (p) ; enveloppez l'un des deux. / Warning: a div should not mix verse (l) and prose (p) directly; wrap one of them.</assert>
      </rule>
   </pattern>
   <pattern id="schematron-constraint-biblissima-div-abstractModel-structure-div-in-l-26">
      <rule context="tei:l//tei:div">
         <assert test="ancestor::tei:floatingText">
          Abstract model violation: Metrical lines (&lt;l&gt; elements) may not contain higher-level structural elements such as &lt;div&gt;, unless &lt;div&gt; is a descendant of &lt;floatingText&gt;.
        </assert>
      </rule>
   </pattern>
   <pattern id="schematron-constraint-biblissima-div-abstractModel-structure-div-in-ab-or-p-27">
      <rule context="tei:div">
         <report test="(ancestor::tei:p or ancestor::tei:ab) and not(ancestor::tei:floatingText)">
          Abstract model violation: &lt;p&gt; and &lt;ab&gt; may not contain higher-level structural elements such as &lt;div&gt;, unless &lt;div&gt; is a descendant of &lt;floatingText&gt;.
        </report>
      </rule>
   </pattern>
   <pattern id="schematron-constraint-biblissima-ab-abstractModel-structure-ab-in-l-28">
      <rule context="tei:l//tei:ab">
         <assert test="ancestor::tei:floatingText | parent::tei:figure | parent::tei:note">
          Abstract model violation: Metrical lines (&lt;l&gt; elements) may not contain higher-level divisions such as &lt;p&gt; or &lt;ab&gt;, unless &lt;ab&gt; is a child of &lt;figure&gt; or &lt;note&gt;, or is a descendant of &lt;floatingText&gt;.
        </assert>
      </rule>
   </pattern>
   <pattern id="schematron-constraint-biblissima-lg-atleast1oflggapl-29">
      <rule context="tei:lg">
         <assert test="count(descendant::tei:lg|descendant::tei:l|descendant::tei:gap) &gt; 0">An &lt;lg&gt; element must contain at least one child &lt;l&gt;, &lt;lg&gt;, or &lt;gap&gt; element.</assert>
      </rule>
   </pattern>
   <pattern id="schematron-constraint-biblissima-lg-abstractModel-structure-lg-in-l-30">
      <rule context="tei:lg">
         <report test="ancestor::tei:l[not(.//tei:note//tei:lg[. = current()])]">Abstract model violation: Lines may not contain line groups.</report>
      </rule>
   </pattern>
   <pattern id="schematron-constraint-biblissima-l-abstractModel-structure-l-in-l-31">
      <rule context="tei:l">
         <report test="ancestor::tei:l[not(.//tei:note//tei:l[. = current()])]">Abstract model violation: Metrical lines (&lt;l&gt; elements) may not contain &lt;l&gt; or &lt;lg&gt; elements.</report>
      </rule>
   </pattern>
   <pattern id="bib-layout-lb-1">
      <rule context="tei:lb">
         <assert test="not(@type = ('paragraph','para'))">lb ne doit pas séparer des paragraphes ; utilisez p. / lb must not be used as a paragraph separator; use p.</assert>
      </rule>
   </pattern>
              
   <pattern id="bib-editorial-choice-1">
      <rule context="tei:choice">
         <assert test="count(*) &gt;= 2">choice doit offrir au moins deux lectures (une lecture seule s'écrit sans choice). / choice must offer at least two readings (a single reading is written without choice).</assert>
      </rule>
   </pattern>
              
   <pattern id="bib-editorial-choice-2">
      <rule context="tei:choice[tei:corr]">
         <assert test="not(tei:sic)">Dans &lt;choice&gt;, &lt;sic&gt; n'est pas permis quand &lt;corr&gt; est présent. / In &lt;choice&gt;, &lt;sic&gt; is not allowed when &lt;corr&gt; is present.</assert>
      </rule>
   </pattern>
              
   <pattern id="bib-editorial-choice-3">
      <rule context="tei:choice[tei:expan]">
         <assert test="not(tei:abbr)">Dans &lt;choice&gt;, &lt;abbr&gt; n'est pas permis quand &lt;expan&gt; est présent. / In &lt;choice&gt;, &lt;abbr&gt; is not allowed when &lt;expan&gt; is present.</assert>
      </rule>
   </pattern>
              
   <pattern id="bib-editorial-choice-4">
      <rule context="tei:choice[tei:reg]">
         <assert test="not(tei:orig)">Dans &lt;choice&gt;, &lt;orig&gt; n'est pas permis quand &lt;reg&gt; est présent. / In &lt;choice&gt;, &lt;orig&gt; is not allowed when &lt;reg&gt; is present.</assert>
      </rule>
   </pattern>
              
   <pattern id="bib-editorial-corralone-1">
      <rule context="tei:sic">
         <assert test="parent::tei:choice">sic n'est permis que dans un choice. / sic is only allowed inside choice.</assert>
      </rule>
   </pattern>
              
   <pattern id="bib-editorial-segtypes-1">
      <rule context="tei:seg">
         <assert test="@type">seg exige @type. / seg needs @type.</assert>
      </rule>
   </pattern>
              
   <pattern id="bib-names-note-1">
      <rule context="tei:note[@type=('person','place','org')]">
         <assert test="@target">Une note de personne ou de lieu doit avoir @target renvoyant à sa mention. / A person/place note must have @target pointing to its mention.</assert>
      </rule>
   </pattern>
</schema>