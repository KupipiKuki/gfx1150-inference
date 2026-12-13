#!/usr/bin/env bash
# HO-STRATA-022 — oracle at 2048 prompt, 1 token (record only: engine before/after
# must match it; the AC-3 gate itself is the 512 parity).
set -u
S=/tmp/opencode/HO-STRATA-022
cd /home/kupipi/Documents/git/strata || exit 9
PACK=/home/kupipi/.cache/huggingface/hub/models--Lucy-in-the-Sky--deepseek-moe-16b-base-Q4_K_M-GGUF/snapshots/1f2b397cdb560ffb519aa8371d2f9eebae50d34d/deepseek-moe-16b-base-q4_k_m.gguf
T=$(cat /home/kupipi/Documents/git/gfx1150-inference/workflow/evidence/HO-STRATA-017/prompts/prompt_2048.tokens)
echo "start: $(date -u +%FT%TZ)" | tee "$S/oracle_p2048.meta"
LD_LIBRARY_PATH=/tmp/opencode/llama-ref/build/bin /tmp/opencode/oracle_s5 --model "$PACK" --tokens "$T" --n 1 > "$S/oracle_p2048.txt" 2>&1
c=$?
echo "exit $c end: $(date -u +%FT%TZ)" >> "$S/oracle_p2048.meta"
grep '^gen:' "$S/oracle_p2048.txt"; exit $c
