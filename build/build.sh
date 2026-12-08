#!/usr/bin/env bash
# build.sh:  regenerate the formula images and build the e-books.
#
# Usage:  build/build.sh [step ...]       (default: all)
#   formulas  SVG and XHTML for every formula in text/formulas/*.xml,
#             and the self-contained table of section 12
#   cover     the cover image, text/images/cover.png       (needs a browser)
#   epub      out/Begriffsschrift-1879.epub, formulas as SVG
#   eink      out/Begriffsschrift-1879-eink.epub, formulas as bitmaps,
#             for e-ink readers that cannot draw SVG        (needs a browser)
#   check     run EPUBCheck on the e-books in out/
#   all       formulas epub eink check  (the cover is committed; remake it
#             with the 'cover' step when it changes)
#
# Needs:  Java with Saxon-HE 10 or later (XSLT 3.0); Python 3 (to zip);
# for 'cover' and 'eink', Node 22 or later and Chrome or Edge.
# Settings (environment variables, with defaults):
#   SAXON_JAR      .tools/saxon/Saxon-HE-10.9.jar
#   EPUBCHECK_JAR  .tools/epubcheck/epubcheck-4.2.6/epubcheck.jar
#   BROWSER        Edge's usual location on Windows
#   EINK_FORMAT    jpeg  (or png)
#   EINK_PX        3     (pixels per SVG unit; formula text is 10 units)
#   MISPRINTS      corrected  (or printed:  formulas and words that are
#                  misprinted in 1879 appear as printed; the e-books get
#                  '-as-printed' in their names; notes explain either way)
#
# Revisions:
#   2026-12-07 : fork : made this script

set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
SAXON_JAR=${SAXON_JAR:-$root/.tools/saxon/Saxon-HE-10.9.jar}
EPUBCHECK_JAR=${EPUBCHECK_JAR:-$root/.tools/epubcheck/epubcheck-4.2.6/epubcheck.jar}
BROWSER=${BROWSER:-/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe}
EINK_FORMAT=${EINK_FORMAT:-jpeg}
EINK_PX=${EINK_PX:-3}
MISPRINTS=${MISPRINTS:-corrected}
suffix=''; [ "$MISPRINTS" = printed ] && suffix='-as-printed'
out=$root/out

# Fixed identifiers, one per edition (keep them when rebuilding, so that
# reading systems recognize a new build as the same book).
UUID_SVG=urn:uuid:1d6f3c52-5d1e-4c1b-9f44-1879fbe9c0a1
UUID_EINK=urn:uuid:7a2c9e10-4b8f-4e55-a3d1-1879e1c0f0b2
if [ "$MISPRINTS" = printed ]; then
  UUID_SVG=urn:uuid:1d6f3c52-5d1e-4c1b-9f44-1879fbe9c0a2
  UUID_EINK=urn:uuid:7a2c9e10-4b8f-4e55-a3d1-1879e1c0f0b3
fi

saxon() { java -jar "$SAXON_JAR" "$@"; }
# copy_into <src> <dest>:  cp, retried a few times; on Windows, virus
# scanners and indexers briefly lock files that were just written.
copy_into() {
  local i
  for i in 1 2 3 4 5 6 7 8; do
    cp "$1" "$2" 2>/dev/null && return 0
    python -c "import time; time.sleep(0.3)"
  done
  cp "$1" "$2"
}
# A path as Windows tools want it (on Windows), or as it is.
native() { if command -v cygpath >/dev/null; then cygpath -w "$1"; else echo "$1"; fi; }
fileuri() {
  if command -v cygpath >/dev/null; then echo "file:///$(cygpath -m "$1")"; else echo "file://$1"; fi
}

