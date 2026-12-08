"""sync_kb.py:  copy the formula transcripts (text/formulas/*.kB) into the
<formula> elements of the TEI, so that the transcript in the TEI is the
one that was parsed and drawn.

Usage:  python build/sync_kb.py [--check] [--rename OLD=NEW ...]

  --check        only report differences; change nothing (exit 1 if any)
  --rename A=B   give the FIRST <formula xml:id="A"> the id B (for ids the
                 transcript used twice; B.kB must exist)

The TEI is edited as text, so its layout, entities and comments stay as
they are; only the content of differing <formula> elements is replaced.

Revisions:
  2026-12-07 : fork : made this script
"""
import html
import os
import re
import sys

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
tei_path = os.path.join(root, 'text', 'Begriffsschrift.tei.xml')
fdir = os.path.join(root, 'text', 'formulas')

check = '--check' in sys.argv
renames = [a.split('=', 1) for a in sys.argv[1:] if '=' in a]

with open(tei_path, encoding='utf-8', newline='') as f:
    tei = f.read()

for old, new in renames:
    tei, n = re.subn(r'(<formula\b[^>]*\bxml:id=")' + re.escape(old) + r'"',
                     r'\g<1>' + new + '"', tei, count=1)
    print(f'rename first {old} -> {new}: {"done" if n else "NOT FOUND"}')

pat = re.compile(r'(<formula\b[^>]*\bxml:id="([^"]+)"[^>]*>)(.*?)(</formula>)', re.S)
norm = lambda s: ' '.join(s.split())
changed = []


def replace(m):
    start, fid, body, end = m.groups()
    kb = os.path.join(fdir, fid + '.kB')
    if not os.path.exists(kb) or '<' in body:
        return m.group(0)
    with open(kb, encoding='utf-8') as f:
        text = f.read().strip()
    if norm(html.unescape(body)) == norm(text):
        return m.group(0)
    changed.append(fid)
    return start + html.escape(text, quote=False) + end


new_tei = pat.sub(replace, tei)
print(f'{len(changed)} formula(s) differ from their .kB: {" ".join(changed)}')
if check:
    sys.exit(1 if changed else 0)
with open(tei_path, 'w', encoding='utf-8', newline='') as f:
    f.write(new_tei)
print('TEI updated' if changed or renames else 'TEI unchanged')
