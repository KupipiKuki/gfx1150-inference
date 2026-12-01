#!/usr/bin/env bash
# HO-STRATA-019 AC-2/AC-3 — DeepSeek context fit guard test.
#
# Negative (the guard fires): prompts 4096 + 1, 4095 + 2, 5000 + 1 tokens
# must each exit 2 with the named "context fit guard" refusal (prompt length,
# --max-new, the 4096 cap, the remedy) and WITHOUT any "after model load"
# line, in < 5 s each — proof the refusal happens before load_model() and
# before alloc_buffers() (the dispatch in generate.cpp reads the GGUF header
# only).  5000 + 1 uses --max-context 5000 to show the 4096 clamp is the
# effective window.  The fourth refusal (5 + 5000, --max-context 5000)
# exercises the max_new > ctx branch of the same guard (beyond-spec, cheap,
# same before-load path).
#
# Positive (AC-3): the 5-token S5 P1 prompt with --max-new 64 (default
# --max-context 1024, as in HO-016) must exit 0, generate exactly 64 ids,
# and its first 16 must equal the signed S5 P1 line
# (HO-STRATA-010 run1.txt / HO-016 AC-3).
#
# Env overrides: STRATA_DIR, PACK, BIN_REL (default build-deepseek/strata),
# OUT (capture dir, default /tmp/opencode/HO-STRATA-019/guard).
# Raw transcripts are written to $OUT/<case>.txt.  Exit 0 iff every check
# passed.
set -u
# Resolve the script directory BEFORE any cd (RW-HO-STRATA-019-1 F-2: same
# hardening as gate_regress.sh — the generator path must not depend on the
# caller's cwd or on $0's form).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STRATA=${STRATA_DIR:-/home/kupipi/Documents/git/strata}
BIN_REL=${BIN_REL:-build-deepseek/strata}
PACK=${PACK:-/home/kupipi/.cache/huggingface/hub/models--Lucy-in-the-Sky--deepseek-moe-16b-base-Q4_K_M-GGUF/snapshots/1f2b397cdb560ffb519aa8371d2f9eebae50d34d/deepseek-moe-16b-base-q4_k_m.gguf}
OUT=${OUT:-/tmp/opencode/HO-STRATA-019/guard}
GEN="$SCRIPT_DIR/gen_tokens.py"
export LD_LIBRARY_PATH=${LD_LIBRARY_PATH:-/opt/rocm/core-10.1/lib}
P1=549,6077,280,7239,317
SIGNED_P1="8913 13 185 40619 317 254 6077 280 7239 13 185 40619 317 254 6077 280"
mkdir -p "$OUT"
cd "$STRATA" || exit 9
fails=0

refuse() { # name n_prompt max_new max_context
  local name=$1 n=$2 mn=$3 mc=$4 t start end code el ok notes
  t=$(python3 "$GEN" "$n") || { echo "FAIL $name: generator error"; fails=$((fails+1)); return; }
  start=$(date +%s%N)
  "./$BIN_REL" --native "$PACK" --tokens "$t" --max-new "$mn" --max-context "$mc" > "$OUT/$name.txt" 2>&1
  code=$?
  end=$(date +%s%N); el=$(( (end - start) / 1000000 ))
  ok=1; notes=""
  [ "$code" -eq 2 ]                      || { ok=0; notes="$notes exit=$code(want 2)"; }
  grep -q "context fit guard" "$OUT/$name.txt" || { ok=0; notes="$notes no-named-message"; }
  grep -q "4096" "$OUT/$name.txt"             || { ok=0; notes="$notes no-4096-cap"; }
  grep -q "Remedy" "$OUT/$name.txt"           || { ok=0; notes="$notes no-remedy"; }
  grep -q "after model load" "$OUT/$name.txt" && { ok=0; notes="$notes after-model-load-line-present"; }
  [ "$el" -lt 5000 ]                     || { ok=0; notes="$notes too-slow=${el}ms"; }
  if [ "$ok" -eq 1 ]; then
    echo "PASS $name: prompt=$n max-new=$mn max-context=$mc -> exit 2, named refusal, no 'after model load', ${el} ms (< 5000 ms)"
  else
    echo "FAIL $name:${notes:- known} (${el} ms)"; fails=$((fails+1))
  fi
}

positive() { # name tokens max_new expected_count first16
  local name=$1 t=$2 mn=$3 want=$4 first16 want16 start end code gen ids n ok notes
  want16=$5
  start=$(date +%s%N)
  "./$BIN_REL" --native "$PACK" --tokens "$t" --max-new "$mn" > "$OUT/$name.txt" 2>&1
  code=$?
  end=$(date +%s%N); el=$(( (end - start) / 1000000 ))
  gen=$(grep '^gen: ' "$OUT/$name.txt" | head -1 | sed 's/^gen: //')
  ids=$(echo "$gen" | wc -w)
  first16=$(echo "$gen" | cut -d' ' -f1-16)
  ok=1; notes=""
  [ "$code" -eq 0 ]        || { ok=0; notes="$notes exit=$code(want 0)"; }
  [ "$ids" -eq "$want" ]   || { ok=0; notes="$notes count=$ids(want $want)"; }
  [ "$first16" = "$want16" ] || { ok=0; notes="$notes first16-mismatch"; }
  grep -q "after model load" "$OUT/$name.txt" || { ok=0; notes="$notes no-model-load-line(load-path-not-exercised)"; }
  if [ "$ok" -eq 1 ]; then
    echo "PASS $name: exit 0, $ids tokens, first 16 == signed S5 P1, ${el} ms"
  else
    echo "FAIL $name:${notes} (${el} ms)"; fails=$((fails+1))
  fi
}

refuse refuse_4096_1  4096 1 4096
refuse refuse_4095_2  4095 2 4096
refuse refuse_5000_1  5000 1 5000
refuse refuse_5_5000  5    5000 5000
positive positive_5_64 "$P1" 64 64 "$SIGNED_P1"

echo "fit-guard summary: $((fails == 0 ? 5 : 0))/5 cases passed, $fails failed"
[ "$fails" -eq 0 ]
