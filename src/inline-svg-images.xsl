<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:svg="http://www.w3.org/2000/svg"
                xmlns:xlink="http://www.w3.org/1999/xlink"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                exclude-result-prefixes="xs"
                version="3.0">

  <!-- inline-svg-images.xsl:  make an SVG document self-contained.

       Every svg:image that points at another SVG file is replaced by
       the content of that file, as a nested svg:svg element with the
       same position, size and viewBox.  IDs in the inlined content
       (and the #fragment references to them) get a prefix derived
       from the file name, so that several inlined files cannot
       collide.

       Why:  browsers (notably Firefox) and most e-book readers do not
       load images referred to from inside an SVG that is itself shown
       as an image (an HTML img element).  The table of contraries and
       contradictories in section 12 (tafel-sec-12.svg) is built that
       way.

       Usage:
         java -jar saxon.jar -s:tafel-sec-12.svg -xsl:inline-svg-images.xsl
              -o:tafel-sec-12-inline.svg
  -->

  <!-- Revisions:
       2026-12-07 : fork : made this stylesheet
  -->

  <xsl:output method="xml" indent="yes"/>

  <xsl:mode on-no-match="shallow-copy"/>
  <xsl:mode name="prefix" on-no-match="shallow-copy"/>

  <xsl:template match="svg:image[ends-with(@xlink:href, '.svg')]">
    <xsl:variable name="href" as="xs:string" select="string(@xlink:href)"/>
    <xsl:variable name="doc" as="document-node()"
                  select="doc(resolve-uri($href, base-uri(.)))"/>
    <xsl:variable name="prefix" as="xs:string"
                  select="replace(tokenize($href, '/')[last()],
                                  '\.svg$', '') || '-'"/>
    <svg:g>
      <xsl:copy-of select="@transform"/>
      <svg:svg x="{(@x, 0)[1]}" y="{(@y, 0)[1]}"
               width="{@width}" height="{@height}">
        <xsl:copy-of select="$doc/svg:svg/@viewBox,
                             $doc/svg:svg/@preserveAspectRatio"/>
        <xsl:apply-templates select="$doc/svg:svg/node()" mode="prefix">
          <xsl:with-param name="prefix" select="$prefix" tunnel="yes"/>
        </xsl:apply-templates>
      </svg:svg>
    </svg:g>
  </xsl:template>

  <xsl:template match="@id" mode="prefix">
    <xsl:param name="prefix" as="xs:string" tunnel="yes"/>
    <xsl:attribute name="id" select="$prefix || ."/>
  </xsl:template>

  <xsl:template match="@xlink:href[starts-with(., '#')]" mode="prefix">
    <xsl:param name="prefix" as="xs:string" tunnel="yes"/>
    <xsl:attribute name="xlink:href" select="'#' || $prefix || substring(., 2)"/>
  </xsl:template>

</xsl:stylesheet>