build_formulas() {
  local tmp
  tmp=$(mktemp -d)
  mkdir -p "$tmp/in" "$tmp/out"
  # Only the parsed formulas; never editor backups (*~).
  for f in "$root"/text/formulas/*.xml; do cp "$f" "$tmp/in/"; done
  # One Saxon run over the directory.  Each input writes its SVG images
  # next to itself (xsl:result-document) and its XHTML driver to out/.
  saxon -s:"$tmp/in" -o:"$tmp/out" -xsl:"$root/src/svg-x-kb.xsl"
  for f in "$tmp"/in/*.svg; do copy_into "$f" "$root/text/formulas/"; done
  for f in "$tmp"/out/*.xml; do
    copy_into "$f" "$root/text/formulas/$(basename "${f%.xml}").xhtml"
  done
  echo "formulas: $(ls "$tmp"/in/*.svg | wc -l) SVG, $(ls "$tmp"/out | wc -l) XHTML"
  rm -rf "$tmp"

  # The table of section 12 refers to four other SVG files; make a copy
  # that contains them, for readers that do not load images in images.
  # (tafel-sec-12.sic.svg is the table as misprinted in 1879.)
  for v in '' .sic; do
    saxon -s:"$root/text/formulas/tafel-sec-12$v.svg" \
          -xsl:"$root/src/inline-svg-images.xsl" \
          -o:"$root/text/formulas/tafel-sec-12-inline$v.svg"
    echo "formulas: tafel-sec-12-inline$v.svg"
  done
}

build_cover() {
  local tmp
  tmp=$(mktemp -d)
  mkdir -p "$root/text/images"
  saxon -s:"$root/src/cover.svg" -xsl:"$root/src/inline-svg-images.xsl" \
        -o:"$tmp/cover.svg"
  node "$root/build/rasterize.mjs" "$BROWSER" "$(native "$tmp")" png 2 "$(native "$tmp/cover.svg")"
  cp "$tmp/cover.png" "$root/text/images/cover.png"
  rm -rf "$tmp"
  echo "cover: text/images/cover.png"
}

# stage_epub <edition> <image-ext> <uuid>:  write the EPUB's files into
# $out/stage-<edition>, and print the list of images it needs.
stage_epub() {
  local edition=$1 ext=$2 uuid=$3
  local stage=$out/stage-$edition
  rm -rf "$stage"
  mkdir -p "$stage/META-INF" "$stage/OEBPS/css" "$stage/OEBPS/images" "$stage/OEBPS/formulas"
  printf 'application/epub+zip' > "$stage/mimetype"
  cat > "$stage/META-INF/container.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>
EOF
  saxon -s:"$root/text/Begriffsschrift.tei.xml" -xsl:"$root/src/epub-x-tei.xsl" \
        -o:"$stage/images.txt" \
        out="$(fileuri "$stage/OEBPS")/" image-ext="$ext" uuid="$uuid" \
        misprints="$MISPRINTS"
  cp "$root/src/frege.css" "$stage/OEBPS/css/frege.css"
  cp "$root/text/images/cover.png" "$stage/OEBPS/images/cover.png"
}

pack() {  # pack <edition> <file.epub>
  rm -f "$out/stage-$1/images.txt"
  python "$root/build/pack_epub.py" "$out/stage-$1" "$out/$2"
}

build_epub() {
  stage_epub "svg$suffix" svg "$UUID_SVG"
  local stage=$out/stage-svg$suffix
  while read -r img; do
    [ -n "$img" ] && cp "$root/text/$img" "$stage/OEBPS/formulas/"
  done < "$stage/images.txt"
  pack "svg$suffix" "Begriffsschrift-1879$suffix.epub"
}

build_eink() {
  local ext=jpg
  [ "$EINK_FORMAT" = png ] && ext=png
  stage_epub "eink$suffix" "$ext" "$UUID_EINK"
  local stage=$out/stage-eink$suffix list
  list=$(mktemp)
  while read -r img; do
    [ -n "$img" ] && native "$root/text/$img" >> "$list"
  done < "$stage/images.txt"
  node "$root/build/rasterize.mjs" "$BROWSER" "$(native "$stage/OEBPS/formulas")" \
       "$EINK_FORMAT" "$EINK_PX" "@$(native "$list")"
  rm -f "$list"
  pack "eink$suffix" "Begriffsschrift-1879-eink$suffix.epub"
}

check() {
  for f in "$out"/*.epub; do
    echo "== EPUBCheck: $(basename "$f")"
    java -jar "$EPUBCHECK_JAR" "$f" || true
  done
}

steps=("$@")
[ ${#steps[@]} -eq 0 ] && steps=(all)
mkdir -p "$out"
for step in "${steps[@]}"; do
  case "$step" in
    formulas) build_formulas ;;
    cover)    build_cover ;;
    epub)     build_epub ;;
    eink)     build_eink ;;
    check)    check ;;
    all)      build_formulas; build_epub; build_eink; check ;;
    *) echo "unknown step: $step" >&2; exit 2 ;;
  esac
done
