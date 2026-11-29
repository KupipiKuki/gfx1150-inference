# Usage checkpoints

**Rule (owner, 2026-11-29):** every agent iteration **stops for a usage check**
before the next one starts. An iteration is one subagent run (coder, QAQC,
auditor) or one handoff transition. The architect reports; the owner confirms.

## Why

Four of the five seats are per-token `opencode-go` models; the fifth
(`alibaba-token-plan/qwen3.8-flash`) is a token plan. A gate that dies mid-run
loses the work *and* the evidence, so the spend must be visible before the next
step, not after the week.

## The ritual

1. **Before** the iteration:
   ```sh
   python3 workflow/tools/usage_checkpoint.py --set
   ```
   Record the model each role will use.
2. Run the iteration (one subagent, or one handoff transition).
3. **After** the iteration:
   ```sh
   python3 workflow/tools/usage_checkpoint.py
   ```
   Report the delta: input/output/reasoning tokens, cost, per-model split.
4. Check the **provider dashboard** for the weekly allotment. The CLI cannot
   see the quota; it sees tokens and cost only.
5. The owner confirms; only then does the next iteration start.

## Report format

| Field | Value |
|---|---|
| Iteration | `<HO-ID>` / `<role>` |
| Model | `<provider/model>` |
| Delta input / output / reasoning | |
| Delta cost | `$` |
| Cumulative today | `$` |
| Allotment (owner-checked) | remaining / reset date |
| Verdict | continue / stop |

## Stop conditions

- A launch fails with `Insufficient balance` → **stop**; do not substitute
  silently (DEC-050).
- A model is absent or deprecated in the catalogue → **stop**; record it.
- The delta exceeds the agreed per-iteration budget → **stop**; the owner
  decides.
- The provider quota is exhausted → **stop**; fall back to `handoff-only`
  (`workflow/EXECUTION_MODES.md`) if the owner chooses.

## Budget

No fixed per-iteration cap yet. Record the first three deltas, then set a cap in
this file with the owner's approval.
