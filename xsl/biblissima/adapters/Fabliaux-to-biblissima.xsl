<?xml version="1.0" encoding="UTF-8"?>
<!--
  Adapter: Fabliaux -> Biblissima profile (second stage; the first is xsl/fabliaux-convert.xsl).
  The editorial pairs arrive as choice/orig|reg, sic|corr, abbr|expan; the generic rules keep one reading of each
  (reg, corr, expan) under its own tag. subst is flattened (the profile keeps del and add), initials stay as hi.
-->
<xsl:stylesheet version="3.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:tei="http://www.tei-c.org/ns/1.0" xmlns="http://www.tei-c.org/ns/1.0" exclude-result-prefixes="tei">
  <xsl:import href="../common/normalize.xsl"/>
  <xsl:import href="../modules/lists-to-notes.xsl"/>

  <xsl:template match="tei:seg[@type = 'p'] | tei:subst"><xsl:apply-templates select="node()"/></xsl:template>
  <!-- initials are presentational: keep as hi -->
  <xsl:template match="tei:g[@type = 'initiale']"><hi rend="initial"><xsl:apply-templates select="node()"/></hi></xsl:template>
</xsl:stylesheet>
