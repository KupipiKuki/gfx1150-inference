# OT-STRATA-002 — Project audit: evidence, claims, process and repo state

| Field | Value |
|---|---|
| **ID** | OT-STRATA-002 |
| **Type** | OWNER_TASK (owner → auditor) |
| **State** | **READY** (2026-12-11) — prepared by the architect at the owner's request; the auditor is the intake and owns this task |
| **From → To** | Owner → Auditor (`auditor`) |
| **Owner intent** | *"Lets hold here for a project audit, at this point the task is to clean and prune the repositories and prepare an auditor handoff."* |
| **Work package** | `project-audit-2026-12-11` |
| **Priority / timebox** | P0 · 3 working days |
| **Repo state at handoff** | workflow `main` @ `080b4f2`; Strata `strata-021-attn-scores` @ `23b4ba47b`; cleanup in `workflow/REPO_CLEANUP_2026-12-11.md` |

## 1. Scope (in)

A **project-level audit** of the Strata/DeepSeek work: the signed evidence chain
(HO-001…HO-021), the claims, the process, the plan versus execution, and the
repository state after the 2026-12-11 cleanup. The auditor verifies, does not
implement.

## 2. Out of scope

- The performance fix (HO-STRATA-022) and any new implementation.
- OLMoE (HO-STRATA-018, held) and the local-seat pilot (an assessment only).
- Re-litigating signed verdicts without new evidence; the audit may **carry**
  a finding, not reopen a PASS on opinion.

## 3. The audit questions (each must be answered with evidence)

1. **The support claim.** Is "DeepSeek-MoE-16B is supported" correctly scoped
   (a *correctness* claim: 0/48 at 16 tokens, 512-token parity), evidenced, and
   **accepted by the owner**? Is the missing owner acceptance in OT-STRATA-001 a
   real gap or covered elsewhere? Is the 4096-context boundary clearly stated as
   not live-tested?
2. **Evidence integrity.** Do the signed bundles still verify — hashes, fixed
   points, check counts, `verdict_check` — and do the approvals' numbers match
   the bundles (watch the known count drifts: HO-016 82→86→88, HO-020 88 after a
   composition correction)? Any citation that points at a missing or changed
   file?
3. **Memory safety.** Are the two fixes (HO-019 fit guard; HO-021 attention
   score buffer) correct, complete, and tested? Is there any **remaining**
   fixed-size array indexed by context (`[256]`, `[1024]`, …)? The S21 C-2
   `red[256]` ↔ `blockDim.x` coupling is the known open note.
4. **The baseline.** Is S6 (0.88 tok/s decode, 0.30 tok/s prompt, GTT order
   15 GB, `VmHWM` 10.36 GiB) reproducible and honestly scoped? Are the method
   (external differential, `perf` denied) and the "order 15 GB" wording sound?
5. **The performance diagnosis.** Is HO-020's hotspot supported (GPU-bound 87%,
   `k_f32_matvec` 52.6%, LM head 43.4%/token, attention serial, knee 497)? Are
   its recommendations (LM-head residency, fused decode) safe, bounded, and
   free of an implicit performance claim?
6. **Plan vs execution.** The `13-family-support-test-plan.md` S0–S7 for
   DeepSeek: which stages completed, which deviated, which are unmet
   (M0–M2 capability abstraction, OLMoE, the unmeasured `qwen4exp`, owner
   acceptance)? Are the deviations recorded (DEC-002/021/031/032/043)?
7. **Process integrity.** The seat changes (DEC-049/052/054), the QAQC
   transcription (DEC-053), the step-cap/packaging failures, the check-count
   drift, the board staleness, the F-1 evidence-script defect (DEC-055), the
   unmerged branches (`workflow/handoff-only`, `docs/session-handoff-2026-11-23`),
   and the stale claim in `14-local-agent-seats.md`.
8. **Repo hygiene.** Does `workflow/REPO_CLEANUP_2026-12-11.md` describe what was
   pruned accurately? Is anything pruned that the evidence needs? Is the
   remaining state reproducible (signed `build-hip` `d58ee239…`; engine
   `32ca569e…`; external dumps pinned)?

