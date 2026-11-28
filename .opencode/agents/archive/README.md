# Archived role prompts

These four files were OpenCode **subagents** that the architect launched. That
mode is retired (DEC-051, `workflow/EXECUTION_MODES.md`): every launch billed an
API seat, and when the balance ran out the gate stopped, not the work.

They are kept here as **role prompts** — text you paste into an executor
(ChatGPT, Copilot, Gemini, a local server, or yourself) when you run a brief
from `workflow/handoffs/<HO-id>-*-BRIEF.md`.

## What they are for

| File | Use |
|---|---|
| `coder-primary.md` | the coder's role and limits; paste above a `CODER-BRIEF` |
| `coder-secondary.md` | low-priority coder variant |
| `qaqc.md` | the reviewer's role and limits; paste above a `QAQC-BRIEF` |
| `auditor.md` | the auditor's role and limits; paste above an `AUDIT-BRIEF` |

## What they are not

- They are not launchers. Nothing in this repository starts them.
- They do not override the brief. The brief is the contract; these set the
  role's tone and the hard limits (no code edits by QAQC, no final approval by
  the auditor, and so on).
- Their `model:` lines are the **old** seat assignments, kept for the record.
  The executor's model is recorded in the returned report, and MODEL_POLICY
  applies to it.

## Restoring the automated mode

If the seats are funded again, the architect may re-enable a subagent for a
specific handoff. Move the file back to `.opencode/agents/`, restore the
`subagent` allow permissions, and record the mode in `STATUS.md`. Do not run
both modes for the same handoff.
