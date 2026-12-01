#!/usr/bin/env bash
# HO-STRATA-017 AC-5 + AC-6 — the resource envelope around ONE dedicated
# 64-token run (env64). The GTT poller runs only around this run, never around
# a timed AC-3/AC-4 pair (handoff §6: the 0.2 s poll must not distort the
# measurement). Writes raw captures under $CAP; every exit code is printed.
#
# Usage: run_envelope.sh   (run from the workflow repo root; no args)
set -u
CAP=/tmp/opencode/HO-STRATA-017
OUT=$CAP/runs
mkdir -p "$OUT"
cd /home/kupipi/Documents/git/gfx1150-inference
W=workflow/evidence/HO-STRATA-017/scripts/walltime_run.py

dmesg -T > "$CAP/dmesg-before.txt" 2>&1; echo "dmesg-before exit $?"
/usr/bin/amd-smi metric -g 0 -m > "$CAP/gtt-pre.txt" 2>&1; echo "gtt-pre exit $?"

rm -f "$CAP/gtt-stop"
bash workflow/evidence/HO-STRATA-017/scripts/gtt_poll.sh "$CAP/gtt-stop" "$CAP/gtt-poll.tsv" &
POLL=$!
echo "poller pid $POLL @ $(date -u +%FT%TZ)"

python3 $W env64 5 64 p1 "$OUT"; echo "env64 exit $?"

touch "$CAP/gtt-stop"; wait $POLL; echo "poller exit $?"
/usr/bin/amd-smi metric -g 0 -m > "$CAP/gtt-post.txt" 2>&1; echo "gtt-post exit $?"
dmesg -T > "$CAP/dmesg-after.txt" 2>&1; echo "dmesg-after exit $?"

awk -F'\t' '$2!="NA"&&$2+0>0{if($2>m)m=$2; n++; if(p!=""){d=$1-p; s+=d; if(d>mx)mx=d} p=$1}
     END{printf "samples=%d peak_USED_GTT_MB=%d mean_gap=%.2fs max_gap=%.2fs\n", n, m, s/(n-1), mx}' \
     "$CAP/gtt-poll.tsv"
grep -E "TOTAL_GTT|USED_GTT" "$CAP/gtt-pre.txt"  | sed 's/^/pre  /'
grep -E "TOTAL_GTT|USED_GTT" "$CAP/gtt-post.txt" | sed 's/^/post /'
grep -E "Elapsed|Maximum resident|Swaps" "$OUT/env64.time.txt" | sed 's/^/env64 time-v: /'

diff "$CAP/dmesg-before.txt" "$CAP/dmesg-after.txt" | grep '^> ' > "$CAP/dmesg-new.txt"; echo "new-lines grep exit $? ($?=1 means none new)"
grep -iE "amdgpu.*(error|reset|fault|timeout|MES|ring)" "$CAP/dmesg-new.txt"; echo "amdgpu grep exit $?"
echo "ENVELOPE DONE @ $(date -u +%FT%TZ)"
