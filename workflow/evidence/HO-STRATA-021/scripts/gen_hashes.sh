#!/usr/bin/env bash
# HO-STRATA-021 — regenerate hashes.txt: SHA-256 of every bundle file
# (repo-relative paths, sorted; hashes.txt itself excluded) followed by the
# cross-bundle reference files the gates compared against. Run from the
# gfx1150-inference repo root:
#   bash workflow/evidence/HO-STRATA-021/scripts/gen_hashes.sh \
#       > workflow/evidence/HO-STRATA-021/hashes.txt
set -u
B=workflow/evidence/HO-STRATA-021
find "$B" -type f ! -name hashes.txt | sort | xargs sha256sum
# cross-bundle references (repo-relative, immutable): the signed token-gate
# and Qwen comparison targets used by gate_check.py / gate_regress.sh.
sha256sum \
  workflow/evidence/HO-STRATA-016/artifacts/runs/engine_p1_tokens.txt \
  workflow/evidence/HO-STRATA-016/artifacts/runs/engine_p2_tokens.txt \
  workflow/evidence/HO-STRATA-016/artifacts/runs/engine_p3_tokens.txt \
  workflow/evidence/HO-STRATA-016/artifacts/runs/q4k_p1_tokens.txt \
  workflow/evidence/HO-STRATA-016/artifacts/runs/q4k_p2_tokens.txt \
  workflow/evidence/HO-STRATA-016/artifacts/runs/q4k_p3_tokens.txt \
  workflow/evidence/HO-STRATA-010/artifacts/runs/run1.txt \
  workflow/evidence/HO-STRATA-007/artifacts/generated-token-ids.txt \
  workflow/evidence/HO-STRATA-012/patches/0001-deepseek-family.patch \
  workflow/evidence/HO-STRATA-014/patches/0002-s4-forward.patch \
  workflow/evidence/HO-STRATA-015/patches/0003-s4b-moe.patch \
  workflow/evidence/HO-STRATA-016/patches/0004-s5-tokens.patch \
  workflow/evidence/HO-STRATA-019/patches/0005-ds-fit-guard.patch \
  workflow/evidence/HO-STRATA-017/prompts/prompt_512.tokens
