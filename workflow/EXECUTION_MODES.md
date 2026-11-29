# Execution modes — handoff-only vs automated

**Status:** adopted 2026-11-28 (DEC-051), **superseded 2026-11-29 (DEC-052)**:
automated is the default again; `handoff-only` is the fallback. Kept as the
fallback procedure; **do not merge this branch as-is** (it archives the active
agents).
**Supersedes:** the subagent-launch assumption in `ENGINEERING_WORKFLOW.md` §16.

---

## 1. Why

The workflow must not depend on a funded API seat. The **handoff is the
contract**; the executor is interchangeable. When the paid seats are exhausted,
the work still moves because the next role is a document, not a process.

The failure that forced this: QAQC and the auditor both ran on one account, the
account ran out of credit, and a finished work package parked at `CODER_DONE`
with no way to review it. The review was blocked by billing, not by evidence.

## 2. The two modes

| | **`handoff-only`** (default) | **`automated`** (opt-in) |
|---|---|---|
| Executor | ChatGPT / Copilot / Gemini / a local server / you | OpenCode subagents |
| Needs | repo access, or a paste of the brief | funded API seats |
| Architect does | writes the handoff **and the briefs** | launches the subagent |
| Output | files in the repo | subagent messages + files |
| Gates | unchanged | unchanged |

## 3. What changes in handoff-only

Per work package the architect writes:

- `workflow/handoffs/HO-<project>-<nnn>.md` — the record (contract).
- `workflow/handoffs/<HO-id>-CODER-BRIEF.md` — the coder's runnable brief.
- `workflow/handoffs/<HO-id>-QAQC-BRIEF.md` — the reviewer's runnable brief.
- `workflow/handoffs/<HO-id>-AUDIT-BRIEF.md` — when the audit gate is reached.

Each brief is **self-contained**: role, context, scope, out-of-scope, inputs
with paths, acceptance criteria with exact commands, evidence requirements,
guard rails, the report format, and the stop conditions.

The executor returns **files, not chat**. A chat summary is not evidence. The
architect verifies the returned evidence against the brief and records the
transition in the handoff and `STATUS.md`.

## 4. What does not change

- `HANDOFF_CONTRACT.md`, the state machine, the five gates, RACI, the evidence
  rules.
- Model separation (R1–R8) applies to the **executor**: QAQC must use a
  different model family from the coder; the auditor is the strongest available
  and exclusive; no model reviews its own work.
- No claim without an artifact; no silent scope change; no secrets.

## 5. The brief is the interface

A brief must be runnable by a tool that has never read this repo's workflow. If
the executor needs a file, the brief names it. If a command is needed, the
brief contains it. If a judgement is needed, the brief states the question, the
evidence that settles it, and what a wrong answer looks like.

The brief is not a summary of the handoff. It is the handoff **plus** the
executor's role, limits, and report skeleton.

## 6. Roles and accountability

The brief names the role the executor plays ("You are the coder for
HO-…"). The executor's model is recorded in the returned report. The architect
remains accountable for the handoff; the owner remains accountable for scope;
the auditor remains accountable for the integrity of the evidence.

## 7. Switching modes

- **handoff-only → automated:** when the seats are funded, the architect may
  launch the subagent instead of writing a brief. Record the mode in
  `STATUS.md` for that handoff.
- **automated → handoff-only:** the default; no decision needed.

## 8. Layout

```text
workflow/
  EXECUTION_MODES.md              this file
  handoffs/
    HO-<id>.md                    the contract
    HO-<id>-CODER-BRIEF.md        coder runnable brief
    HO-<id>-QAQC-BRIEF.md         reviewer runnable brief
    HO-<id>-AUDIT-BRIEF.md        auditor runnable brief
  reports/
    qaqc/<id>-qaqc.md             the reviewer writes this
    audit/<id>-audit.md           the auditor writes this
```

The archived role prompts live in `.opencode/agents/archive/`; they are text to
paste into an executor, not launchers.
