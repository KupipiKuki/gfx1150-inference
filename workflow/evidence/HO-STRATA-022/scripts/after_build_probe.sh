#!/usr/bin/env bash
# HO-STRATA-022 — after build + quick parity probe (runs AFTER before_measure.sh ends).
# cfg probe: same final binary, fused ON (default) vs OFF (STRATA_DS_FUSED=0),
# both vs the stored HO-016/019 references via the committed gate driver.
set -u
S=/tmp/opencode/HO-STRATA-022
cd /home/kupipi/Documents/git/strata || exit 9
echo "== build start: $(date -u +%FT%TZ)"
cmake --build build-deepseek --target strata model_family_test gguf_geometry_test -j"$(nproc)" > "$S/build-after.log" 2>&1
c=$?; echo "build exit $c -> build-after.log"
sha256sum build-deepseek/strata build-deepseek/model_family_test build-deepseek/gguf_geometry_test build-hip/strata | tee "$S/bin/sha-after-build.txt"
cp build-deepseek/strata "$S/bin/strata-after"
[ "$c" -eq 0 ] || exit "$c"

GR=/home/kupipi/Documents/git/gfx1150-inference/workflow/evidence/HO-STRATA-019/scripts/gate_regress.sh
# quick probe: fused ON first (this is the config that must pass the gate)
OUT="$S/probe-on" bash "$GR" > "$S/probe-on-driver.txt" 2>&1; echo "probe-on exit $?"
tail -4 "$S/probe-on/token-gate.txt" 2>/dev/null
OUT="$S/probe-off" STRATA_DS_FUSED=0 bash "$GR" > "$S/probe-off-driver.txt" 2>&1; echo "probe-off exit $?"
tail -4 "$S/probe-off/token-gate.txt" 2>/dev/null
echo "cmp probe-on vs probe-off engine transcripts:"
for i in 1 2 3; do
  cmp -s "$S/probe-on/runs/engine_p${i}_tokens.txt" "$S/probe-off/runs/engine_p${i}_tokens.txt" && echo "  p$i identical" || echo "  p$i DIFFER"
done
# value-level parity (AC-5): full logits + layer dumps, fused off vs on, cmp
bash "$S/scripts/bit_compare.sh" > "$S/bitcmp-driver.txt" 2>&1
echo "bit_compare exit $?  ($(date -u +%FT%TZ))"
tail -8 "$S/bitcmp-driver.txt"
echo "end: $(date -u +%FT%TZ)"
