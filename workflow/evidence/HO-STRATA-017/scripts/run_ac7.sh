#!/usr/bin/env bash
# HO-STRATA-017 AC-7 — HO-007 regression, bit-identical on BOTH builds.
# The exact HO-016/HO-007 command (q36 path). Engine runs from the Strata tree
# with LD_LIBRARY_PATH; captures under /tmp/opencode/HO-STRATA-017.
#
# Usage: run_ac7.sh   (run from the workflow repo root; no args)
set -u
STRATA=/home/kupipi/Documents/git/strata
QWEN=/home/kupipi/Documents/models/gguf/qwen3.6-35b-a3b/Qwen3.6-35B-A3B-UD-Q4_K_XL.gguf
CAP=/tmp/opencode/HO-STRATA-017
cd "$STRATA" || exit 1
for build in build-deepseek build-hip; do
    LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib ./$build/strata --native "$QWEN" --tokens 760,6511,314,9338,369 --n 32 --max-context 1024 > "$CAP/qwen-$build.txt" 2>&1
    echo "$build exit $?"
done
cd /home/kupipi/Documents/git/gfx1150-inference || exit 1
for build in build-deepseek build-hip; do
    grep '^gen:' "$CAP/qwen-$build.txt" | sed 's/^gen: //' > "$CAP/qwen-$build.ids"
    diff "$CAP/qwen-$build.ids" workflow/evidence/HO-STRATA-007/artifacts/generated-token-ids.txt
    echo "$build diff exit $?"
done
sha256sum "$STRATA/build-hip/strata"
echo "AC7 DONE @ $(date -u +%FT%TZ)"
