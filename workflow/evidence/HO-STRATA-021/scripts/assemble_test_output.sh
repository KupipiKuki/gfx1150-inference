#!/usr/bin/env bash
# HO-STRATA-021 — rebuild test-output.txt from the raw bundle captures, in
# acceptance order; raw files are cat'd, never re-typed (DEC-041 §2). Run
# from the gfx1150-inference repo root:
#   bash workflow/evidence/HO-STRATA-021/scripts/assemble_test_output.sh \
#       > workflow/evidence/HO-STRATA-021/test-output.txt
set -u
B=workflow/evidence/HO-STRATA-021
sect() { echo; echo "################ $1 ################"; echo; }
echo "# test-output.txt — HO-STRATA-021 — rebuilt $(date -u +%FT%TZ) from raw captures in artifacts/"
sect "Environment"
cat $B/artifacts/env.txt
sect "AC-1 build (post-fix, exit 0; pre-existing warning noted in commands.log)"
tail -8 $B/artifacts/ac1-build.txt
sect "AC-2 buffer (grep absent + post-fix excerpt with line cites)"
cat $B/artifacts/ac2-buffer.txt
sect "AC-3 512-token parity (oracle, engine r1/r2 transcripts + verdict)"
cat $B/artifacts/runs/oracle_p512.txt.meta $B/artifacts/runs/oracle_p512.txt
cat $B/artifacts/runs/engine_p512_r1.txt.meta $B/artifacts/runs/engine_p512_r1.txt
cat $B/artifacts/runs/engine_p512_r2.txt.meta $B/artifacts/runs/engine_p512_r2.txt
cat $B/artifacts/parity-512.txt
sect "AC-4 token gate (gate_check.py verdict)"
cat $B/artifacts/token-gate.txt
sect "AC-4/5/6 regression driver summary (gate_regress.sh, raw)"
cat $B/artifacts/regress-summary.txt
sect "AC-5 Qwen diff vs signed HO-007 ids"
cat $B/artifacts/runs/qwen-diff-deepseek.txt
echo
cat $B/artifacts/runs/build-hip-after-all.txt
sect "AC-7 patch stats (per-base and cumulative) + patch export"
cat $B/artifacts/ac7-stats.txt
sect "AC-1/AC-7 patch apply-check (series tree identity + 0006 applies)"
cat $B/patches/apply-check.txt
sect "AC-8 check_bundle final verdict"
tail -6 $B/artifacts/check_bundle.txt
