#!/usr/bin/env bash
# HO-STRATA-022 — BEFORE queue (baseline build 32ca569e, S21 kernel).
# GPU-serial: warm-up discarded, then 3 A/B decode pairs (S6 method 1a:
# --max-new 1 vs 64 at P1), then p512 slope point, then p2048 slope point.
# All timing via the committed HO-017 wrapper scripts/walltime_run.py.
set -u
W=/tmp/opencode/HO-STRATA-022/scripts/walltime_run_pinned.py
export STRATA_BIN=/tmp/opencode/HO-STRATA-022/bin/strata-before-32ca569e
R=/tmp/opencode/HO-STRATA-022/runs/before
mkdir -p "$R"
echo "start: $(date -u +%FT%TZ)"
sha256sum "$STRATA_BIN"
python3 "$W" warm64 5 64 p1 "$R"; echo "warm64 exit $?"
for i in 1 2 3; do
  python3 "$W" "A$i" 5 1  p1 "$R"; echo "A$i exit $?"
  python3 "$W" "B$i" 5 64 p1 "$R"; echo "B$i exit $?"
done
python3 "$W" p512  512 1 /home/kupipi/Documents/git/gfx1150-inference/workflow/evidence/HO-STRATA-017/prompts/prompt_512.tokens  "$R"; echo "p512 exit $?"
python3 "$W" p2048 2048 1 /home/kupipi/Documents/git/gfx1150-inference/workflow/evidence/HO-STRATA-017/prompts/prompt_2048.tokens "$R"; echo "p2048 exit $?"
echo "end: $(date -u +%FT%TZ)"
