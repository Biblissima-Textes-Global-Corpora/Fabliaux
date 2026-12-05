<?xml version="1.0" encoding="UTF-8"?>
<!--
  fabliaux-reading-view.xsl - a single reading of a converted Fabliaux file (output of fabliaux-to-cllg.xsl).

  The converted files keep the editor's reading and the reading of the edited witness side by side:
      <seg type="choice"><seg type="edition">...</seg><seg type="base-text">...</seg></seg>
  This stylesheet keeps one of them:

    saxon -xsl:xsl/fabliaux-reading-view.xsl -s:data/.../x.xml -o:edition.xml    reading=edition     (default)
    saxon -xsl:xsl/fabliaux-reading-view.xsl -s:data/.../x.xml -o:base.xml       reading=base-text

  edition    the editor's text: corr / reg / expan win over sic / orig / abbr, supplied and ex stay, surplus goes.
  base-text  the text of the edited witness: sic / orig / abbr win, supplied and ex (what the editor added) go,
             surplus (what the editor judged superfluous) stays.
  In both readings: del (text struck out or expunged by the scribe) is dropped; space[@type='degl'] (a word division of
  the manuscript that the edition does not keep) is dropped in the edition reading and becomes a blank in the
  base-text reading.
  A correction without recorded counterpart (a lone corr or sic) is kept in both readings: nothing is known
  about the other reading. Structure, line numbers and citation (refsDecl) are untouched; the output is still valid
  against schema/cllg-tei.rng.
-->
<xsl:stylesheet version="2.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:tei="http://www.tei-c.org/ns/1.0" xmlns="http://www.tei-c.org/ns/1.0" exclude-result-prefixes="tei">

  <xsl:output method="xml" encoding="UTF-8" indent="no"/>
  <xsl:param name="reading" select="'edition'"/>   <!-- edition | base-text -->
  <xsl:variable name="other" select="if ($reading = 'base-text') then 'edition' else 'base-text'"/>

  <xsl:template match="@* | node()">
    <xsl:copy><xsl:apply-templates select="@* | node()"/></xsl:copy>
  </xsl:template>

  <!-- the choice keeps the chosen reading (or the other one when the chosen one is missing) -->
  <xsl:template match="tei:seg[@type = 'choice']">
    <xsl:variable name="mine" select="tei:seg[@type = $reading]"/>
    <xsl:apply-templates select="if ($mine) then $mine/node() else tei:seg[@type = $other]/node()"/>
  </xsl:template>

  <xsl:template match="tei:supplied | tei:seg[@type = 'ex']">
    <xsl:if test="$reading = 'edition'"><xsl:apply-templates select="." mode="keep"/></xsl:if>
  </xsl:template>
  <xsl:template match="tei:del"/>
  <xsl:template match="tei:space[@type = ('degl', 'degl-fgmt')]">
    <xsl:if test="$reading = 'base-text'"><xsl:text> </xsl:text></xsl:if>
  </xsl:template>
  <xsl:template match="tei:surplus">
    <xsl:if test="$reading = 'base-text'"><xsl:apply-templates select="." mode="keep"/></xsl:if>
  </xsl:template>
  <xsl:template match="*" mode="keep">
    <xsl:copy><xsl:apply-templates select="@* | node()"/></xsl:copy>
  </xsl:template>

  <xsl:template match="tei:teiHeader/tei:revisionDesc">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>
      <change><xsl:attribute name="when" select="format-date(current-date(), '[Y0001]-[M01]-[D01]')"/>Lecture « <xsl:value-of select="$reading"/> » extraite par xsl/fabliaux-reading-view.xsl.</change>
    </xsl:copy>
  </xsl:template>
</xsl:stylesheet>
