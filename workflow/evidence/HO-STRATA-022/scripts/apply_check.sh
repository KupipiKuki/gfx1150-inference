#!/usr/bin/env bash
# HO-STRATA-022 AC-1/AC-9 — export 0007-perf-fix.patch (Step A + Step B, two
# commits) and prove it applies on the committed 0001..0006 series: the tree of
# baf16363 + 0001..0006 must be IDENTICAL to 23b4ba47b (0007's stated base), and
# 0007 must apply --check cleanly on top, with the applied tree identical to the
# tip commit's tree. Series patches are read from the committed evidence dirs.
#
# Run from the gfx1150-inference repo root.
set -u
ROOT=/home/kupipi/Documents/git/gfx1150-inference   # absolute: cwd-independent
STRATA=/home/kupipi/Documents/git/strata
WT=/tmp/opencode/ho022-apply-check
OUT=${1:-/tmp/opencode/HO-STRATA-022/apply-check.txt}
P1=$ROOT/workflow/evidence/HO-STRATA-012/patches/0001-deepseek-family.patch
P2=$ROOT/workflow/evidence/HO-STRATA-014/patches/0002-s4-forward.patch
P3=$ROOT/workflow/evidence/HO-STRATA-015/patches/0003-s4b-moe.patch
P4=$ROOT/workflow/evidence/HO-STRATA-016/patches/0004-s5-tokens.patch
P5=$ROOT/workflow/evidence/HO-STRATA-019/patches/0005-ds-fit-guard.patch
P6=$ROOT/workflow/evidence/HO-STRATA-021/patches/0006-attn-scores.patch
P7=$ROOT/workflow/evidence/HO-STRATA-022/patches/0007-perf-fix.patch
TIP=$(git -C "$STRATA" rev-parse HEAD)
{
echo "# apply-check for 0007-perf-fix.patch on 23b4ba47b + 0001..0006 @ $(date -u +%FT%TZ)"
echo "# tip $TIP ; series files:"
sha256sum "$P1" "$P2" "$P3" "$P4" "$P5" "$P6" "$P7"
echo "\$ git worktree add --detach $WT baf16363"
git -C "$STRATA" worktree add --detach "$WT" baf16363 >/dev/null 2>&1
echo "worktree add exit: $?"
cd "$WT"
for p in "$P1" "$P2" "$P3" "$P4" "$P5" "$P6"; do
  git apply "$p"; echo "$(basename "$p") apply exit: $?"
done
git add -A; T6=$(git write-tree)
TBASE=$(git -C "$STRATA" rev-parse 23b4ba47b^{tree})
echo "series(0001..0006) tree: $T6"
echo "23b4ba47b tree        : $TBASE"
[ "$T6" = "$TBASE" ] && echo "TREE IDENTITY: exact — 0001..0006 reconstruct 23b4ba47b (0007's stated base)" || echo "TREE IDENTITY: MISMATCH"
echo "\$ git apply --check $P7"
git apply --check "$P7"; echo "0007 apply --check exit: $?"
git apply "$P7"; echo "0007 apply exit: $?"
git add -A; T7=$(git write-tree)
TTIP=$(git -C "$STRATA" rev-parse "${TIP}^{tree}")
echo "series(0001..0007) tree: $T7"
echo "${TIP} tree: $TTIP"
[ "$T7" = "$TTIP" ] && echo "TREE IDENTITY: exact — the full series reconstructs the 022 tip" || echo "TREE IDENTITY: MISMATCH"
echo
echo "# AC-9 scope check: files touched by 0007 (must be src/deepseek/** only)"
git -C "$STRATA" diff --name-only 23b4ba47b "$TIP"
echo "# count of files outside src/deepseek/ (expect 0):"
git -C "$STRATA" diff --name-only 23b4ba47b "$TIP" | grep -v "^src/deepseek/" | wc -l
} > "$OUT" 2>&1
cat "$OUT"
git -C "$STRATA" worktree remove --force "$WT"
echo "worktree remove exit: $?"
