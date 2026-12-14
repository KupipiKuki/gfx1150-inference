# Model selection policy

**Status:** adopted 2026-11-15 · **all five roles assigned (2026-12-04)**:
architect `deepseek-v4.1-flash`, auditor `minimax-m3.1-flash`, QAQC
`glm-5.3-flash`, coder-primary `qwen3.8-flash` (alibaba-token-plan),
coder-secondary `qwen3.8-flash` (opencode-go). **WAIVER-001 is retired**: the
auditor moved to a different family. `check_model_policy.py --strict` returns
**PASS**. The active agent must not be modified while in use; a model change
takes effect in the next session.
**Enforcement:** `workflow/check_model_policy.py` (`--strict` once all five are
assigned).
**Decisions:** `DECISIONS.md` DEC-006 (rules), DEC-009 (waiver, retired),
DEC-052 (the 2026-11-29 re-seat).

---

## 1. Why

A model that can serve two roles can approve or review its own work. The
architect approves; the auditor reviews; the coder implements; QAQC checks. If
the same model family occupies two of those seats, the separation of duties is
fake, even when the role prompts are correct.

## 2. Rules

| # | Rule |
|---|---|
| **R1** | The **Architect** model family is exclusive to the architect. It MUST NOT be configured for `coder-primary`, `coder-secondary`, `qaqc`, or `auditor`. |
| **R2** | The **Auditor** model family is exclusive to the auditor. It MUST NOT be configured for the architect, the coders, or QAQC. |
| **R3** | The Auditor uses the **project’s strongest reasoning model**, chosen once for the project and recorded below. It stays constant; a change is an architect decision in `DECISIONS.md`. |
| **R4** | **QAQC MUST use a different model family from the coder.** The coder’s model must not check its own work. |
| **R5** | **No self-review.** No model reviews work it produced: the coder family ≠ QAQC family; the auditor family ≠ coder/QAQC; the architect family ≠ any other role. |
| **R6** | **Explicit models.** Once applied, each of the five role agents MUST have an explicit `model`; no implicit inheritance for the five roles. |
| **R7** | **Family, not variant.** `provider/model#high` and `provider/model#max` are the same model. The family is the model ID’s first `-` token after the provider (`deepseek-v4-pro` → `deepseek`, `qwen3.8-flash` → `qwen3.8`). Use a different family, not a different variant, to satisfy the separation. |
| **R8** | **Record the selection.** The exact `provider/model#variant` for each role, the date and the reason are recorded in this file. Changes are architect decisions. |
| **R9** | **Fallback.** If the strong auditor model is unavailable, choose a different strong family, record it as a deviation/waiver, and keep the exclusivity. |

## 3. Role assignment

The exact IDs below are from the current `opencode-go` catalogue. If the
architect runs on the separate DeepSeek API, replace its row with that
provider’s model; the family rule is what matters.

| Role | Model (`provider/model#variant`) | Exclusive? | Why |
|---|---|---|---|
| **Architect** | `opencode-go/deepseek-v4.1-flash` | **yes** | planning/orchestration; DeepSeek family exclusive |
| **Auditor** | `opencode-go/minimax-m3.1-flash` | **yes** | independent family (`minimax`); paid OpenCode Go seat while the token plan is exhausted (DEC-059) |
| **coder-primary** | `opencode-go/qwen3.8-flash` | no | paid OpenCode Go seat (DEC-059) |
| **coder-secondary** | `opencode-go/qwen3.8-flash` | no | paid OpenCode Go seat (DEC-059) |
| **QAQC** | `opencode-go/glm-5.3-flash` | no | paid OpenCode Go seat (DEC-059); differs from the coders |

**Status: APPLIED (2026-11-29).** Every role has an explicit `model` in its
agent file: architect `opencode-go/deepseek-v4.1-flash`, auditor
`alibaba-token-plan/qwen4-max`, coder-primary
`alibaba-token-plan/qwen3.8-flash`, coder-secondary
`alibaba-token-plan/qwen3.8-flash`, QAQC `alibaba-token-plan/glm-5.3`.
`check_model_policy.py --strict` reports **PASS** (no waiver): the five families
are `deepseek`, `qwen3.8`, `qwen3.8`, `glm`, `qwen4`. Both coders may share a
family (R4 only requires QAQC to differ from the coder).

### Drafting rule (DEC-023)

The architect seat stays on its assigned model; heavy writing is delegated, not
downgraded.

- Long documents (evidence packs, citation maps, decision drafts, report
  assembly) are **coder work**: `coder-secondary` (`qwen3.8-flash#low`) for pure
  assembly, `coder-primary` (`kimi-k2.7-code`) when the draft needs reasoning.
  The architect writes the handoff, reviews, and signs.
- The architect's model is **not** swapped to `deepseek-v4.1-flash` for cost or
  latency. Flash is the auditor's model (WAIVER-001); reusing it in the architect
  seat would make one model write and audit the same artifact and remove the last
  independent layer above QAQC and the owner.
