#!/usr/bin/env python3
"""Extract one cell (plus the library header) from a liberty file into a standalone .lib.
Usage: extract_lib_cell.py <in.lib> <cell> <out.lib> <library_name>
"""
import re, sys

src, cell, out, libname = sys.argv[1:5]
text = open(src).read()
first_cell = text.index('    cell (')
header = text[:first_cell]
header = re.sub(r'library\s*\("[^"]*"\)', f'library ("{libname}")', header, count=1)

start = text.index(f'cell ("{cell}")')
start = text.rfind('\n', 0, start) + 1
depth, i = 0, text.index('{', start)
while True:
    if text[i] == '{':
        depth += 1
    elif text[i] == '}':
        depth -= 1
        if depth == 0:
            break
    i += 1
open(out, 'w').write(header + text[start:i + 1] + '\n}\n')
print(f'wrote {out} ({cell})')
