#!/usr/bin/env bash
# HO-STRATA-017 AC-5 — light GTT poller (handoff §6: "0.2 s so it does not
# distort the measurement"). Appends "unixtime.NS<TAB>USED_GTT_MB" until the
# stop-flag file appears. The amd-smi call itself takes ~0.1-0.3 s, so the
# achieved cadence is recorded by the timestamps in the output.
#
# Usage: gtt_poll.sh STOP_FLAG_FILE OUT_TSV
set -u
stop=$1
out=$2
: > "$out"
while [ ! -f "$stop" ]; do
    gtt=$(/usr/bin/amd-smi metric -g 0 -m 2>/dev/null | awk '/USED_GTT/{print $2}')
    printf '%s\t%s\n' "$(date +%s.%N)" "${gtt:-NA}" >> "$out"
    sleep 0.2
done