- Cost is not the constraint: a 50k-in/10k-out section is ≈$0.05 on V4 Pro vs
  ≈$0.014 on Flash — about 4¢ per section. If latency hurts, split the work into
  smaller handoffs.

### Complementary coverage

```text
Coder (Kimi/Qwen) -> QAQC (Gemini) -> Auditor (temporarily DeepSeek; target GPT-6 Luna) -> Architect (DeepSeek) -> Owner
```

- The **coder** is code-tuned (Kimi) with a cheap secondary (Qwen); the **QAQC**
  is a different family (Gemini) so it does not share the coder’s blind spots.
- The **auditor** is temporarily DeepSeek V4.1 Flash (same family as the
  architect) because the other APIs are not incorporated yet; the **target** is
  GPT-6 Luna, a different family, so it can catch QAQC’s misses.
- The **architect** is DeepSeek (firm) and owns the final approval; with the
  temporary auditor it is also the stronger check on the auditor.
- The owner remains the last check on the architect.

### WAIVER-001 — auditor on DeepSeek V4.1 Flash (RETIRED 2026-11-29)

> **Retired 2026-11-29 (DEC-052).** The auditor moved to
> `alibaba-token-plan/qwen4-max`, a different family from the architect's
> `deepseek`. WAIVER-001 is removed from `workflow/model_policy.json`; the check
> now returns `PASS`. This section is kept for the record.

- **Approved:** owner, 2026-11-15.
- **Violation:** R2/R5 — the auditor shares the **DeepSeek** family with the
  architect. This is a known, accepted exception, not a pass.
- **Scope:** auditor only. The other roles remain as proposed.
- **Risk:** correlated blind spots between the architect and auditor. The
  architect’s final review and the owner are the compensating checks; QAQC and
  the evidence bundle are unchanged.
- **Expiry:** when the owner incorporates the other APIs and moves the auditor
  to a different family (target: `opencode-go/gpt-6-luna#max`).
- **Closure:** change the auditor `model:`, run
  `python3 workflow/check_model_policy.py --strict` (must return PASS), remove
  WAIVER-001 from `workflow/model_policy.json`, and record the change in
  `DECISIONS.md`.
- **Enforcement:** the check reports `WAIVED`, never `PASS`, while the waiver
  is in force.

## 4. Applying the policy

When the active agent is free:

1. Choose the models and fill §3.
2. Add `model: <provider/model#variant>` to each of the five agent files
   (`.opencode/agents/*.md`), or the equivalent `agents.<id>.model` in the
   config.
3. Run `python3 workflow/check_model_policy.py --strict` — it must exit 0
   (`PASS`; `WAIVED` only for an approved exception).
4. Record the change in `DECISIONS.md`.
5. Start the project session with the architect model selected.

Do not start the first coding handoff while the policy is `PENDING`; the build
spike may run under the session model only as a setup exception, recorded in the
handoff log.

**Launch rule (learned from HO-001).** A subagent's model is fixed when its
child session starts. Assign the role model *before* launching; a mid-run file
change does not affect a running child. If the policy is `PENDING` for a role,
do not launch that role. After changing an agent model, reload the config or
start a fresh session before launching the review. The architect must never
pass a `model` override to the subagent tool; the agent file is the source of
truth.

## 5. Enforcement

`workflow/check_model_policy.py` reads the five agent files and checks:

- every role has an explicit `model` (strict);
- the architect family is used by no other role;
- the auditor family is used by no other role;
- QAQC’s family differs from both coder families;
- variants are collapsed and the family is the model ID’s first `-` token.

Approved exceptions are read from `workflow/model_policy.json` and reported as
`WAIVED`; they are never reported as `PASS`. It cannot judge “strongest”; R3 is
a human decision recorded in §3.

Exit codes: `0` valid/pending/waived (non-strict), `1` violation, `2` strict
mode with unassigned roles.

## 6. Current state

- **Architect:** `opencode-go/deepseek-v4.1-flash` — applied 2026-11-29 (DEC-052).
- **Auditor:** `opencode-go/minimax-m3.1-flash` — applied 2026-12-14 (DEC-059);
  qwen4-max returns 2026-12-27. WAIVER-001 retired.
- **QAQC:** `opencode-go/glm-5.3-flash` — applied 2026-12-14 (DEC-059).
- **coder-primary:** `opencode-go/qwen3.8-flash` — applied 2026-12-14 (DEC-059).
- **coder-secondary:** `opencode-go/qwen3.8-flash` — applied 2026-12-14 (DEC-059).
- `check_model_policy.py --strict` → **PASS** (R1, R2, R4, R6).
- **R3 note:** the auditor is the strongest reasoning model the owner has
  available on `opencode-go` (`minimax-m3.1-flash`). R3 is a human decision; if
  a stronger independent model is added, re-seat the auditor and record it.
