#!/usr/bin/env bash
# HO-STRATA-017 — rebuilds test-output.txt from the raw bundle captures, in
# acceptance order. Raw files are cat'd, never re-typed (DEC-041 §2). This
# script is committed so the exact assembly is reproducible:
#   bash workflow/evidence/HO-STRATA-017/scripts/assemble-test-output.sh \
#       > workflow/evidence/HO-STRATA-017/test-output.txt
set -u
B=workflow/evidence/HO-STRATA-017
sect() { echo; echo "################ $1 ################"; echo; }
echo "# test-output.txt — HO-STRATA-017 rev 2/3 — rebuilt $(date -u +%FT%TZ) from raw captures in artifacts/"
sect "AC-1 pins"
cat $B/artifacts/ac1-pins.txt
sect "AC-2 determinism (+env64 re-verify)"
cat $B/artifacts/ac2-determinism.txt
sect "AC-3 decode differential"
cat $B/artifacts/ac3-decode.txt
sect "AC-4 prompt differential (time-boxed; 4095 NOT measured)"
cat $B/artifacts/ac4-prompt.txt
sect "AC-4 launch history (kept verbatim: pre-engine path failure; SIGTERM kill)"
cat $B/artifacts/ac4-failed-first-launch.log
echo
cat $B/artifacts/phase4-r2-killed.log
sect "AC-5 GTT/RSS envelope"
cat $B/artifacts/amd-smi-gtt-envelope.txt
echo
cat $B/artifacts/ac5-rss.txt
sect "AC-5/6 envelope driver log (raw)"
cat $B/artifacts/envelope.log
sect "AC-6 dmesg health"
cat $B/artifacts/dmesg-health.txt
sect "AC-7 Qwen regression (both builds)"
cat $B/artifacts/qwen-regression.txt
echo
cat $B/artifacts/ac7.log
sect "AC-10 Strata tree state"
cat $B/artifacts/ac10-tree-clean.txt
sect "runs.tsv (full TSV of record)"
cat $B/artifacts/runs.tsv
