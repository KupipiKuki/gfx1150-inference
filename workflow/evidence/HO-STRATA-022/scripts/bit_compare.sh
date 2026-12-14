#!/usr/bin/env bash
# HO-STRATA-022 AC-5 — value-level parity probe for Step B.
# The token gate (0/48) proves argmax stability; THIS proves bit-identity of the
# fused path end to end: the same binary dumps the full logits (16 x 102,400 f32)
# AND all layer residuals (16+5+1 positions x 29 x 2048 f32) with the fused
# decode OFF (two-pass dequant+GEMV) and ON, then cmp's the raw files.
# Equal digests => every fused matvec output is bit-identical through 28 layers,
# not merely tie-stable. Runs from the strata tree; captures to /tmp staging.
set -u
S=/tmp/opencode/HO-STRATA-022
D=$S/bitcmp
mkdir -p "$D"
cd /home/kupipi/Documents/git/strata || exit 9
PACK=/home/kupipi/.cache/huggingface/hub/models--Lucy-in-the-Sky--deepseek-moe-16b-base-Q4_K_M-GGUF/snapshots/1f2b397cdb560ffb519aa8371d2f9eebae50d34d/deepseek-moe-16b-base-q4_k_m.gguf
T=549,6077,280,7239,317
E=build-deepseek/strata
L=/opt/rocm/core-10.1/lib
for cfg in off on; do
  f=""; [ "$cfg" = off ] && f=0
  echo "== dump run cfg=$cfg (STRATA_DS_FUSED=${f:-unset}) $(date -u +%FT%TZ)"
  env ${f:+STRATA_DS_FUSED=$f} LD_LIBRARY_PATH=$L ./$E --native "$PACK" --tokens "$T" \
      --max-new 16 --dump-logits-full "$D/logits-$cfg.bin" --dump-layers "$D/layers-$cfg.bin" \
      > "$D/transcript-$cfg.txt" 2>&1
  echo "exit $?"
done
cmp "$D/logits-off.bin" "$D/logits-on.bin";   echo "cmp logits: exit $?"
cmp "$D/layers-off.bin" "$D/layers-on.bin";   echo "cmp layers: exit $?"
sha256sum "$D"/logits-*.bin "$D"/layers-*.bin
grep '^gen:' "$D/transcript-off.txt" "$D/transcript-on.txt"
echo "end: $(date -u +%FT%TZ)"
