#!/usr/bin/env bash
# HO-STRATA-021 AC-1/AC-7 — export 0006-attn-scores.patch and prove it applies
# on the committed 0001..0005 series: base baf16363 + 0001 + 0002 + 0003 + 0004
# + 0005 must reproduce the tree of 20bd0c5b1 (tree identity), and 0006 must
# apply --check cleanly on top (plus a full apply reproducing the fix commit's
# tree). Series patches are read from the committed evidence dirs.
#
# Run from the gfx1150-inference repo root (paths below assume it).
set -u
ROOT=/home/kupipi/Documents/git/gfx1150-inference   # absolute: cwd-independent (RW-HO-STRATA-019-1 lesson)
STRATA=/home/kupipi/Documents/git/strata
WT=/tmp/opencode/ho021-apply-check
OUT=$ROOT/workflow/evidence/HO-STRATA-021/patches/apply-check.txt
P1=$ROOT/workflow/evidence/HO-STRATA-012/patches/0001-deepseek-family.patch
P2=$ROOT/workflow/evidence/HO-STRATA-014/patches/0002-s4-forward.patch
P3=$ROOT/workflow/evidence/HO-STRATA-015/patches/0003-s4b-moe.patch
P4=$ROOT/workflow/evidence/HO-STRATA-016/patches/0004-s5-tokens.patch
P5=$ROOT/workflow/evidence/HO-STRATA-019/patches/0005-ds-fit-guard.patch
P6=$ROOT/workflow/evidence/HO-STRATA-021/patches/0006-attn-scores.patch
{
echo "# apply-check for 0006-attn-scores.patch on 20bd0c5b1 + 0001..0005 @ $(date -u +%FT%TZ)"
echo "# series files:"
sha256sum "$P1" "$P2" "$P3" "$P4" "$P5" "$P6"
echo "\$ git worktree add --detach $WT baf16363"
git -C "$STRATA" worktree add --detach "$WT" baf16363 >/dev/null 2>&1
echo "worktree add exit: $?"
cd "$WT"
for p in "$P1" "$P2" "$P3" "$P4" "$P5"; do
  git apply "$p"; echo "$(basename "$p") apply exit: $?"
done
git add -A; T5=$(git write-tree)
TBASE=$(git -C "$STRATA" rev-parse 20bd0c5b1^{tree})
echo "series(0001..0005) tree: $T5"
echo "20bd0c5b1 tree        : $TBASE"
[ "$T5" = "$TBASE" ] && echo "TREE IDENTITY: exact — 0001..0005 reconstruct 20bd0c5b1 (0006's stated base)" || echo "TREE IDENTITY: MISMATCH"
echo "\$ git apply --check $P6"
git apply --check "$P6"; echo "0006 apply --check exit: $?"
git apply "$P6"; echo "0006 apply exit: $?"
git add -A; T6=$(git write-tree)
THEAD=$(git -C "$STRATA" rev-parse 23b4ba47b^{tree})
echo "series(0001..0006) tree: $T6"
echo "23b4ba47b tree       : $THEAD"
[ "$T6" = "$THEAD" ] && echo "TREE IDENTITY: exact — the full series reconstructs the fix commit" || echo "TREE IDENTITY: MISMATCH"
} > "$OUT" 2>&1
cat "$OUT"
git -C "$STRATA" worktree remove --force "$WT"
echo "worktree remove exit: $?"
