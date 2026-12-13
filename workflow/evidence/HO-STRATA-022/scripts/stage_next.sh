#!/usr/bin/env bash
# HO-STRATA-022 — GPU serial chain after the before-queue:
#   1) AC-7 attention re-measure on the pinned baseline binary (rocprof p1024)
#   2) full rebuild (-j) + gate probes fused ON and OFF
# Launch only while nothing else touches the GPU.
set -u
S=/tmp/opencode/HO-STRATA-022
while pgrep -f "bash scripts/before_measure.sh" >/dev/null; do sleep 20; done
echo "before-queue done: $(date -u +%FT%TZ)"
bash "$S/scripts/ac7_attention.sh" > "$S/ac7-driver.txt" 2>&1
echo "ac7 exit $?  ($(date -u +%FT%TZ))"
bash "$S/scripts/after_build_probe.sh" > "$S/probe-driver.txt" 2>&1
echo "probe chain exit $?  ($(date -u +%FT%TZ))"
tail -12 "$S/probe-driver.txt"
