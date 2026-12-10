#!/usr/bin/env bash
# HO-STRATA-021 — one-entry reproduction driver (QAQC AC-3/AC-4/AC-5/AC-6).
# Assumes the post-fix build (AC-1 already run) and the oracle binary present.
# Stages everything under $OUT (default /tmp/opencode/HO-STRATA-021), then:
#   1. engine 512 r1 + r2  (scripts/run_engine_p512.sh; ~5-6 min each — AC-3/AC-6)
#   2. parity vs oracle    (scripts/parity_check.sh; oracle transcript reused or
#      re-run with run_oracle_p512.sh — ~8 s)
#   3. HO-019 regression driver with OUT pointed here (16-token gate 0/48,
#      Qwen both builds, unit tests, build-hip re-hash) — AC-4/AC-5
#   4. a fresh oracle 512 run (determinism of the reference too)
# Exit 0 iff all verdicts pass. The gate/oracle steps are the HO-016/019
# conventions verbatim; no prompt or greedy tuning anywhere.
set -u
ROOT=$(pwd)  # gfx1150-inference
S=$ROOT/workflow/evidence/HO-STRATA-021/scripts
OUT=${OUT:-/tmp/opencode/HO-STRATA-021}
R=$OUT/runs
mkdir -p "$R"
fails=0

echo "== engine 512 r1/r2 (long: ~2 x 5-6 min)"
bash "$S/run_engine_p512.sh" r1; [ $? -eq 0 ] || { echo "FAIL engine r1"; fails=$((fails+1)); }
bash "$S/run_engine_p512.sh" r2; [ $? -eq 0 ] || { echo "FAIL engine r2"; fails=$((fails+1)); }

echo "== oracle 512 (fresh)"
bash "$S/run_oracle_p512.sh"; [ $? -eq 0 ] || { echo "FAIL oracle"; fails=$((fails+1)); }

echo "== parity + determinism verdict"
bash "$S/parity_check.sh" "$R" | tee "$OUT/parity-512.txt"
[ ${PIPESTATUS[0]} -eq 0 ] || fails=$((fails+1))

echo "== HO-019 regression driver (gate 0/48, Qwen x2, unit tests)"
STRATA_DIR=/home/kupipi/Documents/git/strata OUT="$OUT" \
  bash "$ROOT/workflow/evidence/HO-STRATA-019/scripts/gate_regress.sh" > "$OUT/regress-summary.txt" 2>&1
c=$?
echo "gate_regress exit: $c"; cat "$OUT/regress-summary.txt"
[ "$c" -eq 0 ] || fails=$((fails+1))

echo "== gate_check verdict file"
python3 "$ROOT/workflow/evidence/HO-STRATA-019/scripts/gate_check.py" "$R" > "$OUT/token-gate.txt" 2>&1
c=$?; echo "gate_check exit: $c" >> "$OUT/token-gate.txt"; tail -6 "$OUT/token-gate.txt"
[ "$c" -eq 0 ] || fails=$((fails+1))

echo "run_all summary: $fails failures"
[ "$fails" -eq 0 ]
