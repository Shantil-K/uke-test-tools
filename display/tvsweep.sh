#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Run on the PC. For each KWin mode N: set it on the tablet (tvmode.sh), then
# ask an LG webOS TV (rooted, SSH as root, e.g. via webOS Homebrew) which HDMI
# signal it receives, and time how long it takes to lock.
#
# Needs key-based SSH to both:  TABLET=user@tablet  TV=root@tv
# and passwordless sudo on the tablet for the debugfs reads in tvmode.sh
# (or run tvmode.sh manually).
# usage: TABLET=me@192.168.1.20 TV=root@192.168.1.30 ./tvsweep.sh 1 2 3 ...
set -u
: "${TABLET:?set TABLET=user@host}" "${TV:?set TV=root@host}"
TOOLS=${TOOLS:-uke-test-tools/display}   # path of this directory on the tablet
LIMIT=${LIMIT:-25}                         # seconds to wait for the TV to lock

tvq() {
	timeout 8 ssh -tt -o BatchMode=yes "$TV" \
		'luna-send -n 1 luna://com.webos.service.videooutput/getStatus "{}" </dev/null; exit' 2>/dev/null |
	tr -d '\r' | python3 -c '
import sys, json
try:
    v = [x for x in json.load(sys.stdin)["video"] if x["sink"] == "MAIN"][0]
    vi = v.get("videoInfo") or {}
    print("%s %dx%d@%s muted=%s enc=%s" % ("conn" if v["connected"] else "nosig",
          v["width"], v["height"], v["frameRate"], v["muted"], vi.get("pixelEncoding", "-")))
except Exception as e:
    print("err", e)'
}

for n in "$@"; do
	ssh -o BatchMode=yes "$TABLET" "$TOOLS/ks.sh --dpms on >/dev/null"
	out=$(ssh -o BatchMode=yes "$TABLET" "$TOOLS/tvmode.sh $n" 2>&1 | tr '\n' ' ')
	want=$(grep -oE 'kwin: [0-9]+:[0-9]+x[0-9]+' <<<"$out" | sed 's/.*://')
	bpp=$(grep -oE 'bpp = [0-9]+' <<<"$out" | grep -oE '[0-9]+')
	t0=$(date +%s.%N); res=TIMEOUT
	while :; do
		s=$(tvq); el=$(echo "$(date +%s.%N) - $t0" | bc)
		if [[ $s == "conn $want@"* && $s == *muted=False* ]]; then res="OK +$(printf %.1f "$el")s  $s"; break; fi
		(( $(echo "$el > $LIMIT" | bc) )) && { res="FAIL  last: $s"; break; }
		sleep 0.5
	done
	echo "mode $n ($want, ${bpp:-?}bpp): $res"
done
