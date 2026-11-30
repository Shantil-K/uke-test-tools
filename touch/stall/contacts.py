#!/usr/bin/python3
# SPDX-License-Identifier: GPL-2.0-only
# Logs touch contacts sent to the desktop and changes of the NT36532 driver
# state for SECONDS (default 8 h). Run as root on the tablet.
# usage: contacts.py [SECONDS] [LOGFILE]
import os,struct,select,time,re,sys,glob
DUR=float(sys.argv[1]) if len(sys.argv)>1 else 28800
LOG=sys.argv[2] if len(sys.argv)>2 else '/var/tmp/allrec.log'
DEV=next('/dev/input/'+e.split('/')[4] for e in glob.glob('/sys/class/input/event*/device/name') if open(e).read().strip()=='Xiaomi Pad 7 Touchscreen')
out=open(LOG,'w',buffering=1); ev=os.open(DEV,os.O_RDONLY|os.O_NONBLOCK)
p=select.poll(); p.register(ev,select.POLLIN); t0=time.time(); last=None; nxt=t0; evs=0; S='/sys/bus/spi/devices/spi1.0/input_stats'; ns=0
while time.time()-t0<DUR:
    if p.poll(50):
        try: d=os.read(ev,24*256)
        except BlockingIOError: d=b''
        for i in range(0,len(d),24):
            s,us,ty,co,va=struct.unpack('qqHHi',d[i:i+24]); evs+=1
            if (ty==3 and co in (0x2f,0x39)) or (ty==1 and co==0x14a): out.write('%s.%03d EV %s %d\n'%(time.strftime('%T',time.localtime(s)),us//1000,{0x2f:'slot',0x39:'track',0x14a:'touch'}[co],va))
    if time.time()>=ns:
        ns=time.time()+0.2; st=open(S).read(); k=dict(re.findall(r'(\w+)=(\S+)',st)); key=tuple(k.get(x) for x in('active','errors','calibrated','ready','fault','suspended','irq_enabled','baseline_reused','reuse_replaced','fast_calibration'))
        if key!=last: out.write('%s ST %s\n'%(time.strftime('%T'),key)); last=key
    if time.time()>=nxt: out.write('%s SEC packets=%s evs=%d\n'%(time.strftime('%T'),k['packets'],evs)); nxt+=5
