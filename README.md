# Frege-1879
Electronic book of Gottlob Frege's 1879 book *Begriffsschrift*.

This repository continues the project begun by C. M. Sperberg-McQueen
in [cmsmcq/Frege-1879](https://github.com/cmsmcq/Frege-1879), which
was left at the state described in his original "Current status" and
"To do" below.  The work done since is described under
[Status of this continuation](#status-of-this-continuation).

## Goal

The goal is to make an easily distributable electronic book of Gottlob
Frege, *Begriffsschrift: eine der arithmetischen nachgebildete
Formelsprache des reinen Denkens* (Halle: Nebert, 1879).

My plan is to publish the electronic book on at least one or two of
the most prominent ebook stores (Kindle, Google Play, ...), and also
to make it freely available through Github.  

(Note for the continuation:  the licence below is non-commercial, so
only the copyright holder of the markup can sell the book; copies of
this continuation can be given away, not sold.)

## Status of this continuation

There is now an e-book, in two editions, built from the sources here
with `build/build.sh` (see [Building](#building)):

  - `Begriffsschrift-1879.epub`:  EPUB 3, with the formulas as SVG
    images sized in ems, so that they follow the reader's font size.
  - `Begriffsschrift-1879-eink.epub`:  the same with the formulas as
    bitmaps (JPEG by default), for e-ink readers whose software cannot
    draw SVG.

Both pass EPUBCheck without errors or warnings.  They have the
original pagination (page numbers in square brackets, and a page list
for reading systems that support it), Frege's own table of contents
with live links, links from cross-references such as "(69)" or "§ 24"
to their targets, and pop-up footnotes.

What was done, against the original to-do list:

  - [x] **SVG for Part III.**  The four new signs of Part III
    (heredity, § 24; following in a sequence, § 26; belonging to a
    sequence, § 29; single-valuedness, § 31) and the definitions with
    their double judgement stroke are drawn by new templates in
    `src/svg-x-kb.xsl` (section 4), with shapes taken from the 1879
    printing.  All formulas and inference chains of Part III are
    rendered.
  - [x] **SVG sizing.**  Every image carries its size in ems (10 SVG
    units = 1 em), so formula text matches the text around it.  (Ems,
    not rems:  some e-book reading systems do not support rems, and the
    formulas always sit in body-size text.)
  - [x] **Firefox and nested SVG.**  `src/inline-svg-images.xsl` makes
    the table of § 12 self-contained (`tafel-sec-12-inline.svg`); its
    four formulas now come from the generated `ex12.11.*` images.
  - [x] **Table of contents.**  Frege's table of contents is live; the
    generated navigation of the e-book is not part of the reading
    order.
  - [x] **Simple lists**, **title page**, **library stamps and
    handwritten additions** are styled (`src/frege.css`); stamps and
    the librarian's notes are set off from Frege's text.
  - [x] **An EPUB**, built and validated (see above).
  - [x] **Signature labels** are TEI `fw` elements (`type="norm"` for
    "Frege, Formelsprache.", `type="sig"` for the sheet numbers), with
    the wording checked against the print; the e-book does not show
    them.
  - [x] **Spelling and proofreading.**  The whole text and every formula
    were compared with a scan of the 1879 printing (the public-domain
    copy of the Institute of Mathematics of the Polish Academy of
    Sciences, archive.org item
    `rcin.org.pl.WA35_20448_6464_Begriffsschrift_50430`).  219
    corrections to the prose were made (among them a sentence missing on
    p. 27, four rows of the table of formulas on pp. 87–88, and words
    such as "veränderlich" for "unveränderlich"), and 49 formula
    transcripts were corrected (wrong letters, missing judgement
    strokes, colons, substitution tables, scope of generality), two of
    them found by mechanically re-checking every inference step.
  - [x] **Misprints of 1879** (formulas (3), (75), (125) and others, and
    the label "conträr" in the table of § 12) are corrected, with an
    editorial note (†) saying what the print has.  An edition that
    reproduces the print instead, with the same notes, is built with
    `MISPRINTS=printed build/build.sh`.  The printed forms are
    `text/formulas/*.sic.*`; the notes are `note[@type="misprint"]`
    in the TEI.
  - [x] **Irregular forms.**  The two forms Frege prints on pp. 57 and
    61 to show what is *not* allowed (`bogon24.06`, `bogon26.02`) are
    drawn, from hand-made XML (the grammar rightly rejects them).

Also fixed along the way:  the stylesheet failed (type errors) on the 60
formulas whose transcripts write bound variables as elements, so many
committed images were stale; the entity `&FF;` produced two Fraktur Fs;
substitution tables let tall rows overlap, and narrow ones were cut off
at the right; Fraktur letters in identities such as (𝔞 ≡ 𝔢) were set
in italics; an identity with a generality on one side ((67), (68)) was
drawn as words; standalone numbered formulas lacked their numbers;
`Gamma-and-Alpha.svg` showed a stray `-->` and the letter Α where the
print has Δ; formulas whose basic statement is `nil` referred to an
undefined SVG id.

## Building

    build/build.sh            # formulas, both e-books, EPUBCheck
    build/build.sh formulas   # just the SVG/XHTML of the formulas
    build/build.sh epub       # just the SVG edition

The e-books are written to `out/`.  Requirements:

  - Java, and Saxon-HE 10 or later for XSLT 3.0 (Saxon-HE 10.9 runs on
    Java 8).  Put the jar at `.tools/saxon/Saxon-HE-10.9.jar` or set
    `SAXON_JAR`.  It is on Maven Central:
    `https://repo1.maven.org/maven2/net/sf/saxon/Saxon-HE/10.9/Saxon-HE-10.9.jar`
    (SHA-1 `6f58027cfb90638c4bd3bb10c8b38eee8d315026`).
  - Python 3 (to zip the EPUB).
  - For the e-ink edition and the cover:  Node 22 or later and Chrome or
    Edge (`BROWSER`); `build/rasterize.mjs` drives the browser over the
    DevTools protocol, without further packages.
  - For checking:  EPUBCheck (`EPUBCHECK_JAR`; version 4.2.6 runs on
    Java 8).

The pipeline:  the formulas are transcribed in `text/formulas/*.kB`,
parsed with the Invisible XML grammar `grammar/begriffsschrift.ixml`
into `*.xml`, and drawn by `src/svg-x-kb.xsl` as SVG, with an XHTML page
per formula or inference.  `src/epub-x-tei.xsl` turns
`text/Begriffsschrift.tei.xml` into the e-book, taking each formula's
rendering from its XHTML page.  The `*.kB` files and the transcript in
the TEI must agree.  After changing a `.kB` file, re-parse it with an
ixml processor, then copy it into the TEI with `build/sync_kb.py`
(`--check` only reports differences).  Markup Blitz (Java 11 or later)
reproduces the committed parses exactly:

    java -jar markup-blitz-1.13.jar --fail-on-error \
         grammar/begriffsschrift.ixml text/formulas/X.kB > text/formulas/X.xml

(then drop the XML declaration it writes, to keep the files uniform).
Markup Blitz is on Maven Central (`de.bottlecaps:markup-blitz:1.13`,
SHA-1 `15a577b9b0204a0f78befea021e0b613d11afcf6`).

## Current status (original, 2023)

The text has been transcribed and the formulas have been checked for
grammatical correctness.  SVG equivalents for all formulas and
inference chains in Parts I and II have been generated.

At the moment, no ebook has been generated.  If you are interested, watch
this space.

## To do

Remaining:

  - Test the e-books on more reading systems (Apple Books, Google Play,
    Kobo, Kindle, Nook, small e-ink readers) and adjust.  So far they
    have been checked with EPUBCheck and in a Chromium-based renderer.
  - A second proofreader would still help.  Items the first pass marked
    low-confidence were not changed (e.g. spacing in "§1.", whether
    ex24.03, ex24.05 and ex24.10 begin with a content stroke).
  - Three misprints cannot be written in the keyboard notation, so even
    the edition reproducing misprints shows them corrected (with the
    note):  F(y) in the table for (2) in (79)'s derivation, the missing
    ε in (125), and a stray parenthesis in (75).
  - The marks of the copy that was transcribed (the library stamps, the
    librarian's notes on the inside cover, the shelfmark) and the
    publisher's back cover could not be checked against the scan used,
    which is of another copy, rebound without its wrapper.  Two
    spellings there look wrong but are unverified ("Studient",
    "Hochhelm").
  - The equation in the publisher's list at the back (`Macher`, an
    ordinary formula in a book title) is shown as transcribed.  The scan
    used for proofreading (the copy of the Institute of Mathematics of
    the Polish Academy of Sciences) was rebound without the publisher's
    back wrapper, so it could not be checked.

Original list (2023), not necessarily in this order (done items are
marked above):
  
* SVG generation

  - Find SVG representations for the new notations introduced in Part
    III.

  - Write XSLT to generate SVG for formulas using those new notations.

  - Generate SVG versions of formulas for part III.

* Spelling 

  - Spell check using the framework at my spell-checking-XML
    repository, either by part or (probably nicer) by section.

* Markup

  - The handling of the signature labels needs work.

  - Some formulas require either footnotes or text-critical apparatus.

* SVG handling

  - The sizing of the SVG needs to align with the sizing of the base
    text.  So the SVG needs to be re-generated using rem units, not
    ems.

  - In Firefox, SVG images loaded via img don't load SVG images
    referred to via img.  Find a workaround.  (This is a problem for
    the table of contraries and contradictories in section 12, p. 24.)

* Cosmetic

  - The library stamps and handwritten additions need better styling.

  - The title page needs better styling.

  - The table of contents needs to become live, and the generated toc
    needs to go away, or they need to be merged, or ... something.

  - Simple (unbulleted, unnumbered) lists need to be supported.

* Proofread all formulas.

* Generate test versions of an EPub version of the book, test
  behaviors in selected e-book readers (Google Play, iBooks, Kindle,
  Nook); experiment as needed with different ways of handling the SVG.
  (I would *really* like to avoid having to fall back to PNG images of
  the formulas.)


## License

As far as I can tell, Frege's text is in the public domain world wide.
The book was published in 1879. According to Wikipedia, Frege died in
1925, so in any country with a copyright term of the life of the
author plus 50, 60, 70, 75, 80, or 95 years, the term of copyright has
elapsed.

As regards the other material here, I am not currently certain how
best to license it.  For the moment, the following terms apply (the
Markdown needs work, sorry):

  - The TEI markup, the kB grammar for keyboarding Begriffsschrift,
    the kB transcripts of the formulas, and the SVG representations of
    the formulas are all <a rel="license"
    href="http://creativecommons.org/licenses/by-nc-sa/4.0/"><img
    alt="Creative Commons License" style="border-width:0"
    src="https://i.creativecommons.org/l/by-nc-sa/4.0/88x31.png"
    /></a>licensed under a <a rel="license"
    href="http://creativecommons.org/licenses/by-nc-sa/4.0/">Creative
    Commons Attribution-NonCommercial-ShareAlike 4.0 International
    License</a>.
  
  - All XSLT and CSS code, whether for generating the SVG or for
    styling the book, is licensed under the GNU General Public License
    3.0 (link needed).

  - The same terms apply to the additions of this continuation (the
    TEI corrections, the SVG for Part III, and the XSLT, CSS and build
    scripts in `src/` and `build/`).
