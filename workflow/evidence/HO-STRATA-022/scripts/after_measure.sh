#!/usr/bin/env bash
# HO-STRATA-022 — after-queue on the FINAL build (run AFTER after_build_probe.sh
# gate decision).  CFG=on -> shipped fused path; CFG=off -> STRATA_DS_FUSED=0
# (Step A only).  GPU-serial; GTT poller only around the dedicated envelope run
# (S6 §6).  Captures under /tmp/opencode/HO-STRATA-022 (DEC-055); the bundle is
# written only at commit time.
set -u
CFG=${1:?usage: after_measure.sh on|off}
S=/tmp/opencode/HO-STRATA-022
W=$S/scripts/walltime_run_pinned.py
export STRATA_BIN=/home/kupipi/Documents/git/strata/build-deepseek/strata
R=$S/runs/after-$CFG
mkdir -p "$R"
PACK=/home/kupipi/.cache/huggingface/hub/models--Lucy-in-the-Sky--deepseek-moe-16b-base-Q4_K_M-GGUF/snapshots/1f2b397cdb560ffb519aa8371d2f9eebae50d34d/deepseek-moe-16b-base-q4_k_m.gguf
P512=/home/kupipi/Documents/git/gfx1150-inference/workflow/evidence/HO-STRATA-017/prompts/prompt_512.tokens
P2048=/home/kupipi/Documents/git/gfx1150-inference/workflow/evidence/HO-STRATA-017/prompts/prompt_2048.tokens
if [ "$CFG" = off ]; then export STRATA_DS_FUSED=0; else unset STRATA_DS_FUSED; fi
echo "== after-queue cfg=$CFG start: $(date -u +%FT%TZ)  binary: $(sha256sum "$STRATA_BIN" | cut -c1-16)"

# 1) decode: S6 method (warm discarded, 3 A/B pairs)
python3 "$W" warm64 5 64 p1 "$R"
for i in 1 2 3; do python3 "$W" "A$i" 5 1 p1 "$R"; python3 "$W" "B$i" 5 64 p1 "$R"; done

# 2) 512 parity + determinism (transcripts ARE the gate evidence) + oracle
python3 "$W" engine_p512_r1 512 1 "$P512" "$R"
python3 "$W" engine_p512_r2 512 1 "$P512" "$R"
cp "$R/engine_p512_r1.transcript.txt" "$R/engine_p512_r1.txt"
cp "$R/engine_p512_r2.transcript.txt" "$R/engine_p512_r2.txt"
( cd /home/kupipi/Documents/git/strata && LD_LIBRARY_PATH=/tmp/opencode/llama-ref/build/bin \
  /tmp/opencode/oracle_s5 --model "$PACK" --tokens "$(cat "$P512")" --n 1 > "$R/oracle_p512.txt" 2>&1; \
  echo "oracle exit $?" )
bash /home/kupipi/Documents/git/gfx1150-inference/workflow/evidence/HO-STRATA-021/scripts/parity_check.sh "$R"
echo "parity_check exit $?"
cmp "$R/engine_p512_r1.txt" "$R/engine_p512_r2.txt"; echo "determinism full-transcript cmp exit $?"

# 3) envelope: ONE dedicated env64 run with the poller (never around timed pairs)
cd /home/kupipi/Documents/git/gfx1150-inference || exit 9
dmesg -T > "$S/dmesg-after-$CFG.txt" 2>&1
/usr/bin/amd-smi metric -g 0 -m > "$S/gtt-pre-$CFG.txt" 2>&1
rm -f "$S/gtt-stop-$CFG"
bash workflow/evidence/HO-STRATA-017/scripts/gtt_poll.sh "$S/gtt-stop-$CFG" "$S/gtt-poll-$CFG.tsv" &
POLL=$!
cd /home/kupipi/Documents/git/strata || exit 9
python3 "$W" env64 5 64 p1 "$R"
touch "$S/gtt-stop-$CFG"; wait $POLL 2>/dev/null
/usr/bin/amd-smi metric -g 0 -m > "$S/gtt-post-$CFG.txt" 2>&1
awk -F'\t' '$2!="NA"&&$2+0>0{if($2>m)m=$2; n++; if(p!=""){d=$1-p; s+=d; if(d>mx)mx=d} p=$1}
     END{printf "samples=%d peak_USED_GTT_MB=%d mean_gap=%.2fs max_gap=%.2fs\n", n, m, s/(n-1), mx}' \
  "$S/gtt-poll-$CFG.tsv" > "$S/gtt-peak-$CFG.txt" 2>&1
cat "$S/gtt-peak-$CFG.txt"
dmesg -T > "$S/dmesg-after2-$CFG.txt" 2>&1

# 4) prompt slope point: p2048 --max-new 1
python3 "$W" p2048 2048 1 "$P2048" "$R"

# 5) call-site budget trace (AC-2): same run shape as HO-020's gpu16 capture
T=$(date +%s)
SAMPLER=0 PREFIX="rocprofv3 --output-format csv --kernel-trace --stats -d $S/budget-$CFG/rocp -o gpu16 --" \
  bash "$S/scripts/profiled_run_pinnable.sh" gpu16 5 16 p1 "$S/budget-$CFG" 0.2
ls -la "$S/budget-$CFG/rocp" 2>/dev/null | tail -5
echo "== after-queue end: $(date -u +%FT%TZ)"
