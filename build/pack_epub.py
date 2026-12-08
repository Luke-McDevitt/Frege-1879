"""pack_epub.py:  zip a staged EPUB folder into an .epub file.

Usage:  python build/pack_epub.py <staged-folder> <out.epub>

The OCF container format wants the file 'mimetype' first in the archive
and stored without compression; everything else is deflated.

Revisions:
  2026-12-07 : fork : made this script
"""
import os
import sys
import zipfile

src, dest = sys.argv[1], sys.argv[2]
if os.path.exists(dest):
    os.remove(dest)
with zipfile.ZipFile(dest, 'w') as z:
    z.write(os.path.join(src, 'mimetype'), 'mimetype', compress_type=zipfile.ZIP_STORED)
    for folder, dirs, files in os.walk(src):
        dirs.sort()
        for name in sorted(files):
            path = os.path.join(folder, name)
            arc = os.path.relpath(path, src).replace(os.sep, '/')
            if arc != 'mimetype':
                z.write(path, arc, compress_type=zipfile.ZIP_DEFLATED)
print(dest, os.path.getsize(dest), 'bytes')
