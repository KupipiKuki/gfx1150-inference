---
name: Handoff authoring
description: Emit self-contained coder, QAQC and audit briefs (plus report skeletons) for handoff-only execution, when no subagent seat is available
---

# Handoff authoring

Use when execution is `handoff-only` (the default, `workflow/EXECUTION_MODES.md`,
DEC-051). The architect writes the brief; the owner runs it in a non-API tool
(ChatGPT, Copilot, Gemini, a local server, or by hand); the tool returns files.

The normative contract is still `workflow/HANDOFF_CONTRACT.md`. This skill adds
the executor-facing layer on top of it.

## 1. Before writing

1. Read the handoff (`workflow/handoffs/HO-<id>.md`) and the evidence bundle.
2. Confirm the state. A brief is written at `READY` (coder) or `CODER_DONE`
   (QAQC) or `QAQC_REVIEW` (audit); it is not written for a `PROPOSED` handoff.
3. Name the executor and its model family. QAQC must differ from the coder
   (R4); the auditor is the strongest available and exclusive (R2/R3).

## 2. Files to write

| File | When |
|---|---|
| `workflow/handoffs/<HO-id>-CODER-BRIEF.md` | at `READY` |
| `workflow/handoffs/<HO-id>-QAQC-BRIEF.md` | at `CODER_DONE` |
| `workflow/handoffs/<HO-id>-AUDIT-BRIEF.md` | at `QAQC_REVIEW` (PASS) |

Each brief is self-contained. Do not write "see the handoff §4"; copy the
criteria and commands in.

## 3. Brief structure (all roles)

Every brief has these sections, in this order:

1. **Role and hard rules** — who the executor is, what it may not do, the one
   file it writes, and the statement it must end with ("I did not modify code,
   tests, docs, or configuration").
2. **Context** — the project, the work package, why it exists, the profile
   (hardware, model, quant, workload).
3. **Target (pinned)** — branch, commits, base, and the exact diff range. Name
   architect-only commits that are out of scope.
4. **Scope / out of scope** — explicit, with files/areas.
5. **Inputs** — paths and hashes the executor will use.
6. **Acceptance criteria** — numbered, each with the exact command, cwd, env,
   and expected result. No "looks good".
7. **Evidence to return** — the manifest path, raw outputs, artifacts, hashes.
8. **Guard rails** — files not to touch, dependencies not to add, commands not
   to run, claims not to make, and the ways the result could be faked.
9. **Report format** — the skeleton the executor fills (see §5).
10. **Stop conditions** — what to do when a command cannot run, a criterion
    fails, or the scope is wrong (record `BLOCKED`/`FAIL` with the exact
    evidence; never invent a pass).
11. **First action** — the single command to start with, so the executor does
    not wander.

## 4. Rules for the content

- **Copy, do not point.** The executor may not have the workflow files open.
- **Commands are copy-paste.** Include the working directory and any
  `LD_LIBRARY_PATH`/env that changes behaviour.
- **One profile per claim.** Name hardware, model family, quant, workload.
- **State the traps.** For a numeric gate, name the ways it could be faked
  (changed prompts, changed rule, changed pack, changed token count).
- **Pre-register the decision rule.** "If X, the verdict is FAIL; if Y, PASS."
- **No secrets.** Redact tokens; never put a key in a brief.

## 5. Report skeletons

QAQC uses `workflow/templates/QAQC_REPORT.md`; the audit uses
`templates/AUDIT_REPORT.md`. Embed the skeleton in the brief **and** tell the
executor to write the file at `workflow/reports/qaqc/<id>-qaqc.md` (or
`reports/audit/`).

For a handoff with **judgement calls** (not just pass/fail commands), add a
section to the skeleton:

```markdown
## N. Rulings

| # | Question | Ruling | Evidence | Confidence |
|---|---|---|---|---|
| 1 | <the question> | <answer> | <file:line / command output> | high/medium/low |
```

The ruling must cite evidence, not opinion.

## 6. After the executor returns

1. Verify the returned files exist and are in the right paths.
2. Re-run the cheapest decisive command yourself if you can; otherwise check
   that the report's command/output pairs are consistent.
3. Record the transition in the handoff and `STATUS.md`.
4. **PASS** → write the next brief (QAQC, then audit). **FAIL** → write
   `RW-<HO-id>-<n>.md` naming the failed criterion and the exact evidence.

## 7. Do not

- Do not launch a subagent in handoff-only mode.
- Do not accept a chat summary as evidence.
- Do not let the same model family fill the coder and QAQC briefs.
- Do not widen the scope to "help" the executor pass.
