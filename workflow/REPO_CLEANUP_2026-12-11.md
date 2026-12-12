# Repository cleanup — 2026-12-11

**Trigger:** owner request ahead of a project audit ("clean and prune the
repositories and prepare an auditor handoff").
**Scope:** the workflow repo `gfx1150-inference` and the engine repo `strata`.
**Rule:** merged and regenerable things are pruned; **unique, unmerged work is
kept** and listed for an owner decision. Evidence bundles are never pruned.

---

## 1. Workflow repo (`gfx1150-inference`)

| | Before | After |
|---|---|---|
| Local branches | 32 | **3** |
| Remote branches | 17 | **1** (`origin/main`) |
| Worktrees | 4 (1 real + 3 prunable `/tmp`) | **1** |
| `.git` size | 58 MB | **30 MB** |

**Pruned**

- **30 merged local branches** (the HO-001…021 work-package branches, the
  `merge/*` record branches, the docs/chore/research branches merged to `main`).
- **17 merged remote branches** — only `origin/main` remains.
- The `gfx-local-seats` worktree and three prunable detached worktrees under
  `/tmp/opencode/`.
- `__pycache__` / `*.pyc` directories (gitignored; not part of the record).
- `git gc --prune=now` after the branch deletions (58 MB → 30 MB).

**Kept — unique and unmerged (owner decision)**

| Branch | Content | Why kept |
|---|---|---|
| `workflow/handoff-only` | `EXECUTION_MODES.md`, `.opencode/skills/handoff-authoring/`, `planning/strata-engine/14-local-agent-seats.md`, DEC-051 | The fallback procedure and the local-seat assessment. Superseded by DEC-052/055 but not merged; it also carries one stale claim (the "free endpoint" line in `14-local-agent-seats.md`, corrected only in DEC-051). |
| `docs/session-handoff-2026-11-23` | `SESSION_HANDOFF_2026-11-23.md`, `REFERENCE_SERVER.md`, a STATUS delta | Historical record; the current `STATUS.md` supersedes it. |

**Not touched:** `workflow/evidence/` (33 MB — the audit record),
`workflow/reports/`, the handoff and decision files.

## 2. Strata repo (`strata`)

| | Before | After |
|---|---|---|
| Branches | 7 | **2** (`main`, `strata-021-attn-scores`) |
| `.git` size | 122 MB | **118 MB** |

**Pruned**

- **5 ancestor branches** — `strata-012`, `-014`, `-015`, `-016`, `-019` — all
  ancestors of `strata-021-attn-scores`, so their commits remain reachable. The
  SHAs cited in the handoffs (`3c2f89555`, `20bd0c5b1`, …) still resolve.
- `build-noengine/` (**111 MB**) — a build output of S6, regenerable from
  `HO-STRATA-016/artifacts/build-noengine.txt`; the captures and binary digests
  remain in the bundle.
- `__pycache__` directories; `git gc --prune=now`.

**Kept**

- `build-hip/` (147 MB) — the **signed** binary `d58ee239…`; the regression
  control and the pinned baseline.
- `build-deepseek/` (151 MB) — the current engine `32ca569e…` (S21); needed for
  the next handoff.
- `main` (upstream) and `strata-021-attn-scores` (`23b4ba47b`) — the engine base
  for the performance work.

## 3. External, not repositories (left in place)

- `/tmp/opencode/deepseek-moe-16b-f32.gguf` — **65.5 GB**, the exact-f32 oracle
  input; regenerable but expensive. Needed for any future parity work.
- `/tmp/opencode/HO-STRATA-016-dumps/` — 78 MB, the external full-logits dumps,
  pinned by digest in `HO-STRATA-016/hashes-notes.txt`.
- `/tmp/opencode/HO-STRATA-020/` and the audit/QAQC scratch — staging only.

## 4. Decisions left to the owner

1. `workflow/handoff-only`: merge the fallback skill/mode (and fix the stale
   claim), archive it, or delete it?
2. `docs/session-handoff-2026-11-23`: merge as history, archive, or delete?
3. `/tmp/opencode/deepseek-moe-16b-f32.gguf` (65.5 GB): keep, or delete and
   regenerate when parity work resumes?

## 5. Verification

- Both working trees clean; `git status --porcelain` empty.
- `build-hip/strata` still `d58ee239…`; `build-deepseek/strata` `32ca569e…`.
- `strata-021-attn-scores` @ `23b4ba47b`; workflow `main` @ `080b4f2` at cleanup
  time.
