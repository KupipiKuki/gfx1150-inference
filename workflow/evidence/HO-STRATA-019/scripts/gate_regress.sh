#!/usr/bin/env bash
# HO-STRATA-019 AC-4/AC-5/AC-6 — regression drivers on the fit-guard build.
#
# Captures, all under $RUNS (raw transcripts, exit codes echoed after each
# command; non-zero-exit-tolerant joins use `;` per DEC-041 §2):
#   AC-4  token gate re-run: Q4_K reference oracle x3 and engine x3, S5
#         prompts P1/P2/P3, 16 greedy tokens each; verdict by
#         scripts/gate_check.py (0/48).  No logits dumps (token lines are
#         dump-independent — HO-016 ac7-nodump precedent).
#   AC-5  Qwen 32-ID regression: exact HO-016/HO-017 command on
#         build-deepseek/strata AND build-hip/strata; gen line extracted and
#         diffed against workflow/evidence/HO-STRATA-007/artifacts/
#         generated-token-ids.txt; the two .ids files must be cmp-identical;
#         build-hip/strata re-hashed after ALL runs (must stay d58ee239…).
#   AC-6  build-deepseek model_family_test and gguf_geometry_test exit 0.
#
# Env overrides: STRATA_DIR, OUT (staging root). Exit 0 iff every step below
# the engine/oracle captures succeeded.
set -u
# Resolve the script directory BEFORE any cd (RW-HO-STRATA-019-1: the checker
# path must not depend on the caller's cwd or on $0 being absolute/relative).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STRATA=${STRATA_DIR:-/home/kupipi/Documents/git/strata}
OUT=${OUT:-/tmp/opencode/HO-STRATA-019}
RUNS=$OUT/runs
PACK=/home/kupipi/.cache/huggingface/hub/models--Lucy-in-the-Sky--deepseek-moe-16b-base-Q4_K_M-GGUF/snapshots/1f2b397cdb560ffb519aa8371d2f9eebae50d34d/deepseek-moe-16b-base-q4_k_m.gguf
QWEN=/home/kupipi/Documents/models/gguf/qwen3.6-35b-a3b/Qwen3.6-35B-A3B-UD-Q4_K_XL.gguf
ORACLE=/tmp/opencode/oracle_s5
LIBORACLE=/tmp/opencode/llama-ref/build/bin
HO007=/home/kupipi/Documents/git/gfx1150-inference/workflow/evidence/HO-STRATA-007/artifacts/generated-token-ids.txt
mkdir -p "$RUNS"
cd "$STRATA" || exit 9
fails=0
run() { # outfile; rest = command
  local f=$1; shift
  echo "\$ $*" >> "$f.meta"
  "$@" > "$f" 2>&1
  local c=$?
  echo "exit: $c" >> "$f.meta"
  return $c
}

# ---------------------------------------------------------------- AC-4 gate
for i in 1 2 3; do
  case $i in
    1) T=549,6077,280,7239,317 ;;
    2) T=1558,962,7,64,11,270,1780,185,300,972 ;;
    3) T=21477,6663,8247,418 ;;
  esac
  run "$RUNS/q4k_p${i}_tokens.txt" env LD_LIBRARY_PATH=$LIBORACLE "$ORACLE" --model "$PACK" --tokens "$T" --n 16
  [ $? -eq 0 ] || { echo "FAIL oracle p$i"; fails=$((fails+1)); }
  run "$RUNS/engine_p${i}_tokens.txt" env LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib ./build-deepseek/strata --native "$PACK" --tokens "$T" --max-new 16
  [ $? -eq 0 ] || { echo "FAIL engine p$i"; fails=$((fails+1)); }
done
python3 "$SCRIPT_DIR/gate_check.py" "$RUNS" > "$OUT/token-gate.txt" 2>&1
c=$?; echo "gate_check exit: $c" >> "$OUT/token-gate.txt"
[ "$c" -eq 0 ] || { echo "FAIL token gate"; fails=$((fails+1)); }

# ---------------------------------------------------------------- AC-5 Qwen
qwen() { # build outfile
  local b=$1 f=$2
  run "$RUNS/$f" env LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib "./$b" --native "$QWEN" --tokens 760,6511,314,9338,369 --n 32 --max-context 1024
  local c=$?
  grep '^gen: ' "$RUNS/$f" | head -1 | sed 's/^gen: //' > "$RUNS/$f.ids"
  echo "qwen $b exit: $c | ids: $(wc -w < "$RUNS/$f.ids")"
  [ "$c" -eq 0 ] || { fails=$((fails+1)); }
}
qwen build-deepseek/strata qwen-build-deepseek.txt
diff "$RUNS/qwen-build-deepseek.txt.ids" "$HO007" > "$RUNS/qwen-diff-deepseek.txt" 2>&1
echo "diff build-deepseek vs HO-007 exit: $? (expect 0)" >> "$RUNS/qwen-diff-deepseek.txt"
grep -q "exit: 0" "$RUNS/qwen-diff-deepseek.txt" || { echo "FAIL qwen deepseek diff"; fails=$((fails+1)); }
qwen build-hip/strata qwen-build-hip.txt
cmp "$RUNS/qwen-build-deepseek.txt.ids" "$RUNS/qwen-build-hip.txt.ids" && echo "cmp deepseek-vs-hip: identical"
[ $? -eq 0 ] || { echo "FAIL qwen cross-build cmp"; fails=$((fails+1)); }
sha256sum build-hip/strata | tee "$RUNS/build-hip-after-all.txt"
grep -q "^d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858" "$RUNS/build-hip-after-all.txt" || { echo "FAIL build-hip modified"; fails=$((fails+1)); }

# ---------------------------------------------------------------- AC-6 tests
run "$RUNS/model_family_test.txt" ./build-deepseek/model_family_test
[ $? -eq 0 ] || { echo "FAIL model_family_test"; fails=$((fails+1)); }
run "$RUNS/gguf_geometry_test.txt" ./build-deepseek/gguf_geometry_test
[ $? -eq 0 ] || { echo "FAIL gguf_geometry_test"; fails=$((fails+1)); }

echo "regress summary: $fails failures"
[ "$fails" -eq 0 ]
