#!/usr/bin/env bash
# HO-STRATA-022 — AC-7 attention re-measure on the S21 baseline binary
# (audit F-6: k_mha_decode share at 1024 on 23b4ba47b, NOT HO-020's 54.6%).
# Same method as HO-020: TOK1024 = P1 cycled (sha 01b9d4e9…), profiled_run.sh
# with a rocprofv3 prefix, SAMPLER=0.  Pinned binary copy so the rebuild cannot
# contaminate the baseline measurement.
set -u
S=/tmp/opencode/HO-STRATA-022
export BIN_OVERRIDE=$S/bin/strata-before-32ca569e
TOK1024=$(python3 -c "p=[549,6077,280,7239,317];print(','.join(str(p[i%5]) for i in range(1024)))")
echo "$TOK1024" | tr ',' '\n' | wc -l | xargs echo "TOK1024 count:"
printf '%s' "$TOK1024" | sha256sum
sha256sum "$BIN_OVERRIDE" | head -c 24; echo "  (pinned baseline binary)"
echo "start: $(date -u +%FT%TZ)"
SAMPLER=0 TOKENS="$TOK1024" PREFIX="rocprofv3 --output-format csv --kernel-trace --stats -d $S/ac7/rocp -o p1024 --" \
  bash $S/scripts/profiled_run_pinnable.sh p1024 1024 1 $S/ac7 0.2
c=$?
echo "profiled_run exit $c  end: $(date -u +%FT%TZ)"
exit $c
