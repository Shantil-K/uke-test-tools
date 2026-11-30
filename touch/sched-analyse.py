#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Analyse a wake-sched.sh trace: what delays the NT36532 boot worker.

usage: sched-analyse.py /var/tmp/wake-sched.txt
Finds the kworker woken by the panel's first-frame thread (card2-crtc0),
then splits its time until the first touch interrupt into running,
waiting for a CPU (and who held it), DMA completion sleeps and timers.
"""
import collections
import re
import sys

lines = open(sys.argv[1]).read().splitlines()
mark = [l for l in lines if "MARK on" in l]
t0 = float(re.search(r"([0-9]+\.[0-9]+):", mark[0]).group(1)) if mark else 0.0
ev = []
for l in lines:
    m = re.match(r"\s*(\S+)-(\d+)\s+\[(\d+)\]\s+\S+\s+([0-9.]+):\s+(\w+):\s*(.*)", l)
    if m:
        ev.append(((float(m.group(4)) - t0) * 1000, int(m.group(3)), m.group(1),
                   m.group(5), m.group(6)))

wakes = [(t, re.search(r"pid=(\d+)", r).group(1)) for t, c, comm, n, r in ev
         if n == "sched_wakeup" and comm == "card2-crtc0" and "comm=kworker" in r]
first_touch = next((t for t, c, comm, n, r in ev
                    if n == "irq_handler_entry" and "spi1.0" in r), None)
if not wakes or first_touch is None:
    sys.exit("no worker wakeup by card2-crtc0 or no touch interrupt in the trace")
start, pid = wakes[-1] if len(wakes) == 1 else min(
    wakes, key=lambda w: abs(first_touch - w[0]) if w[0] < first_touch else 1e9)
print(f"panel ready -> worker {pid} at {start:.0f} ms, first touch IRQ at {first_touch:.0f} ms "
      f"({first_touch - start:.0f} ms)")

run = 0.0; on = None; woke = None; out = None
waits = collections.defaultdict(float); sleeps = collections.defaultdict(float)
for i, (t, c, comm, n, r) in enumerate(ev):
    if not start <= t <= first_touch:
        continue
    if n == "sched_switch":
        if f"next_pid={pid} " in r:
            on = t
            if woke is not None:
                holder = re.search(r"prev_comm=(.+?) prev_pid", r).group(1)
                waits[holder] += t - woke
                woke = None
        if f"prev_pid={pid} " in r:
            if on is not None:
                run += t - on
            on = None
            out = t
    if n == "sched_wakeup" and f"pid={pid} " in r:
        woke = t
        if out is not None:
            prev = [x for x in ev[max(0, i - 4):i] if x[1] == c]
            why = "timer" if any("arch_timer" in x[4] or "TIMER" in x[4] for x in prev) else "io/irq"
            sleeps[why] += t - out
            out = None
print(f"running {run:.1f} ms")
print("sleeping:", {k: round(v, 1) for k, v in sleeps.items()})
print("runnable, waiting for a CPU held by:", {k: round(v, 1) for k, v in waits.items() if v > 0.5})
