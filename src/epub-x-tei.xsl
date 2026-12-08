<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:fn="http://www.w3.org/2005/xpath-functions"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:tei="http://www.tei-c.org/ns/1.0"
                xmlns:xh="http://www.w3.org/1999/xhtml"
                xmlns:epub="http://www.idpf.org/2007/ops"
                xmlns:f="urn:x-frege-1879:functions"
                xmlns="http://www.w3.org/1999/xhtml"
                exclude-result-prefixes="xs fn map tei xh f"
                expand-text="yes"
                version="3.0">

  <!-- epub-x-tei.xsl:  make the contents of an EPUB 3 e-book from the
       TEI transcript of Frege's Begriffsschrift.

       Input:   text/Begriffsschrift.tei.xml
       Output:  the files of the EPUB's OEBPS folder, written with
                xsl:result-document relative to $out:  text/*.xhtml,
                nav.xhtml, toc.ncx, content.opf.  The principal result
                is a plain list of the image files the book uses (one
                path per line, relative to the TEI file), which
                build/build.sh copies (or rasterizes) into OEBPS.

       The formulas are not drawn here:  each tei:formula with an
       xml:id X is replaced by the rendering that svg-x-kb.xsl made in
       text/formulas/X.xhtml (an image, or a whole inference laid out
       around several images and substitution tables).

       Parameters:
         out        URI of the OEBPS folder to write into (ends in /)
         image-ext  'svg' (the edition with SVG formulas), or 'jpg' or
                    'png' (bitmaps, for e-ink readers that cannot draw SVG)
         uuid       the book's identifier (one per edition)
         modified   dcterms:modified (UTC, CCYY-MM-DDThh:mm:ssZ)

       Revisions:
         2026-12-07 : fork : made this stylesheet (replaces the HTML
                      view, which depended on a TEI-to-HTML library
                      that is not part of the repository)
  -->

  <xsl:param name="out" as="xs:string" required="yes"/>
  <!-- misprints:  where the 1879 printing is wrong, show the corrected
       form ('corrected', the default) or the form as printed
       ('printed'); either way with an editorial note.  Formulas as
       printed are X.sic.xml / X.sic.xhtml in text/formulas; misprints
       in the prose are tei:choice/tei:sic + tei:corr; the notes are
       tei:note[@type = 'misprint'] pointing at the formula. -->
  <xsl:param name="misprints" as="xs:string" select="'corrected'"/>
  <xsl:param name="image-ext" as="xs:string" select="'svg'"/>
  <xsl:param name="uuid" as="xs:string"
             select="'urn:uuid:1d6f3c52-5d1e-4c1b-9f44-1879fbe9c0a1'"/>
  <xsl:param name="modified" as="xs:string"
             select="format-dateTime(adjust-dateTime-to-timezone(
                     current-dateTime(), xs:dayTimeDuration('PT0H')),
                     '[Y0001]-[M01]-[D01]T[H01]:[m01]:[s01]Z')"/>

  <xsl:variable name="tei" as="document-node()" select="/"/>
  <xsl:variable name="formula-dir" as="xs:string"
                select="resolve-uri('formulas/', base-uri(/))"/>
  <xsl:variable name="eink" as="xs:boolean" select="$image-ext ne 'svg'"/>

  <xsl:output method="text"/>
  <xsl:output name="xhtml" method="xhtml" html-version="5"
              omit-xml-declaration="no" indent="no" encoding="UTF-8"
              include-content-type="no"/>
  <xsl:output name="xml" method="xml" indent="yes" encoding="UTF-8"/>

  <xsl:strip-space elements="tei:TEI tei:text tei:front tei:body tei:back
                             tei:div tei:list tei:table tei:row
                             tei:titlePage tei:docTitle tei:docImprint
                             tei:listBibl tei:figure tei:byline"/>

  <!--****************************************************************
      * 1 Files and their contents
      ****************************************************************-->

  <!-- The files of the book, in reading order.  Each entry:  file
       name, title (for navigation), the TEI elements it holds. -->
  <xsl:variable name="files" as="map(*)*">
    <xsl:sequence select="
      map{'name': 'cover.xhtml', 'title': 'Umschlag', 'nodes': ()},
      map{'name': 'front.xhtml', 'title': 'Titel',
          'nodes': //tei:front/(tei:div[@type = ('frontcover',
                   'insidefrontcover')], tei:titlePage,
                   tei:div[@type = 'tpverso'])},
      map{'name': 'vorwort.xhtml', 'title': 'Vorwort',
          'nodes': //tei:front/tei:div[@type = 'Vorwort']},
      map{'name': 'inhalt.xhtml', 'title': 'Inhalt',
          'nodes': //tei:front/tei:div[@type = 'toc']},
      for $d in //tei:body/tei:div
      return map{'name': 'part' || f:part-no($d) || '.xhtml',
                 'title': normalize-space($d/tei:head),
                 'nodes': $d},
      map{'name': 'back.xhtml', 'title': 'Verlagsanzeige',
          'nodes': //tei:back/tei:div},
      map{'name': 'about.xhtml', 'title': 'Zu dieser Ausgabe', 'nodes': ()}
      "/>
  </xsl:variable>

  <xsl:template match="/">
    <xsl:for-each select="$files">
      <xsl:variable name="file" as="map(*)" select="."/>
      <xsl:result-document href="{$out}text/{$file?name}" format="xhtml">
        <xsl:call-template name="page">
          <xsl:with-param name="file" select="$file"/>
        </xsl:call-template>
      </xsl:result-document>
    </xsl:for-each>
    <xsl:result-document href="{$out}nav.xhtml" format="xhtml">
      <xsl:call-template name="nav"/>
    </xsl:result-document>
    <xsl:result-document href="{$out}toc.ncx" format="xml">
      <xsl:call-template name="ncx"/>
    </xsl:result-document>
    <xsl:result-document href="{$out}content.opf" format="xml">
      <xsl:call-template name="opf"/>
    </xsl:result-document>
    <!-- principal result:  the image files to copy -->
    <xsl:value-of select="string-join(f:images(), '&#xA;')"/>
    <xsl:text>&#xA;</xsl:text>
  </xsl:template>

  <!-- One XHTML page -->
  <xsl:template name="page">
    <xsl:param name="file" as="map(*)"/>
    <html xmlns:epub="http://www.idpf.org/2007/ops" lang="de" xml:lang="de">
      <head>
        <meta charset="UTF-8"/>
        <title>{$file?title}</title>
        <link rel="stylesheet" type="text/css" href="../css/frege.css"/>
      </head>
      <body class="{substring-before($file?name, '.')}">
        <xsl:choose>
          <xsl:when test="$file?name eq 'cover.xhtml'">
            <xsl:call-template name="cover"/>
          </xsl:when>
          <xsl:when test="$file?name eq 'about.xhtml'">
            <xsl:call-template name="about"/>
          </xsl:when>
          <xsl:otherwise>
            <xsl:apply-templates select="$file?nodes"/>
            <xsl:call-template name="footnotes">
              <xsl:with-param name="notes"
                  select="$file?nodes//tei:note[@place = 'foot']"/>
            </xsl:call-template>
            <xsl:call-template name="ednotes">
              <xsl:with-param name="notes"
                  select="$file?nodes//tei:note[@type = 'misprint']"/>
            </xsl:call-template>
          </xsl:otherwise>
        </xsl:choose>
      </body>
    </html>
  </xsl:template>

  <!--****************************************************************
      * 2 Divisions, headings, paragraphs
      ****************************************************************-->

  <!-- Parts I, II, III -->
  <xsl:template match="tei:body/tei:div">
    <section epub:type="part" id="part{f:part-no(.)}" class="part">
      <xsl:call-template name="leading-pbs"/>
      <xsl:apply-templates/>
    </section>
  </xsl:template>

  <!-- A page break between two divisions (a child of front, body or
       back) belongs to the division after it, and is shown at its
       start. -->
  <xsl:template name="leading-pbs">
    <xsl:for-each select="preceding-sibling::tei:pb[@n]
        [following-sibling::*[not(self::tei:pb)][1] is current()]">
      <xsl:call-template name="pagebreak">
        <xsl:with-param name="element" select="'div'"/>
      </xsl:call-template>
    </xsl:for-each>
  </xsl:template>

  <xsl:template match="tei:body/tei:div/tei:head">
    <h1>
      <xsl:apply-templates/>
    </h1>
  </xsl:template>

  <!-- Groups of sections in Part I ('Das Urtheil.' ...) -->
  <xsl:template match="tei:div[tei:head and not(@n) and ancestor::tei:body]">
    <section id="{f:div-id(.)}" class="group">
      <xsl:apply-templates/>
    </section>
  </xsl:template>

  <xsl:template match="tei:div[not(@n) and ancestor::tei:body]/tei:head">
    <h2>
      <xsl:apply-templates/>
    </h2>
  </xsl:template>

  <!-- Sections (§ 1. ...).  Frege sets the section number at the start
       of the first paragraph; so do we. -->
  <xsl:template match="tei:div[starts-with(@n, '§')]">
    <xsl:variable name="first" as="element()?" select="*[1]"/>
    <section epub:type="chapter" id="{f:div-id(.)}" class="section">
      <xsl:if test="not($first/self::tei:p)">
        <p class="secno-alone"><span class="secno">{@n}</span></p>
      </xsl:if>
      <xsl:apply-templates>
        <xsl:with-param name="secno-p" tunnel="yes"
            select="if ($first/self::tei:p) then generate-id($first) else ''"/>
        <xsl:with-param name="secno-label" tunnel="yes" select="string(@n)"/>
      </xsl:apply-templates>
    </section>
  </xsl:template>

  <!-- Front and back divisions -->
  <xsl:template match="tei:front/tei:div | tei:back/tei:div">
    <section id="{@type}" class="{@type} {@rend}">
      <xsl:if test="@type = 'toc'">
        <xsl:attribute name="epub:type" select="'toc'"/>
      </xsl:if>
      <xsl:if test="@type = 'Vorwort'">
        <xsl:attribute name="epub:type" select="'preface'"/>
      </xsl:if>
      <xsl:call-template name="leading-pbs"/>
      <xsl:apply-templates/>
    </section>
  </xsl:template>

  <!-- The end of the preface:  place and date -->
  <xsl:template match="tei:closer">
    <div class="closer">
      <xsl:apply-templates/>
    </div>
  </xsl:template>

  <xsl:template match="tei:dateline">
    <p class="dateline">
      <xsl:apply-templates/>
    </p>
  </xsl:template>

  <xsl:template match="tei:front/tei:div/tei:head | tei:back/tei:div/tei:head">
    <h1 class="{@rend}">
      <xsl:apply-templates/>
    </h1>
  </xsl:template>

  <!-- Other divisions (e.g. the library stamp at the end of § 31) -->
  <xsl:template match="tei:div[@type = 'accessionstamp']">
    <div class="stamp {@rend}" role="note"
         aria-label="Stempel der Bibliothek">
      <xsl:apply-templates/>
    </div>
  </xsl:template>

  <xsl:template match="tei:div">
    <div class="{@type}">
      <xsl:apply-templates/>
    </div>
  </xsl:template>

  <!--* Paragraphs.  A TEI paragraph may contain displayed formulas,
      * block quotations, lists and tables; in HTML these cannot sit
      * inside a p, so the paragraph is split around them.  Text after
      * a display continues without indentation, as in the print. *-->
  <xsl:template match="tei:p">
    <xsl:param name="secno-p" as="xs:string" tunnel="yes" select="''"/>
    <xsl:param name="secno-label" as="xs:string" tunnel="yes" select="''"/>
    <xsl:param name="backlink" as="xs:string" tunnel="yes" select="''"/>
    <xsl:param name="backlink-label" as="xs:string" tunnel="yes" select="''"/>
    <xsl:variable name="is-secno-p" as="xs:boolean"
                  select="$secno-p ne '' and generate-id(.) eq $secno-p"/>
    <xsl:variable name="is-note-p" as="xs:boolean"
                  select="$backlink ne '' and exists(parent::tei:note)
                          and empty(preceding-sibling::tei:p)"/>
    <!-- What the paragraph begins with:  the section number, or the
         mark of a footnote linking back to its reference -->
    <xsl:variable name="lead" as="element()*">
      <xsl:if test="$is-secno-p">
        <span class="secno">{$secno-label}</span>
      </xsl:if>
      <xsl:if test="$is-note-p">
        <a href="#{$backlink}" class="fnmark">{$backlink-label}</a>
      </xsl:if>
    </xsl:variable>
    <xsl:variable name="p" as="element()" select="."/>
    <xsl:for-each-group select="node()" group-adjacent="f:is-block(.)">
      <xsl:variable name="first-group" as="xs:boolean" select="position() eq 1"/>
      <xsl:choose>
        <xsl:when test="current-grouping-key()">
          <xsl:if test="exists($lead) and $first-group">
            <p class="secno-alone">
              <xsl:sequence select="$lead"/>
            </p>
          </xsl:if>
          <xsl:apply-templates select="current-group()"/>
        </xsl:when>
        <xsl:when test="empty(current-group()[self::*])
                        and normalize-space(string-join(current-group())) = ''"/>
        <xsl:otherwise>
          <p>
            <xsl:variable name="classes" as="xs:string*"
                select="tokenize($p/@rend),
                        if ($first-group) then () else 'cont'"/>
            <xsl:if test="exists($classes)">
              <xsl:attribute name="class" select="$classes"/>
            </xsl:if>
            <xsl:if test="exists($lead) and $first-group">
              <xsl:sequence select="$lead"/>
              <xsl:text> </xsl:text>
            </xsl:if>
            <xsl:apply-templates select="current-group()"/>
          </p>
        </xsl:otherwise>
      </xsl:choose>
    </xsl:for-each-group>
  </xsl:template>

  <!--* Inside list items, table cells and footnotes, a paragraph is
      * still a paragraph. *-->

  <!--****************************************************************
      * 3 Formulas
      ****************************************************************-->

  <xsl:template match="tei:formula">
    <xsl:variable name="id" as="xs:string" select="f:formula-id(.)"/>
    <xsl:variable name="driver" as="document-node()?" select="f:driver(.)"/>
    <!-- A displayed formula inside an inline element (an emphasized
         sentence, a gloss) cannot be an HTML block:  it becomes a span,
         set as a block by the style sheet. -->
    <xsl:variable name="inline" as="xs:boolean"
                  select="@rend = 'inline' or not(f:block-context(.))"/>
    <xsl:variable name="class" as="xs:string"
        select="if (@rend = 'inline') then 'formula-inline' else 'formula display'"/>
    <xsl:choose>
      <xsl:when test="exists($driver)">
        <xsl:variable name="body" as="element()" select="$driver/xh:html/xh:body"/>
        <xsl:variable name="content" as="element()*"
            select="$body/xh:hr[1]/following-sibling::*
                    except $body/xh:hr[2]/(., following-sibling::*)"/>
        <xsl:choose>
          <xsl:when test="$inline">
            <span class="{$class}" id="{$id}">
              <xsl:if test="not(@rend = 'inline')">
                <xsl:call-template name="display-number">
                  <xsl:with-param name="content" select="$content"/>
                </xsl:call-template>
              </xsl:if>
              <xsl:apply-templates select="$content/descendant-or-self::xh:img"
                                   mode="drv"/>
              <xsl:call-template name="misprint-markers"/>
            </span>
          </xsl:when>
          <xsl:otherwise>
            <div class="{$class}" id="{$id}">
              <xsl:call-template name="display-number">
                <xsl:with-param name="content" select="$content"/>
              </xsl:call-template>
              <xsl:apply-templates select="$content" mode="drv"/>
              <xsl:call-template name="misprint-markers"/>
            </div>
          </xsl:otherwise>
        </xsl:choose>
      </xsl:when>
      <xsl:otherwise>
        <!-- No rendering:  show the transcription. -->
        <xsl:element name="{if ($inline) then 'span' else 'div'}">
          <xsl:attribute name="class" select="$class || ' kb'"/>
          <xsl:if test="$id">
            <xsl:attribute name="id" select="$id"/>
          </xsl:if>
          <code>{normalize-space(.)}</code>
        </xsl:element>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <!-- The number of a formula standing alone, set at the right margin
       as in the print:  "(1." -->
  <xsl:template name="display-number">
    <xsl:param name="content" as="element()*"/>
    <xsl:variable name="num" as="xs:string?" select="f:display-number(., $content)"/>
    <xsl:if test="$num">
      <span class="fno">({$num}.</span>
    </xsl:if>
  </xsl:template>

  <!-- A mark linking to each editorial note on a misprint in this
       formula -->
  <xsl:template name="misprint-markers">
    <xsl:for-each select="f:misprint-notes(.)">
      <xsl:variable name="k" as="xs:integer" select="f:ednote-no(.)"/>
      <a epub:type="noteref" role="doc-noteref" class="noteref ednote"
         href="#ed{$k}" id="edref{$k}">†</a>
    </xsl:for-each>
  </xsl:template>

  <!-- The notes themselves are collected at the end of the file -->
  <xsl:template match="tei:note[@type = 'misprint']"/>

  <xsl:template name="ednotes">
    <xsl:param name="notes" as="element()*"/>
    <xsl:if test="exists($notes)">
      <section class="footnotes ednotes" role="doc-endnotes" lang="en" xml:lang="en">
        <xsl:for-each select="$notes">
          <xsl:variable name="k" as="xs:integer" select="f:ednote-no(.)"/>
          <aside epub:type="footnote" role="doc-footnote" id="ed{$k}"
                 class="footnote ednote">
            <p>
              <a href="#edref{$k}" class="fnmark">†</a>
              <xsl:text> [Ed.] </xsl:text>
              <xsl:value-of select="if ($misprints = 'printed' and f:has-sic(.))
                                    then 'Shown as printed in 1879. '
                                    else 'Corrected. '"/>
              <xsl:apply-templates/>
            </p>
          </aside>
        </xsl:for-each>
      </section>
    </xsl:if>
  </xsl:template>

  <!-- Misprints in the prose -->
  <xsl:template match="tei:choice[tei:sic and tei:corr]">
    <xsl:choose>
      <xsl:when test="$misprints = 'printed'">
        <span class="sic" title="{normalize-space(tei:corr)}">
          <xsl:apply-templates select="tei:sic/node()"/>
        </span>
      </xsl:when>
      <xsl:otherwise>
        <span class="corr" title="1879: {normalize-space(tei:sic)}">
          <xsl:apply-templates select="tei:corr/node()"/>
        </span>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <!-- mode drv:  copy a rendering from a driver page -->
  <xsl:template match="xh:img" mode="drv">
    <img src="../formulas/{f:image-name(@src)}" alt="{@alt}"
         class="formula" style="{f:width-only(@style)}"/>
  </xsl:template>

  <!-- An inference becomes a table:  label | formula | label -->
  <xsl:template match="xh:div[@class = 'inference']" mode="drv">
    <table class="inference">
      <tbody>
        <xsl:for-each select="xh:div">
          <tr class="{@class}">
            <xsl:for-each select="xh:div">
              <td class="{@class}">
                <xsl:apply-templates select="node()" mode="drv"/>
              </td>
            </xsl:for-each>
            <xsl:for-each select="(count(xh:div) + 1) to 3">
              <td/>
            </xsl:for-each>
          </tr>
        </xsl:for-each>
      </tbody>
    </table>
  </xsl:template>

  <xsl:template match="xh:*" mode="drv">
    <xsl:element name="{local-name()}">
      <xsl:apply-templates select="@* except @style, node()" mode="drv"/>
    </xsl:element>
  </xsl:template>

  <xsl:template match="@* | text()" mode="drv">
    <xsl:copy/>
  </xsl:template>

  <!--****************************************************************
      * 4 Inline elements
      ****************************************************************-->

  <xsl:template match="tei:emph">
    <em>
      <xsl:if test="@rend">
        <xsl:attribute name="class" select="@rend"/>
      </xsl:if>
      <xsl:apply-templates/>
    </em>
  </xsl:template>

  <xsl:template match="tei:hi[@rend = 'sup'] | tei:seg[@rend = 'sup']">
    <sup>
      <xsl:apply-templates/>
    </sup>
  </xsl:template>

  <!-- Letters standing for objects, functions, judgements.  Latin
       letters are italic; Greek capitals and Fraktur upright. -->
  <xsl:template match="tei:ident">
    <span class="{if (matches(., '^[A-Za-z]+$')) then 'ident' else 'ident upright'}">
      <xsl:apply-templates/>
    </span>
  </xsl:template>

  <!-- Quotation marks are not in the transcript; @rend says which
       (99l, l99: low double 9 „ ; 66u, u66, 6666h: high double 6 “;
       nil: none).  A q without @rend has German quotation marks. -->
  <xsl:template match="tei:q[not(@type = 'block')] | tei:mentioned | tei:gloss">
    <xsl:variable name="marks" as="xs:string*"
        select="if (@rend) then tokenize(@rend)
                else if (self::tei:q) then ('99l', '66u')
                else ()"/>
    <span class="{local-name()}">
      <xsl:value-of select="f:quote-mark($marks[1])"/>
      <xsl:apply-templates/>
      <xsl:value-of select="f:quote-mark($marks[2])"/>
    </span>
  </xsl:template>

  <xsl:template match="tei:q[@type = 'block']">
    <xsl:choose>
      <xsl:when test="f:block-context(.)">
        <blockquote>
          <xsl:apply-templates/>
        </blockquote>
      </xsl:when>
      <xsl:otherwise>
        <!-- inside an inline element:  spans, set as blocks by CSS -->
        <span class="blockquote">
          <xsl:apply-templates mode="inline-blocks"/>
        </span>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <xsl:template match="tei:p" mode="inline-blocks">
    <span class="p">
      <xsl:apply-templates/>
    </span>
  </xsl:template>

  <xsl:template match="node()" mode="inline-blocks">
    <xsl:apply-templates select="."/>
  </xsl:template>

  <xsl:template match="tei:term | tei:foreign | tei:name | tei:seg
                       | tei:sic | tei:author | tei:pubPlace
                       | tei:publisher | tei:docDate">
    <span class="{string-join((local-name(), tokenize(@rend)), ' ')}">
      <xsl:if test="@xml:lang">
        <xsl:attribute name="lang" select="@xml:lang"/>
        <xsl:attribute name="xml:lang" select="@xml:lang"/>
      </xsl:if>
      <xsl:apply-templates/>
    </span>
  </xsl:template>

  <xsl:template match="tei:title">
    <cite>
      <xsl:apply-templates/>
    </cite>
  </xsl:template>

  <xsl:template match="tei:unclear">
    <span class="unclear" title="unsicher gelesen">
      <xsl:apply-templates/>
    </span>
  </xsl:template>

  <!-- Handwritten changes in the copy transcribed -->
  <xsl:template match="tei:del">
    <del>
      <xsl:apply-templates/>
    </del>
  </xsl:template>

  <xsl:template match="tei:add">
    <ins>
      <xsl:apply-templates/>
    </ins>
  </xsl:template>

  <xsl:template match="tei:lb">
    <br/>
  </xsl:template>

  <!-- Column breaks in the table of contents:  not needed -->
  <xsl:template match="tei:milestone"/>

  <!-- Printer's signature lines (forme work) at the foot of some
       pages:  kept in the markup, not shown in the reading text. -->
  <xsl:template match="tei:fw">
    <span class="fw {@type}" aria-hidden="true">
      <xsl:apply-templates/>
    </span>
  </xsl:template>

  <!-- Page breaks of the 1879 edition -->
  <xsl:template match="tei:pb[@n]">
    <xsl:call-template name="pagebreak">
      <xsl:with-param name="element"
          select="if (f:is-inline-context(.)) then 'span' else 'div'"/>
    </xsl:call-template>
  </xsl:template>

  <!-- ... between the items of a list, or the rows of a table -->
  <xsl:template match="tei:list/tei:pb[@n]" priority="1">
    <li class="pb">
      <xsl:call-template name="pagebreak">
        <xsl:with-param name="element" select="'span'"/>
      </xsl:call-template>
    </li>
  </xsl:template>

  <xsl:template match="tei:table/tei:pb[@n]" priority="1">
    <tr class="pb">
      <td colspan="{max(../tei:row/sum(tei:cell/(if (@cols) then xs:integer(@cols) else 1)))}">
        <xsl:call-template name="pagebreak">
          <xsl:with-param name="element" select="'span'"/>
        </xsl:call-template>
      </td>
    </tr>
  </xsl:template>

  <!-- ... between divisions:  see the template leading-pbs -->
  <xsl:template match="tei:front/tei:pb | tei:body/tei:pb | tei:back/tei:pb"
                priority="1"/>

  <xsl:template match="tei:pb"/>

  <xsl:template name="pagebreak">
    <xsl:param name="element" as="xs:string"/>
    <xsl:element name="{$element}">
      <xsl:attribute name="epub:type" select="'pagebreak'"/>
      <xsl:attribute name="role" select="'doc-pagebreak'"/>
      <xsl:attribute name="id" select="f:page-id(.)"/>
      <xsl:attribute name="aria-label" select="@n"/>
      <xsl:attribute name="class" select="'pb'"/>
      <xsl:text>[{replace(@n, '^\[(.*)\]$', '$1')}]</xsl:text>
    </xsl:element>
  </xsl:template>

  <!-- Cross-references to sections and to numbered formulas -->
  <xsl:template match="tei:ref">
    <xsl:variable name="href" as="xs:string?" select="f:ref-href(.)"/>
    <xsl:choose>
      <xsl:when test="exists($href)">
        <a href="{$href}">
          <xsl:apply-templates/>
        </a>
      </xsl:when>
      <xsl:otherwise>
        <xsl:apply-templates/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <!-- Footnotes:  a reference here, the note at the end of the file -->
  <xsl:template match="tei:note[@place = 'foot']">
    <xsl:variable name="k" as="xs:integer" select="f:note-no(.)"/>
    <a epub:type="noteref" role="doc-noteref" class="noteref"
       href="#fn{$k}" id="fnref{$k}">{@n}</a>
  </xsl:template>

  <xsl:template name="footnotes">
    <xsl:param name="notes" as="element()*"/>
    <xsl:if test="exists($notes)">
      <section class="footnotes" role="doc-endnotes">
        <xsl:for-each select="$notes">
          <xsl:variable name="k" as="xs:integer" select="f:note-no(.)"/>
          <aside epub:type="footnote" role="doc-footnote" id="fn{$k}"
                 class="footnote">
            <xsl:apply-templates>
              <xsl:with-param name="backlink" tunnel="yes"
                  select="'fnref' || $k"/>
              <xsl:with-param name="backlink-label" tunnel="yes"
                  select="string(@n)"/>
            </xsl:apply-templates>
          </aside>
        </xsl:for-each>
      </section>
    </xsl:if>
  </xsl:template>

  <!--****************************************************************
      * 5 Lists, tables, figures, bibliography
      ****************************************************************-->

  <xsl:template match="tei:list">
    <xsl:element name="{if (@type = 'ordered') then 'ol' else 'ul'}">
      <xsl:attribute name="class"
          select="string-join((if (@type = 'ordered') then () else 'plain',
                               @type, tokenize(@rend)), ' ')"/>
      <xsl:apply-templates/>
    </xsl:element>
  </xsl:template>

  <xsl:template match="tei:item">
    <li>
      <xsl:if test="@n">
        <span class="itemno">{@n}</span>
        <xsl:text> </xsl:text>
      </xsl:if>
      <xsl:apply-templates/>
    </li>
  </xsl:template>

  <xsl:template match="tei:table">
    <table class="{string-join(('tei', tokenize(@rend)), ' ')}">
      <tbody>
        <xsl:apply-templates/>
      </tbody>
    </table>
  </xsl:template>

  <xsl:template match="tei:row">
    <tr>
      <xsl:apply-templates/>
    </tr>
  </xsl:template>

  <xsl:template match="tei:cell">
    <td>
      <xsl:if test="@cols">
        <xsl:attribute name="colspan" select="@cols"/>
      </xsl:if>
      <xsl:if test="@rend">
        <xsl:attribute name="class" select="@rend"/>
      </xsl:if>
      <xsl:apply-templates/>
    </td>
  </xsl:template>

  <xsl:template match="tei:figure">
    <div class="figure">
      <xsl:if test="@xml:id">
        <xsl:attribute name="id" select="@xml:id"/>
      </xsl:if>
      <xsl:apply-templates select="tei:graphic"/>
      <xsl:call-template name="misprint-markers"/>
    </div>
  </xsl:template>

  <xsl:template match="tei:graphic">
    <img src="../{f:graphic-path(f:graphic-url(@url))}" class="figure"
         alt="{normalize-space(../tei:figDesc)}">
      <xsl:if test="@rend castable as xs:decimal">
        <xsl:attribute name="style" select="'width: ' || @rend || 'em;'"/>
      </xsl:if>
    </img>
  </xsl:template>

  <xsl:template match="tei:listBibl">
    <ul class="plain listbibl">
      <xsl:for-each select="tei:bibl">
        <li>
          <xsl:apply-templates/>
        </li>
      </xsl:for-each>
    </ul>
  </xsl:template>

  <!--****************************************************************
      * 6 Front matter:  covers, title page, table of contents
      ****************************************************************-->

  <!-- The cover and title page are set line by line -->
  <xsl:template match="tei:div[@type = 'frontcover']/tei:p">
    <div class="lines">
      <xsl:for-each select="tei:seg">
        <p class="{string-join(('line', tokenize(@rend)), ' ')}">
          <xsl:apply-templates/>
        </p>
      </xsl:for-each>
    </div>
  </xsl:template>

  <!-- The catalogue note written into the copy transcribed -->
  <xsl:template match="tei:div[@type = 'insidefrontcover']" priority="1">
    <section id="insidefrontcover" class="insidefrontcover">
      <p class="ed-note">Handschriftlicher Katalogvermerk im Exemplar der
        Bibliothèque nationale, nach dem dieser Text abgeschrieben
        wurde:</p>
      <div class="handwritten">
        <xsl:apply-templates/>
      </div>
    </section>
  </xsl:template>

  <xsl:template match="tei:titlePage">
    <section epub:type="titlepage" id="titlepage" class="titlepage">
      <xsl:call-template name="leading-pbs"/>
      <div class="stamps">
        <xsl:apply-templates select="tei:titlePart[@type = 'accessionstamp']"/>
      </div>
      <xsl:apply-templates select="* except tei:titlePart[@type = 'accessionstamp']"/>
    </section>
  </xsl:template>

  <xsl:template match="tei:titlePart[@type = 'accessionstamp']">
    <div class="stamp {@rend}" role="note" aria-label="Stempel der Bibliothek">
      <xsl:for-each select="tei:seg">
        <span class="stampline">
          <xsl:apply-templates/>
        </span>
      </xsl:for-each>
    </div>
  </xsl:template>

  <!-- The shelfmark, written in by hand -->
  <xsl:template match="tei:titlePart[@type = 'signatur']">
    <p class="shelfmark handwritten">
      <xsl:apply-templates/>
    </p>
  </xsl:template>

  <xsl:template match="tei:docTitle">
    <h1 class="doctitle">
      <xsl:for-each select="tei:titlePart">
        <span class="titlepart t{position()}">
          <xsl:apply-templates/>
        </span>
      </xsl:for-each>
    </h1>
  </xsl:template>

  <xsl:template match="tei:byline">
    <p class="byline">
      <xsl:apply-templates/>
    </p>
  </xsl:template>

  <xsl:template match="tei:docAuthor">
    <span class="docauthor">
      <xsl:apply-templates/>
    </span>
  </xsl:template>

  <xsl:template match="tei:docImprint">
    <div class="imprint">
      <xsl:for-each select="*">
        <p>
          <xsl:apply-templates select="."/>
        </p>
      </xsl:for-each>
    </div>
  </xsl:template>

  <!-- Frege's table of contents, with live links -->
  <xsl:template match="tei:div[@type = 'toc']//tei:item/tei:p">
    <p class="toc-part">
      <xsl:variable name="part" as="xs:string?"
          select="replace(normalize-space(.), '^([IV]+)\..*$', '$1')[. ne normalize-space(current())]"/>
      <xsl:choose>
        <xsl:when test="$part">
          <a href="{f:file-of(//tei:body/tei:div[@n = $part])}#part{f:roman($part)}">
            <xsl:apply-templates/>
          </a>
        </xsl:when>
        <xsl:otherwise>
          <xsl:apply-templates/>
        </xsl:otherwise>
      </xsl:choose>
    </p>
  </xsl:template>

  <xsl:template match="tei:div[@type = 'toc']//tei:row">
    <xsl:variable name="sec" as="xs:string?"
        select="replace(normalize-space(tei:cell[1]), '^§\s*(\d+)\..*$', '$1')
                [matches(normalize-space(current()/tei:cell[1]), '^§\s*\d+\.')]"/>
    <xsl:variable name="group" as="element()?"
        select="if (tei:cell[@rend = 'grphead'])
                then ($tei//tei:body//tei:div[normalize-space(tei:head)
                      = normalize-space(current()/tei:cell[1])])[1]
                else ()"/>
    <tr>
      <xsl:for-each select="tei:cell">
        <td>
          <xsl:if test="@cols">
            <xsl:attribute name="colspan" select="@cols"/>
          </xsl:if>
          <xsl:attribute name="class"
              select="string-join(('c' || position(), @rend), ' ')"/>
          <xsl:choose>
            <xsl:when test="$sec and normalize-space(.)">
              <a href="{f:section-href($sec)}">
                <xsl:apply-templates/>
              </a>
            </xsl:when>
            <xsl:when test="exists($group)">
              <a href="{f:file-of($group)}#{f:div-id($group)}">
                <xsl:apply-templates/>
              </a>
            </xsl:when>
            <xsl:otherwise>
              <xsl:apply-templates/>
            </xsl:otherwise>
          </xsl:choose>
        </td>
      </xsl:for-each>
    </tr>
  </xsl:template>

  <!--****************************************************************
      * 7 Generated pages:  cover, about this edition
      ****************************************************************-->

  <xsl:template name="cover">
    <section epub:type="cover" class="cover">
      <img src="../images/cover.png" alt="Begriffsschrift, von Gottlob Frege. Halle 1879."
           class="cover"/>
    </section>
  </xsl:template>

  <xsl:template name="about">
    <section epub:type="colophon" id="about" class="about" lang="en" xml:lang="en">
      <h1>About this edition</h1>
      <p>Gottlob Frege, <cite>Begriffsschrift, eine der arithmetischen
        nachgebildete Formelsprache des reinen Denkens</cite> (Halle a/S.:
        Louis Nebert, 1879). The text is in the public domain.</p>
      <p>The text was transcribed into TEI XML, and Frege’s concept
        notation was keyboarded and checked against a grammar, by
        C. M. Sperberg-McQueen (2023), who also wrote the stylesheets that
        draw the formulas as SVG. This e-book continues that project
        (repository <code>Frege-1879</code>): the new signs of Part III,
        the e-book itself, and further corrections were added in 2026.</p>
      <xsl:choose>
        <xsl:when test="$misprints = 'printed'">
          <p>Where the 1879 printing is wrong, this edition reproduces the print,
            and a note marked † gives the correct form.</p>
        </xsl:when>
        <xsl:otherwise>
          <p>Misprints of the 1879 edition are corrected; a note marked † says
            what the print has. (An edition reproducing the print can be built
            from the sources.)</p>
        </xsl:otherwise>
      </xsl:choose>
      <p>Page numbers of the 1879 edition are given in square brackets, so
        that the book can be cited by its original pagination. The
        transcript follows a copy in the Bibliothèque nationale; its library
        stamps and handwritten catalogue notes are reproduced, set off from
        Frege’s text.</p>
      <xsl:choose>
        <xsl:when test="$eink">
          <p>In this edition for e-ink readers the formulas are bitmap images
            ({upper-case($image-ext)}), for reading systems that cannot display
            SVG. The other edition draws them as scalable SVG graphics.</p>
        </xsl:when>
        <xsl:otherwise>
          <p>The formulas are SVG graphics, sized to the surrounding text. An
            edition with bitmap images is available for e-ink readers that
            cannot display SVG.</p>
        </xsl:otherwise>
      </xsl:choose>
      <p>Licences: Frege’s text is in the public domain. The TEI markup,
        the keyboard transcriptions of the formulas and their SVG renderings
        are licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
        4.0 International licence (CC BY-NC-SA 4.0); the stylesheets that make
        them are under the GNU General Public License 3.0.</p>
      <p class="modified">Generated {substring($modified, 1, 10)}.</p>
    </section>
  </xsl:template>

  <!--****************************************************************
      * 8 Navigation:  nav.xhtml, toc.ncx;  package:  content.opf
      ****************************************************************-->

  <!-- The navigation tree:  a sequence of entries, each a map with
       label, href and children. -->
  <xsl:variable name="nav-tree" as="map(*)*">
    <xsl:sequence select="
      map{'label': 'Titel', 'href': 'text/front.xhtml#titlepage', 'children': ()},
      map{'label': 'Vorwort', 'href': 'text/vorwort.xhtml', 'children': ()},
      map{'label': 'Inhalt', 'href': 'text/inhalt.xhtml', 'children': ()},
      for $part in //tei:body/tei:div
      return map{
        'label': normalize-space($part/tei:head),
        'href': 'text/' || f:file-of($part) || '#part' || f:part-no($part),
        'children': f:nav-children($part)},
      map{'label': 'Verlagsanzeige', 'href': 'text/back.xhtml', 'children': ()},
      map{'label': 'Zu dieser Ausgabe (About this edition)',
          'href': 'text/about.xhtml', 'children': ()}
      "/>
  </xsl:variable>

  <xsl:function name="f:nav-children" as="map(*)*">
    <xsl:param name="div" as="element()"/>
    <xsl:for-each select="$div/tei:div">
      <xsl:choose>
        <xsl:when test="starts-with(@n, '§')">
          <xsl:sequence select="map{
              'label': f:section-label(.),
              'href': 'text/' || f:file-of(.) || '#' || f:div-id(.),
              'children': ()}"/>
        </xsl:when>
        <xsl:when test="tei:head">
          <xsl:sequence select="map{
              'label': normalize-space(tei:head),
              'href': 'text/' || f:file-of(.) || '#' || f:div-id(.),
              'children': f:nav-children(.)}"/>
        </xsl:when>
      </xsl:choose>
    </xsl:for-each>
  </xsl:function>

  <xsl:template name="nav">
    <html xmlns:epub="http://www.idpf.org/2007/ops" lang="de" xml:lang="de">
      <head>
        <meta charset="UTF-8"/>
        <title>Inhalt</title>
        <link rel="stylesheet" type="text/css" href="css/frege.css"/>
      </head>
      <body class="nav">
        <nav epub:type="toc" id="toc">
          <h1>Inhalt</h1>
          <ol>
            <xsl:apply-templates select="$nav-tree" mode="nav"/>
          </ol>
        </nav>
        <nav epub:type="landmarks" id="landmarks" hidden="hidden">
          <h2>Orientierung</h2>
          <ol>
            <li><a epub:type="cover" href="text/cover.xhtml">Umschlag</a></li>
            <li><a epub:type="titlepage" href="text/front.xhtml#titlepage">Titel</a></li>
            <li><a epub:type="toc" href="text/inhalt.xhtml">Inhalt</a></li>
            <li><a epub:type="bodymatter" href="text/part1.xhtml">Text</a></li>
          </ol>
        </nav>
        <nav epub:type="page-list" id="page-list" hidden="hidden">
          <h2>Seiten der Ausgabe 1879</h2>
          <ol>
            <xsl:for-each select="//tei:pb[@n]">
              <li><a href="text/{f:file-of(.)}#{f:page-id(.)}">{@n}</a></li>
            </xsl:for-each>
          </ol>
        </nav>
      </body>
    </html>
  </xsl:template>

  <xsl:template match=".[. instance of map(*)]" mode="nav">
    <li>
      <a href="{?href}">{?label}</a>
      <xsl:if test="exists(?children)">
        <ol>
          <xsl:apply-templates select="?children" mode="nav"/>
        </ol>
      </xsl:if>
    </li>
  </xsl:template>

  <xsl:template name="ncx">
    <ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1"
         xml:lang="de">
      <head>
        <meta name="dtb:uid" content="{$uuid}"/>
        <meta name="dtb:depth" content="3"/>
        <meta name="dtb:totalPageCount" content="0"/>
        <meta name="dtb:maxPageNumber" content="0"/>
      </head>
      <docTitle><text>Begriffsschrift</text></docTitle>
      <docAuthor><text>Gottlob Frege</text></docAuthor>
      <navMap>
        <xsl:apply-templates select="$nav-tree" mode="ncx">
          <xsl:with-param name="prefix" select="'n'"/>
        </xsl:apply-templates>
      </navMap>
    </ncx>
  </xsl:template>

  <xsl:template match=".[. instance of map(*)]" mode="ncx">
    <xsl:param name="prefix" as="xs:string"/>
    <xsl:variable name="id" as="xs:string" select="$prefix || '-' || position()"/>
    <navPoint xmlns="http://www.daisy.org/z3986/2005/ncx/" id="{$id}"
              playOrder="{f:play-order(?href)}">
      <navLabel><text>{?label}</text></navLabel>
      <content src="{?href}"/>
      <xsl:apply-templates select="?children" mode="ncx">
        <xsl:with-param name="prefix" select="$id"/>
      </xsl:apply-templates>
    </navPoint>
  </xsl:template>

  <!-- playOrder:  the position of the target in reading order -->
  <xsl:function name="f:play-order" as="xs:integer">
    <xsl:param name="href" as="xs:string"/>
    <xsl:sequence select="index-of(f:nav-hrefs(), $href)[1]"/>
  </xsl:function>

  <xsl:function name="f:nav-hrefs" as="xs:string*">
    <xsl:sequence select="f:flatten-nav($nav-tree) ! ?href"/>
  </xsl:function>

  <xsl:function name="f:flatten-nav" as="map(*)*">
    <xsl:param name="entries" as="map(*)*"/>
    <xsl:sequence select="for $e in $entries return ($e, f:flatten-nav($e?children))"/>
  </xsl:function>

  <xsl:template name="opf">
    <package xmlns="http://www.idpf.org/2007/opf" version="3.0"
             unique-identifier="bookid" xml:lang="de">
      <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
        <dc:identifier id="bookid">{$uuid}</dc:identifier>
        <dc:title id="title">Begriffsschrift, eine der arithmetischen nachgebildete Formelsprache des reinen Denkens</dc:title>
        <meta refines="#title" property="title-type">main</meta>
        <dc:creator id="frege">Gottlob Frege</dc:creator>
        <meta refines="#frege" property="file-as">Frege, Gottlob</meta>
        <meta refines="#frege" property="role" scheme="marc:relators">aut</meta>
        <dc:contributor id="cmsmcq">C. M. Sperberg-McQueen</dc:contributor>
        <meta refines="#cmsmcq" property="role" scheme="marc:relators">trc</meta>
        <dc:language>de</dc:language>
        <dc:date>1879</dc:date>
        <dc:source>Halle a/S.: Louis Nebert, 1879</dc:source>
        <dc:subject>Logik</dc:subject>
        <dc:subject>Begriffsschrift</dc:subject>
        <dc:rights>Text: public domain. TEI markup, formula transcriptions and SVG renderings: CC BY-NC-SA 4.0. Stylesheets: GPL 3.0.</dc:rights>
        <meta property="dcterms:modified">{$modified}</meta>
        <meta name="cover" content="cover-image"/>
      </metadata>
      <manifest>
        <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
        <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
        <item id="css" href="css/frege.css" media-type="text/css"/>
        <item id="cover-image" href="images/cover.png" media-type="image/png"
              properties="cover-image"/>
        <xsl:for-each select="$files">
          <item id="{substring-before(?name, '.')}" href="text/{?name}"
                media-type="application/xhtml+xml"/>
        </xsl:for-each>
        <xsl:for-each select="f:images()">
          <item id="img-{replace(replace(., '^.*/', ''), '[^A-Za-z0-9_-]', '_')}"
                href="{f:graphic-path(.)}"
                media-type="{f:media-type(f:graphic-path(.))}"/>
        </xsl:for-each>
      </manifest>
      <spine toc="ncx">
        <xsl:for-each select="$files">
          <itemref idref="{substring-before(?name, '.')}"/>
        </xsl:for-each>
      </spine>
    </package>
  </xsl:template>

  <!--****************************************************************
      * 9 Functions
      ****************************************************************-->

  <!-- f:part-no:  1, 2, 3 for Parts I, II, III -->
  <xsl:function name="f:part-no" as="xs:integer">
    <xsl:param name="div" as="element()"/>
    <xsl:sequence select="f:roman(string($div/@n))"/>
  </xsl:function>

  <xsl:function name="f:roman" as="xs:integer">
    <xsl:param name="s" as="xs:string"/>
    <xsl:sequence select="index-of(('I', 'II', 'III', 'IV', 'V'), $s)[1]"/>
  </xsl:function>

  <!-- f:file-of:  the output file holding a node of the TEI -->
  <xsl:function name="f:file-of" as="xs:string">
    <xsl:param name="n" as="node()"/>
    <xsl:sequence select="
      if ($n/self::tei:pb[parent::tei:front or parent::tei:body or parent::tei:back])
      then f:file-of(($n/following-sibling::*[not(self::tei:pb)][1],
                      $n/preceding-sibling::*[not(self::tei:pb)][1])[1])
      else if ($n/ancestor-or-self::tei:div[parent::tei:body])
      then 'part' || f:part-no($n/ancestor-or-self::tei:div[parent::tei:body]) || '.xhtml'
      else if ($n/ancestor-or-self::tei:div[@type = 'Vorwort']) then 'vorwort.xhtml'
      else if ($n/ancestor-or-self::tei:div[@type = 'toc']) then 'inhalt.xhtml'
      else if ($n/ancestor::tei:back) then 'back.xhtml'
      else 'front.xhtml'"/>
  </xsl:function>

  <!-- f:div-id:  sec1 ... for sections, grp1 ... for groups -->
  <xsl:function name="f:div-id" as="xs:string">
    <xsl:param name="div" as="element()"/>
    <xsl:sequence select="
      if (starts-with($div/@n, '§'))
      then 'sec' || replace($div/@n, '\D', '')
      else 'grp' || (count($div/preceding::tei:div[tei:head and not(@n)]
                            [ancestor::tei:body]) + 1)"/>
  </xsl:function>

  <xsl:function name="f:section-href" as="xs:string?">
    <xsl:param name="n" as="xs:string"/>
    <xsl:variable name="div" as="element()?"
        select="($tei//tei:div[replace(@n, '\D', '') = $n][starts-with(@n, '§')])[1]"/>
    <xsl:sequence select="if ($div) then f:file-of($div) || '#' || f:div-id($div) else ()"/>
  </xsl:function>

  <!-- Section labels for navigation:  '§ 2. ' plus the title in
       Frege's table of contents -->
  <xsl:function name="f:section-label" as="xs:string">
    <xsl:param name="div" as="element()"/>
    <xsl:variable name="n" as="xs:string" select="replace($div/@n, '\D', '')"/>
    <xsl:variable name="row" as="element()?"
        select="($tei//tei:div[@type = 'toc']//tei:row
                 [replace(normalize-space(tei:cell[1]), '\D', '') = $n])[1]"/>
    <xsl:sequence select="normalize-space($div/@n) || ' '
                          || normalize-space($row/tei:cell[2])"/>
  </xsl:function>

  <!-- Numbered formulas:  number => tei:formula -->
  <xsl:variable name="formula-by-number" as="map(xs:string, element())">
    <xsl:sequence select="map:merge(
        for $fm in //tei:formula, $n in f:concludes($fm)
        return map{$n: $fm},
        map{'duplicates': 'use-first'})"/>
  </xsl:variable>

  <xsl:function name="f:concludes" as="xs:string*">
    <xsl:param name="fm" as="element()"/>
    <xsl:sequence select="analyze-string(string($fm), '\(=\s*(\d+)\s*\)')
                          //fn:group[@nr = 1]/string()"/>
  </xsl:function>

  <xsl:function name="f:ref-href" as="xs:string?">
    <xsl:param name="ref" as="element()"/>
    <xsl:variable name="s" as="xs:string" select="normalize-space($ref)"/>
    <xsl:choose>
      <xsl:when test="matches($s, '^§§?\s*\d+')">
        <xsl:sequence select="f:section-href(replace($s, '^§§?\s*(\d+).*$', '$1'))"/>
      </xsl:when>
      <xsl:when test="matches($s, '^(Formel\s*)?\(?\d+\.?\)?$')">
        <xsl:variable name="fm" as="element()?"
                      select="$formula-by-number(replace($s, '\D', ''))"/>
        <xsl:sequence select="if ($fm) then f:file-of($fm) || '#' || $fm/@xml:id else ()"/>
      </xsl:when>
    </xsl:choose>
  </xsl:function>

  <xsl:function name="f:note-no" as="xs:integer">
    <xsl:param name="note" as="element()"/>
    <xsl:sequence select="count($note/preceding::tei:note[@place = 'foot']) + 1"/>
  </xsl:function>

  <!-- Which TEI children of a paragraph are displays -->
  <xsl:function name="f:is-block" as="xs:boolean">
    <xsl:param name="n" as="node()"/>
    <xsl:sequence select="exists($n[self::tei:formula[not(@rend = 'inline')]
                                   or self::tei:q[@type = 'block']
                                   or self::tei:list or self::tei:table
                                   or self::tei:figure or self::tei:listBibl])"/>
  </xsl:function>

  <!-- May an HTML block (div, table, blockquote) stand here?  (In a
       paragraph, the paragraph is split around it; see tei:p.) -->
  <xsl:function name="f:block-context" as="xs:boolean">
    <xsl:param name="n" as="node()"/>
    <xsl:sequence select="exists($n/parent::*[self::tei:p or self::tei:div
                          or self::tei:item or self::tei:cell or self::tei:note
                          or self::tei:body or self::tei:q[@type = 'block']])"/>
  </xsl:function>

  <!-- Formula ids:  the xml:id, made unique where the transcript
       uses one twice -->
  <xsl:function name="f:formula-id" as="xs:string">
    <xsl:param name="fm" as="element()"/>
    <xsl:variable name="id" as="xs:string" select="string($fm/@xml:id)"/>
    <xsl:variable name="k" as="xs:integer"
        select="count($fm/preceding::tei:formula[@xml:id = $id])"/>
    <xsl:sequence select="if ($id and $k gt 0) then $id || '-' || ($k + 1) else $id"/>
  </xsl:function>

  <xsl:function name="f:page-id" as="xs:string">
    <xsl:param name="pb" as="element()"/>
    <xsl:sequence select="'page' || replace($pb/@n, '[^A-Za-z0-9]', '')"/>
  </xsl:function>

  <xsl:function name="f:is-inline-context" as="xs:boolean">
    <xsl:param name="n" as="node()"/>
    <xsl:sequence select="exists($n/parent::*[not(self::tei:div or self::tei:body
                          or self::tei:front or self::tei:back
                          or self::tei:list or self::tei:table)])"/>
  </xsl:function>

  <xsl:function name="f:quote-mark" as="xs:string">
    <xsl:param name="code" as="xs:string?"/>
    <xsl:sequence select="if (empty($code) or $code = 'nil') then ''
                          else if (matches($code, '^(99+l|l99+)$')) then '„'
                          else if (matches($code, '^(66+[uh]|u66+)$')) then '“'
                          else ''"/>
  </xsl:function>

  <!-- The driver page for a formula, if there is one -->
  <xsl:function name="f:driver" as="document-node()?">
    <xsl:param name="fm" as="element()"/>
    <xsl:variable name="id" as="xs:string" select="string($fm/@xml:id)"/>
    <xsl:variable name="uri" as="xs:string" select="$formula-dir || $id || '.xhtml'"/>
    <xsl:variable name="sic" as="xs:string" select="$formula-dir || $id || '.sic.xhtml'"/>
    <xsl:sequence select="if (not($id)) then ()
                          else if ($misprints = 'printed' and doc-available($sic))
                          then doc($sic)
                          else if (doc-available($uri)) then doc($uri) else ()"/>
  </xsl:function>

  <!-- Editorial notes on misprints in a formula -->
  <xsl:function name="f:misprint-notes" as="element()*">
    <xsl:param name="fm" as="element()"/>
    <xsl:sequence select="if ($fm/@xml:id)
                          then $tei//tei:note[@type = 'misprint']
                               [@target = '#' || $fm/@xml:id]
                          else ()"/>
  </xsl:function>

  <!-- Is there an as-printed form for the target of a misprint note?
       (Some misprints cannot be written in the keyboard notation; the
       edition reproducing misprints then shows the corrected form.) -->
  <xsl:function name="f:has-sic" as="xs:boolean">
    <xsl:param name="note" as="element()"/>
    <xsl:variable name="id" as="xs:string" select="substring-after($note/@target, '#')"/>
    <xsl:variable name="target" as="element()?" select="($tei//*[@xml:id = $id])[1]"/>
    <xsl:sequence select="
      if ($target/self::tei:formula)
      then doc-available($formula-dir || $id || '.sic.xhtml')
      else if ($target/self::tei:figure)
      then (some $g in $target/tei:graphic satisfies
              doc-available(resolve-uri(replace($g/@url, '\.svg$', '.sic.svg'),
                                        base-uri($tei))))
      else false()"/>
  </xsl:function>

  <xsl:function name="f:ednote-no" as="xs:integer">
    <xsl:param name="note" as="element()"/>
    <xsl:sequence select="count($note/preceding::tei:note[@type = 'misprint']) + 1"/>
  </xsl:function>

  <!-- The number of a displayed formula that stands alone (not an
       inference, whose numbers are part of its layout) -->
  <xsl:function name="f:display-number" as="xs:string?">
    <xsl:param name="fm" as="element()"/>
    <xsl:param name="content" as="element()*"/>
    <xsl:variable name="nums" as="xs:string*" select="f:concludes($fm)"/>
    <xsl:sequence select="if (count($nums) eq 1
                              and empty($content/descendant-or-self::xh:div
                                        [@class = 'inference']))
                          then $nums else ()"/>
  </xsl:function>

  <!-- Image names:  X_01.svg (or .png for e-ink) -->
  <xsl:function name="f:image-name" as="xs:string">
    <xsl:param name="src" as="xs:string"/>
    <xsl:sequence select="replace($src, '\.svg$', '.' || $image-ext)"/>
  </xsl:function>

  <!-- Path in OEBPS for a graphic url of the TEI (formulas/x.svg) -->
  <xsl:function name="f:graphic-path" as="xs:string">
    <xsl:param name="url" as="xs:string"/>
    <xsl:sequence select="'formulas/' || f:image-name(replace($url, '^.*/', ''))"/>
  </xsl:function>

  <!-- Every image the book uses, as paths relative to the TEI file -->
  <xsl:function name="f:images" as="xs:string*">
    <xsl:sequence select="distinct-values((
        for $fm in $tei//tei:formula,
            $d in f:driver($fm),
            $img in $d//xh:body//xh:img
        return 'formulas/' || $img/@src,
        $tei//tei:graphic/@url/f:graphic-url(string(.))))"/>
  </xsl:function>

  <!-- A graphic's url, or, in the edition reproducing misprints, its
       as-printed variant (X.sic.svg) if there is one -->
  <xsl:function name="f:graphic-url" as="xs:string">
    <xsl:param name="url" as="xs:string"/>
    <xsl:variable name="sic" as="xs:string" select="replace($url, '\.svg$', '.sic.svg')"/>
    <xsl:sequence select="if ($misprints = 'printed' and $sic ne $url
                              and doc-available(resolve-uri($sic, base-uri($tei))))
                          then $sic else $url"/>
  </xsl:function>

  <xsl:function name="f:media-type" as="xs:string">
    <xsl:param name="path" as="xs:string"/>
    <xsl:sequence select="if (ends-with($path, '.png')) then 'image/png'
                          else if (ends-with($path, '.jpg')) then 'image/jpeg'
                          else 'image/svg+xml'"/>
  </xsl:function>

  <!-- Keep only the width of an image's style (its height follows) -->
  <xsl:function name="f:width-only" as="xs:string">
    <xsl:param name="style" as="xs:string?"/>
    <xsl:sequence select="string-join(tokenize($style, ';\s*')
                          [starts-with(normalize-space(.), 'width')], '; ')
                          || ';'"/>
  </xsl:function>

</xsl:stylesheet>
