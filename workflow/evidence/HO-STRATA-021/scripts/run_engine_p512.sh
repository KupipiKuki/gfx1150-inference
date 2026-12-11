#!/usr/bin/env bash
# HO-STRATA-021 AC-3/AC-6 — engine, 512-token prompt (--tokens), greedy 1 token.
# $1 = tag (r1, r2, ...). Wall time recorded (measure, no claim).
set -u
cd /home/kupipi/Documents/git/strata || exit 9
PACK=/home/kupipi/.cache/huggingface/hub/models--Lucy-in-the-Sky--deepseek-moe-16b-base-Q4_K_M-GGUF/snapshots/1f2b397cdb560ffb519aa8371d2f9eebae50d34d/deepseek-moe-16b-base-q4_k_m.gguf
T=$(cat /home/kupipi/Documents/git/gfx1150-inference/workflow/evidence/HO-STRATA-017/prompts/prompt_512.tokens)
R=/tmp/opencode/HO-STRATA-021/runs
tag=$1
echo "start: $(date -u +%FT%TZ)" > "$R/engine_p512_$tag.txt.meta"
echo "\$ LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib ./build-deepseek/strata --native \$PACK --tokens <512 IDs from prompt_512.tokens> --max-new 1" >> "$R/engine_p512_$tag.txt.meta"
{ time LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib ./build-deepseek/strata --native "$PACK" --tokens "$T" --max-new 1 \
  > "$R/engine_p512_$tag.txt" 2>&1 ; } 2>> "$R/engine_p512_$tag.txt.meta"
c=$?
echo "exit: $c" >> "$R/engine_p512_$tag.txt.meta"
echo "end: $(date -u +%FT%TZ)" >> "$R/engine_p512_$tag.txt.meta"
exit $c
