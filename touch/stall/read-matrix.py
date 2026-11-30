#!/usr/bin/python3
# SPDX-License-Identifier: GPL-2.0-only
# usage: read-matrix.py PREFIX.trace (from dump-matrix.sh)
import re,sys,collections
q=[];fr={}
for l in open(sys.argv[1]):
    m=re.search(r' (\d+\.\d+): (nv[qdr]\d?): \(',l)
    if not m: continue
    if m[2]=='nvq': q.append(int(re.search(r' q=(\d+)',l)[1])); s=re.search(r' s=(\d+)',l)[1]; continue
    v=[int(x) for g in re.findall(r'\{([-\d,]+)\}',l) for x in g.split(',')]
    fr.setdefault(m[2][2],{}).setdefault(int(m[2][3]),[]).append(v)
def full(n,i): return sum((fr[n][e][i] for e in range(4)),[])
N=min(len(x) for n in fr.values() for x in n.values()); print('frames',len(q),'quiet',sorted(set(q)),'samples',s)
for i in (0,N//2,N-1):
    d=full('d',i); r=full('r',i); print('max',max(d),'min',min(d),'med',sorted(d)[1200],'>=40:',sum(x>=40 for x in d),'>=70:',sum(x>=70 for x in d),'<=-40:',sum(x<=-40 for x in d),'ref med',sorted(r)[1200]//32)
