<?xml version="1.0" encoding="UTF-8"?>
<!--
  Adapter: Fabliaux -> Biblissima profile.
  The Fabliaux (CLLG profile) encode editorial readings with seg instead of choice:
    seg[@type=choice] / seg[@type=base-text @subtype=orig|sic] + seg[@type=edition @subtype=reg|corr]
    seg[@type=ex]  (expansion), seg[@type=add @subtype=above|below|inline], seg[@type=subst]
  The profile uses choice/orig/reg/sic/corr, expan and add (seg is reserved for documented types).
-->
<xsl:stylesheet version="3.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:tei="http://www.tei-c.org/ns/1.0" xmlns="http://www.tei-c.org/ns/1.0" exclude-result-prefixes="tei">
  <xsl:import href="../common/normalize.xsl"/>
  <xsl:import href="../modules/lists-to-notes.xsl"/>

  <xsl:template match="tei:seg[@type = 'choice']">
    <xsl:variable name="base" select="tei:seg[@type = 'base-text']"/>
    <xsl:variable name="edit" select="tei:seg[@type = 'edition']"/>
    <xsl:variable name="c"><choice>
      <xsl:element name="{if ($base/@subtype = 'sic') then 'sic' else 'orig'}" namespace="http://www.tei-c.org/ns/1.0"><xsl:apply-templates select="$base/node()"/></xsl:element>
      <xsl:element name="{if ($edit/@subtype = 'corr') then 'corr' else 'reg'}" namespace="http://www.tei-c.org/ns/1.0"><xsl:apply-templates select="$edit/node()"/></xsl:element>
    </choice></xsl:variable>
    <!-- the generic choice template applies the context rules (e.g. no orig next to reg) -->
    <xsl:apply-templates select="$c/tei:choice"/>
  </xsl:template>
  <xsl:template match="tei:seg[@type = 'ex']"><expan><xsl:apply-templates select="node()"/></expan></xsl:template>
  <xsl:template match="tei:seg[@type = 'add']">
    <add>
      <xsl:if test="@subtype = ('above','below','inline')"><xsl:attribute name="place" select="@subtype"/></xsl:if>
      <xsl:apply-templates select="node()"/>
    </add>
  </xsl:template>
  <xsl:template match="tei:seg[@type = ('subst', 'p')]"><xsl:apply-templates select="node()"/></xsl:template>
  <!-- initials are presentational: keep as hi -->
  <xsl:template match="tei:g[@type = 'initiale']"><hi rend="initial"><xsl:apply-templates select="node()"/></hi></xsl:template>
</xsl:stylesheet>
