#!/usr/bin/env bash
# HO-STRATA-021 AC-3 — Q4_K oracle, 512-token prompt, greedy 1 token.
# Runs from the strata dir (oracle path-agnostic; cwd recorded). Wall time recorded, no claim.
set -u
cd /home/kupipi/Documents/git/strata || exit 9
PACK=/home/kupipi/.cache/huggingface/hub/models--Lucy-in-the-Sky--deepseek-moe-16b-base-Q4_K_M-GGUF/snapshots/1f2b397cdb560ffb519aa8371d2f9eebae50d34d/deepseek-moe-16b-base-q4_k_m.gguf
ORACLE=/tmp/opencode/oracle_s5
T=$(cat /home/kupipi/Documents/git/gfx1150-inference/workflow/evidence/HO-STRATA-017/prompts/prompt_512.tokens)
echo "start: $(date -u +%FT%TZ)" > /tmp/opencode/HO-STRATA-021/runs/oracle_p512.txt.meta
echo "\$ LD_LIBRARY_PATH=/tmp/opencode/llama-ref/build/bin $ORACLE --model $PACK --tokens <512 IDs from prompt_512.tokens> --n 1" >> /tmp/opencode/HO-STRATA-021/runs/oracle_p512.txt.meta
LD_LIBRARY_PATH=/tmp/opencode/llama-ref/build/bin "$ORACLE" --model "$PACK" --tokens "$T" --n 1 \
  > /tmp/opencode/HO-STRATA-021/runs/oracle_p512.txt 2>&1
c=$?
echo "exit: $c" >> /tmp/opencode/HO-STRATA-021/runs/oracle_p512.txt.meta
echo "end: $(date -u +%FT%TZ)" >> /tmp/opencode/HO-STRATA-021/runs/oracle_p512.txt.meta
exit $c
