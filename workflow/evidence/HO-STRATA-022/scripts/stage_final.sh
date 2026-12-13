#!/usr/bin/env bash
# HO-STRATA-022 — final GPU serial chain: AC-7 re-run (pinned baseline binary),
# then the after-queue for cfg=off (Step A alone) and cfg=on (A+B shipped).
set -u
S=/tmp/opencode/HO-STRATA-022
mv "$S/ac7" "$S/ac7-invalid-treebinary" 2>/dev/null
mkdir -p "$S/ac7"
bash "$S/scripts/ac7_attention.sh" > "$S/ac7-driver.txt" 2>&1
echo "ac7-rerun exit $?  ($(date -u +%FT%TZ))"
bash "$S/scripts/after_measure.sh" off > "$S/after-off-driver.txt" 2>&1
echo "after-off exit $?  ($(date -u +%FT%TZ))"
bash "$S/scripts/after_measure.sh" on > "$S/after-on-driver.txt" 2>&1
echo "after-on exit $?  ($(date -u +%FT%TZ))"
tail -2 "$S/after-off-driver.txt" "$S/after-on-driver.txt"
