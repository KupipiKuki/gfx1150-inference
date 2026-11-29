#!/bin/bash
# RW-HO-STRATA-016-1: re-run the full acceptance set (evidence that nothing else moved).
OUT=/tmp/opencode/rw1-rerun.txt
R=/tmp/opencode/HO-STRATA-016-rw1
ST=/home/kupipi/Documents/git/strata
B=/home/kupipi/Documents/git/gfx1150-inference/workflow/evidence/HO-STRATA-016
PACK=/home/kupipi/.cache/huggingface/hub/models--Lucy-in-the-Sky--deepseek-moe-16b-base-Q4_K_M-GGUF/snapshots/1f2b397cdb560ffb519aa8371d2f9eebae50d34d/deepseek-moe-16b-base-q4_k_m.gguf
F32=/tmp/opencode/deepseek-moe-16b-f32.gguf
ORACLE=/tmp/opencode/oracle_s5
LIBORACLE=/tmp/opencode/llama-ref/build/bin
DUMPS=/tmp/opencode/HO-STRATA-016-dumps
mkdir -p "$R"
cd "$ST" || exit 9
{
echo "# rerun-acceptance.txt — RW-HO-STRATA-016-1: the full acceptance set re-run after the no-engine capture"
echo "captured (UTC): $(date -u +%Y-%m-%dT%H:%M:%SZ)"
echo "cwd: $ST"
echo "env: LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib (engine) · /tmp/opencode/llama-ref/build/bin (oracle)"
echo "fresh dumps go to $R; the pinned $DUMPS is only READ here (cmp), never written"
echo
echo "=== binary integrity (guard rail: neither tree rebuilt) ==="
echo '$ sha256sum build-hip/strata build-deepseek/strata build-deepseek/model_family_test build-deepseek/gguf_geometry_test'
sha256sum build-hip/strata build-deepseek/strata build-deepseek/model_family_test build-deepseek/gguf_geometry_test; echo "exit: $?"
echo
echo "=== AC-8 tests, engine build ==="
echo '$ ./build-deepseek/model_family_test'
./build-deepseek/model_family_test; echo "mft exit: $?"
echo '$ ./build-deepseek/gguf_geometry_test'
./build-deepseek/gguf_geometry_test; echo "ggt exit: $?"
echo
echo "=== AC-6 positive direction, re-captured ==="
echo '$ LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib ./build-deepseek/strata --families'
LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib ./build-deepseek/strata --families; echo "exit: $?"
echo
echo "=== AC-2 references: both oracle sets, fresh runs ==="
for i in 1 2 3; do
  case $i in
    1) T=549,6077,280,7239,317 ;;
    2) T=1558,962,7,64,11,270,1780,185,300,972 ;;
    3) T=21477,6663,8247,418 ;;
  esac
  LD_LIBRARY_PATH=$LIBORACLE $ORACLE --model $PACK --tokens $T --n 16 --dump-logits-full $R/q4k_p${i}_logits_full.bin > $R/q4k_p${i}_tokens.txt 2>&1; echo "q4k oracle P$i exit: $?"
  LD_LIBRARY_PATH=$LIBORACLE $ORACLE --model $F32  --tokens $T --n 16 --dump-logits-full $R/f32_p${i}_logits_full.bin > $R/f32_p${i}_tokens.txt 2>&1; echo "f32 oracle P$i exit: $?"
done
echo
echo "=== AC-3 / AC-5: engine runs, fresh (run1 and run2 per prompt) ==="
for i in 1 2 3; do
  case $i in
    1) T=549,6077,280,7239,317 ;;
    2) T=1558,962,7,64,11,270,1780,185,300,972 ;;
    3) T=21477,6663,8247,418 ;;
  esac
  LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib ./build-deepseek/strata --native $PACK --tokens $T --max-new 16 --dump-logits-full $R/engine_p${i}_logits_full.bin > $R/engine_p${i}_tokens.txt 2>&1; echo "engine P$i exit: $?"
  LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib ./build-deepseek/strata --native $PACK --tokens $T --max-new 16 --dump-logits-full $R/engine_p${i}_run2_logits_full.bin > $R/engine_p${i}_run2_tokens.txt 2>&1; echo "engine P$i run2 exit: $?"
  cmp $R/engine_p${i}_logits_full.bin $R/engine_p${i}_run2_logits_full.bin; echo "AC-5 run1 vs run2 cmp P$i: exit $?"
done
echo
echo "=== AC-3 token gate, recomputed from these fresh runs ==="
python3 /tmp/opencode/rw1-gate.py; echo "gate exit: $?"
echo
echo "=== fresh dumps vs the pinned dumps in $DUMPS (cmp) ==="
for f in engine_p1 engine_p1_run2 engine_p2 engine_p2_run2 engine_p3 engine_p3_run2 q4k_p1 q4k_p2 q4k_p3 f32_p1 f32_p2 f32_p3; do
  cmp $R/${f}_logits_full.bin $DUMPS/${f}_logits_full.bin; echo "cmp ${f}_logits_full.bin: exit $?"
done
echo
echo "=== engine transcripts: the assertion blocks of the fresh P1 run ==="
grep -E "geometry assertions:|\(want |device memory|dequant spot-check|block-0 input assertion|^gen:" $R/engine_p1_tokens.txt; echo "exit: $?"
echo
echo "=== AC-4 KL, recomputed from the fresh dumps ==="
for i in 1 2 3; do
  python3 $B/scripts/compute_kl.py --engine $R/engine_p${i}_logits_full.bin --q4k $R/q4k_p${i}_logits_full.bin --f32 $R/f32_p${i}_logits_full.bin --prompt P${i} > $R/kl_p${i}.txt 2>&1; echo "kl P$i exit: $?"
  cmp $R/kl_p${i}.txt $B/artifacts/runs/kl_p${i}.txt; echo "  cmp vs artifacts/runs/kl_p${i}.txt: exit $?"
done
cat $R/kl_p1.txt $R/kl_p2.txt $R/kl_p3.txt > $R/kl_summary.txt
cmp $R/kl_summary.txt $B/artifacts/kl_summary.txt; echo "kl_summary.txt byte-identical: exit $?"
echo
echo "=== done (UTC) ==="
date -u +%Y-%m-%dT%H:%M:%SZ
} > "$OUT" 2>&1
echo "RERUN EXIT: $?"
