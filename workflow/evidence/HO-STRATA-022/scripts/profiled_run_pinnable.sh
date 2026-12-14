#!/usr/bin/env bash
# HO-STRATA-020 — profiled run driver.
#
# Launches the SAME engine invocation as the HO-STRATA-017 S6 baseline
# (build-deepseek/strata, P1 prompt 549,6077,280,7239,317, --max-new N,
# --max-context 4096, cwd /home/kupipi/Documents/git/strata,
# LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib) and samples it through /proc +
# amd-smi while it runs.  No engine or source modification: this is a pure
# client-side observer.
#
# Usage: profiled_run.sh LABEL N_PROMPT MAX_NEW OUT_DIR [SAMPLE_PERIOD]
#   env TOKENS="..."     prompt ids (default: the S6 P1 prompt)
#       PREFIX="..."     command prefix (e.g. "rocprofv3 ... --")
#       CPU_AFFINITY="0-3"  taskset pinning (empty = unpinned, as in S6)
#       SAMPLER=0        disable the /proc sampler
set -u
label=$1; nprompt=$2; maxnew=$3; out=$4; period=${5:-0.2}
STRATA=/home/kupipi/Documents/git/strata
BIN=${BIN_OVERRIDE:-$STRATA/build-deepseek/strata}
PACK=/home/kupipi/.cache/huggingface/hub/models--Lucy-in-the-Sky--deepseek-moe-16b-base-Q4_K_M-GGUF/snapshots/1f2b397cdb560ffb519aa8371d2f9eebae50d34d/deepseek-moe-16b-base-q4_k_m.gguf
TOKENS=${TOKENS:-549,6077,280,7239,317}
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$out"

export LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib
cd "$STRATA" || exit 3

pre=()
[ -n "${CPU_AFFINITY:-}" ] && pre=(taskset -c "$CPU_AFFINITY")
[ -n "${PREFIX:-}" ] && read -r -a pre <<< "$PREFIX"

/usr/bin/amd-smi metric -g 0 > "$out/$label.smi-before.txt" 2>&1
t0=$(date +%s.%N)
"${pre[@]}" "$BIN" --native "$PACK" --tokens "$TOKENS" \
    --max-new "$maxnew" --max-context 4096 \
    > "$out/$label.transcript.txt" 2>&1 &
pid=$!
if [ "${SAMPLER:-1}" = "1" ]; then
    "$HERE/proc_sampler.sh" "$pid" "$out/$label.proc.tsv" "$period" &
    samp=$!
    if [ "${FINE:-0}" = "1" ]; then
        "$HERE/cpu_sampler.sh" "$pid" "$out/$label.cpu.tsv" "${FINE_PERIOD:-0.05}" &
        fine=$!
    fi
fi
wait "$pid"; rc=$?
if [ "${SAMPLER:-1}" = "1" ]; then
    kill "$samp" 2>/dev/null; wait "$samp" 2>/dev/null
    [ -n "${fine:-}" ] && { kill "$fine" 2>/dev/null; wait "$fine" 2>/dev/null; }
fi
t1=$(date +%s.%N)
/usr/bin/amd-smi metric -g 0 > "$out/$label.smi-after.txt" 2>&1

wall=$(echo "$t1 $t0" | awk '{printf "%.3f", $1-$2}')
{
    echo "label=$label n_prompt=$nprompt max_new=$maxnew exit=$rc wall_s=$wall pid=$pid"
    echo "argv: ${pre[*]} $BIN --native $PACK --tokens $TOKENS --max-new $maxnew --max-context 4096"
    echo "cwd=$STRATA  LD_LIBRARY_PATH=$LD_LIBRARY_PATH  CPU_AFFINITY=${CPU_AFFINITY:-none}"
} > "$out/$label.meta.txt"
cat "$out/$label.meta.txt"
