# Parse stock Android dmesg: per power-key press that wakes the panel, time each step.
import re,sys,statistics as st
L=open(sys.argv[1],errors='replace').read().splitlines()
ev=[]
for l in L:
    m=re.match(r'\[\s*([0-9.]+)\]\s?(.*)',l)
    if m: ev.append((float(m.group(1)),m.group(2)))
presses=[i for i,(t,s) in enumerate(ev) if 'keycode:116,value:1' in s]
keys=['panel_on','unblank','resume_start','fw_done','irq_on','resume_end']
res={k:[] for k in keys}; fw=[]; n=0
for j,i in enumerate(presses):
    end=presses[j+1] if j+1<len(presses) else len(ev)
    t0=ev[i][0]; c={}
    for t,s in ev[i:end]:
        def put(k):
            c.setdefault(k,t)
        if 'DSI_CMD_SET_ON' in s: put('panel_on')
        elif 'Notification type:2, early_trigger:0' in s: put('unblank')
        elif 'nvt_ts_resume' in s and ': start' in s: put('resume_start')
        elif 'Update firmware success' in s:
            put('fw_done'); m=re.search(r'<(\d+) us>',s)
            if m: fw.append(int(m.group(1))/1e3)
        elif 'nvt_irq_enable' in s and 'enable=1' in s: put('irq_on')
        elif 'nvt_ts_resume' in s and ': end' in s: put('resume_end')
    if 'unblank' not in c: continue
    n+=1
    for k in keys:
        if k in c: res[k].append(1e3*(c[k]-t0))
    print(f'wake {n}: '+' '.join(f'{k}=+{1e3*(c[k]-t0):.0f}' for k in keys if k in c))
print(f'MEAN over {n} wakes (ms after power key): '+' | '.join(f'{k} {st.mean(v):.0f} [{min(v):.0f}-{max(v):.0f}]' for k,v in res.items() if v))
if fw: print('driver-reported firmware download: mean %.1f ms [%.1f-%.1f]'%(st.mean(fw),min(fw),max(fw)))
