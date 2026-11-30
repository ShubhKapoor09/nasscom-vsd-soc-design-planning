#!/usr/bin/env python3
"""Append the cell groups of one liberty file to another (single merged .lib).
Usage: merge_lib.py <base.lib> <cells.lib> <out.lib>
"""
import sys

base, cells, out = sys.argv[1:4]
b = open(base).read()
c = open(cells).read()
first = c.index('    cell (')
body = c[first:c.rstrip().rfind('}')]          # all cell groups, without the library's closing brace
end = b.rstrip().rfind('}')
open(out, 'w').write(b[:end] + body + '}\n')
print('wrote', out)