## 4. Detailed instructions

1. Read the board (`workflow/STATUS.md`), `DECISIONS.md` (DEC-001…055),
   `HANDOFF_CONTRACT.md`, `ENGINEERING_WORKFLOW.md`, and the cleanup record.
2. For each signed handoff (016, 017, 019, 020, 021), verify the approval,
   QAQC and audit reports, and the bundle's gates independently where cheap
   (re-hash, re-run the fixed-point check, re-derive a sample).
3. Answer the eight questions in a findings table: **severity**
   (Blocker/Major/Minor), **evidence** (command + output or file:line),
   **required action**, **owner**.
4. Produce a short "what the owner must decide" list (the unmerged branches, the
   65 GB `/tmp` pack, the performance target, OLMoE, owner acceptance).
5. Write **one** report; do not modify code, tests, docs, config, the handoffs,
   or the bundles.

## 5. Evidence requirements

- The report at `workflow/reports/audit/PROJECT-AUDIT-2026-12-11.md`.
- A re-verification log (commands, cwd, exit codes) for every check re-run.
- For any finding: the exact artifact, line, or hash that shows it.
- A statement of what was **not** verified and why (e.g., a full 4096-token
  parity run, the 65 GB pack regeneration).

## 6. Report format

```markdown
# Project audit — 2026-12-11

| Field | Value |
|---|---|
| Auditor | <name> |
| Model | <provider/model> |
| Verdict | PASS / PASS WITH CONDITIONS / FAIL |
| Handoffs reviewed | 016, 017, 019, 020, 021 |

## 1. Answers to the eight questions
| # | Question | Answer | Evidence | Confidence |
|---|---|---|---|---|

## 2. Findings
| # | Severity | Finding | Evidence | Required action | Owner |
|---|---|---|---|---|---|

## 3. Claims status
| Claim | State | Evidence | Scope |
|---|---|---|---|

## 4. What the owner must decide

## 5. What was not verified
```

## 7. Checkpoints

1. The auditor confirms the task and the scope within 4 working hours.
2. A first-pass findings list at the mid-point (owner + architect).
3. The final report; the architect responds with a remediation plan for every
   Blocker/Major; the owner accepts or rejects in this file.

## 8. Acceptance criteria

- The eight questions are answered with evidence.
- Every signed handoff is traced: approval ↔ QAQC ↔ audit ↔ bundle.
- Any count, hash, or wording discrepancy is reported with its artifact.
- The cleanup record is checked against the repositories.
- The report names what the owner must decide; the owner records acceptance in
  this file.

## 9. Signatures

| Role | Name | Date | Decision |
|---|---|---|---|
| Owner | Owner | 2026-12-12 | **ACCEPTED** |
| Auditor (intake) | Auditor (`qwen4-max`) | 2026-12-11 | REPORTED (PASS WITH CONDITIONS) |
| Architect (response) | Architect (`deepseek-v4.1-flash`) | 2026-12-12 | ACCEPTED; F-2/F-3 fixed, F-4/F-6 carried to HO-022 |

## 10. Owner acceptance and decisions — 2026-12-12

1. **DeepSeek correctness claim: ACCEPTED** — scope as `OT-STRATA-001` §9.6
   (correctness at 16 tokens = 0/48, 512-token parity; not a performance claim).
2. **`workflow/handoff-only`: ARCHIVED** as `archive/handoff-only-2026-12-11`
   (the F-5 stale claim fixed before archiving).
3. **`docs/session-handoff-2026-11-23`: ARCHIVED** as
   `archive/session-handoff-2026-11-23`.
4. **The 65.5 GB exact-f32 pack: KEPT** until HO-022's parity gate is signed.
5. **HO-022 target:** LM-head residency (bit-exact, ~1.15×) then fused decode;
   **floor 1.49×**, plausible 2–3×. The parity gate (0/48 at 16, 512-token
   parity) is non-negotiable; no promise beyond the measured result.
6. **OLMoE (HO-018): held** until HO-022 closes; **`qwen4exp` measured after**
   HO-022 (a no-engine-work baseline).
