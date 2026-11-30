#!/usr/bin/python3
# SPDX-License-Identifier: GPL-2.0-only
# usage: read-headers.py OUTFILE (from frame-headers.sh)
import re,sys
rows=[]
for l in open(sys.argv[1]):
    m=re.search(r' (\d+\.\d+): lv: .* q=(\d+) s=(\d+) ctr=(\d+) mode=(\d+) h=\{([^}]*)\} m=\{([-\d,]+)\} r=\{([-\d,]+)\}',l)
    if m:
        h=[int(x,16) for x in m[6].split(',')]; ma=[int(x) for x in m[7].split(',')]; r=[int(x)/32 for x in m[8].split(',')]
        rows.append((float(m[1]),int(m[2]),int(m[3]),int(m[4]),int(m[5]),h,sum(ma)/16,sum(r)/16))
print(len(rows)); 
if not rows: sys.exit()
t0=rows[0][0]; last=None; vb={2,3,4,5,12,13,28,29,32,50,51}; pk=None; lp=-9
for x in rows:
    k=(x[4],tuple(v for i,v in enumerate(x[5]) if i not in vb))
    if k!=pk or x[0]-lp>2.5 or (last and x[0]-last[0]>0.5):
        diff=[] if pk is None else [(i,a,b) for i,a,b in zip([i for i in range(64) if i not in vb],pk[1],k[1]) if a!=b]
        print('%.2f q=%d s=%d ctr=%d mode=%d noise=%d level %.1f ref %.1f d=%.1f %s'%(x[0]-t0,x[1],x[2],x[3],x[4],x[5][32],x[6],x[7],x[6]-x[7],diff)); lp=x[0]
    pk=k; last=x
