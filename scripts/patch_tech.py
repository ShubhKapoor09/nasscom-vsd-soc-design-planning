#!/usr/bin/env python3
"""Add the missing poly.9 and nwell.4 rules to the drc_tests sky130A.tech (Day 3 DRC lab).

poly.9  : poly resistor must be >= 0.48 um from poly and diffusion, but the original
          tech file only checked npres -> N-tap and xhrpoly/uhrpoly -> diffusion.
nwell.4 : every N-well must contain an N-tap (nsc). Implemented as a CIF templayer
          (nwell with no tap) checked with cifmaxwidth in the "full" DRC style.
"""
import sys

src, dst = sys.argv[1], sys.argv[2]
text = open(src).read()

def insert_after(anchor, addition):
    global text
    i = text.index(anchor) + len(anchor)
    text = text[:i] + addition + text[i:]

insert_after('"poly.resistor spacing to N-tap < %d (poly.9)"\n',
    ' spacing npres allpolynonres 480 touching_illegal \\\n'
    '\t"poly.resistor spacing to poly < %d (poly.9)"\n'
    ' spacing npres alldiff 480 touching_illegal \\\n'
    '\t"poly.resistor spacing to diffusion < %d (poly.9)"\n')

insert_after('"xhrpoly/uhrpoly resistor spacing to diffusion < %d (poly.9)"\n',
    '  spacing xhrpoly,uhrpoly,xpc allpolynonres 480 touching_illegal \\\n'
    '\t"xhrpoly/uhrpoly resistor spacing to poly < %d (poly.9)"\n')

insert_after(' templayer dnwell_missing nsonos\n and-not dnwell\n',
    '\n # N-well must contain a tap (nwell.4)\n'
    ' templayer nwell_tapped\n bloat-all nsc nwell\n'
    ' templayer nwell_untapped nwell\n and-not nwell_tapped\n')

insert_after('"SONOS nFET must be in Deep N-well (tunm.6a)"\n',
    'variants (full)\n'
    ' cifmaxwidth nwell_untapped 0 bend_illegal \\\n'
    '\t"Nwell missing tap (nwell.4)"\n'
    'variants (fast),(full)\n')

open(dst, "w").write(text)
print("patched tech written to", dst)
