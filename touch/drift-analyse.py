#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Summarise NT36532 wake_drift maps (s16 per node, 40 rows x 60 columns).

usage: drift-analyse.py DIR     (DIR holds drift-1.bin, drift-2.bin, ...)
"""
import collections
import glob
import statistics
import struct
import sys

ROWS, COLS, NOISE = 40, 60, 40
files = sorted(glob.glob(f"{sys.argv[1]}/drift-*.bin"),
               key=lambda f: int(f.rsplit("-", 1)[1].split(".")[0]))
maps = [struct.unpack(f"<{ROWS * COLS}h", open(f, "rb").read()) for f in files]
for i, m in enumerate(maps, 1):
    big = [(k // COLS, k % COLS, v) for k, v in enumerate(m) if abs(v) >= NOISE]
    hist = collections.Counter(min(abs(v) // 10, 9) * 10 for v in m)
    print(f"wake {i}: {len(big)} nodes >= {NOISE} (positive {sum(v > 0 for *_, v in big)}), "
          f"|drift| histogram {dict(sorted(hist.items()))}")
sets = [{k for k, v in enumerate(m) if abs(v) >= NOISE} for m in maps]
print("overlap with previous wake:", [len(a & b) for a, b in zip(sets, sets[1:])])
mean = [statistics.mean(m[k] for m in maps) for k in range(ROWS * COLS)] if maps else []
print("nodes with |mean drift| >= 30 over all wakes:", sum(abs(x) >= 30 for x in mean))
