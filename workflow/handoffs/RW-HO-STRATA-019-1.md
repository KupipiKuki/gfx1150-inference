# RW-HO-STRATA-019-1 — rework request

| Field | Value |
|---|---|
| **Rework ID** | RW-HO-STRATA-019-1 |
| **Original handoff** | HO-STRATA-019 — DeepSeek context fit guard (the OOB bug S6 found) |
| **From → To** | QAQC → Primary Coder (`coder-primary`) |
| **State** | REWORK |
| **Created (UTC)** | 2026-12-01 |
| **Reviewer** | QAQC (`opencode-go/glm-5.3-flash`) — re-check returns to this reviewer |

## 1. Failed criterion/criteria

The guard itself is **not** disputed: QAQC independently reproduced AC-1…AC-9
(5/5 guard cases exit 2 / named message / no `after model load`; positive 5+64
= 64 ids, first 16 = S5 P1; token gate 0/48; Qwen diff 0; tests exit 0;
apply-check exit 0 with exact tree identity `515815d5…`; `check_bundle
--strict` 68/0 `cmp`-fixed-point; single-file +21/−0 diff; no perf/quality
claim). The failure is confined to the **evidence bundle's own acceptance
driver and its recorded command**:

| # | Criterion failed | Evidence (command + output/line) |
|---|---|---|
| 1 | Evidence reproducibility (HANDOFF_CONTRACT §8: "Commands MUST be copy-paste reproducible"; manifest §6 "Commands are reproducible"; `commands.log` line 76 records the invocation with "# exit 0") | QAQC ran the **documented** command from `gfx1150-inference`: `bash workflow/evidence/HO-STRATA-019/scripts/gate_regress.sh` → script **exit 1**: `workflow/evidence/HO-STRATA-019/scripts/gate_regress.sh: line 52: cd: workflow/evidence/HO-STRATA-019/scripts: No such file or directory` → `FAIL token gate` → `…/bin/python3: can't open file '/gate_check.py': [Errno 2] No such file or directory` → `gate_check exit: 2` → `regress summary: 1 failures` (raw: QAQC capture `/tmp/opencode/qaqc019-regress.txt`). Root cause: `scripts/gate_regress.sh:52` resolves the checker as `$(cd "$(dirname "$0")" && pwd)/gate_check.py` **after** line 29 `cd "$STRATA"`, so a relative `$0` no longer resolves. The stored `artifacts/regress-summary.txt` (0 failures, no error) can only result from an absolute-path invocation — i.e. the run that produced the artifact is not the command recorded in `commands.log`. |

## 2. Required fix

- In `workflow/evidence/HO-STRATA-019/scripts/gate_regress.sh`: resolve the
  script directory **before** `cd "$STRATA"` (e.g.
  `SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"` near the top)
  and call `python3 "$SCRIPT_DIR/gate_check.py" "$RUNS"` at line 52.
- Same one-line hardening in `scripts/test_fit_guard.sh` (its `GEN` at :28
  currently works only because it precedes the `cd` at :33) — F-2, same
  pattern, fix while there.
- Update the bundle record so command and run agree again: correct the
  `commands.log` entry (and the manifest §1 cmd 4 row) to the invocation that
  was actually re-run, or record both forms; note the QAQC finding.
- **Do not expand scope:** no change to `src/deepseek/ds_engine.cu`, the
  Strata branch/commits, the guard, the pack, `build-deepseek`/`build-hip`
  binaries, or any AC-1…AC-9 substance. The Strata side of the handoff is
  already proven and is not part of this rework.

## 3. Evidence required to prove the fix

- The driver re-run **twice**, both exit 0 with `regress summary: 0 failures`
  and `TOKEN GATE: PASS (0/48)` in the fresh `token-gate.txt`:
  1. `bash workflow/evidence/HO-STRATA-019/scripts/gate_regress.sh`
     (relative, from `/home/kupipi/Documents/git/gfx1150-inference`);
  2. the same from a **different** cwd (e.g. `/tmp`), or via the absolute
     path — proving cwd-independence.
- Fresh engine/oracle transcripts still `cmp`-identical to the stored
  `artifacts/runs/*` and to the HO-016 references (gate_check's own 3/3 lines
  cover this; keep them in the refreshed `token-gate.txt`).
- Refreshed artifacts (`regress-summary.txt`, `token-gate.txt`), regenerated
  `hashes.txt` entries for the changed files, and a fresh
  `check_bundle --strict` **fixed point** (`cmp` exit 0, 68 checks, 0
  warnings).

## 4. Guard rails

- Fix only the failed criterion; no unrelated changes.
- No new dependencies; no Strata-repo change of any kind.
- Re-run the affected acceptance steps (AC-4/5/6 via the fixed driver); the
  other ACs' existing evidence stands.
- Update `workflow/evidence/HO-STRATA-019/` with the new run; no secrets.

## 5. Acknowledgment

| Role | Date | Note |
|---|---|---|
| Coder | 2026-12-01 | Acknowledged. Fix `de80dfa` on `wp/strata-019-ds-fit-guard`: `SCRIPT_DIR` resolved from `BASH_SOURCE` before any `cd` in `gate_regress.sh` (and the same hardening in `test_fit_guard.sh`, F-2); `gate_check.py` invoked as `"$SCRIPT_DIR/gate_check.py"`. Records corrected: `commands.log` (CODER_DONE invocation annotated with the form actually run + §RW-1 re-runs; the QAQC finding noted), manifest §1 cmd 4 row, manifest §4 RW note, `hashes-notes.txt` pin note. Re-runs: driver **relative from `gfx1150-inference`** → exit 0, `regress summary: 0 failures`, `TOKEN GATE: PASS (0/48)`; driver **absolute from `/tmp`** → exit 0, same; fit-guard from `/tmp` → exit 0, 5/5. Fresh outputs `cmp` byte-identical to the stored `artifacts/token-gate.txt`/`regress-summary.txt`. Raw captures added: `artifacts/rw1-rerun{1,2}.txt`, `artifacts/rw1-fitguard-summary.txt`; `hashes.txt` regenerated; `check_bundle --strict` fixed point re-converged (count in `artifacts/check_bundle.txt` tail). No change to `src/deepseek/ds_engine.cu`, the Strata branch/commits, the guard, the pack, `build-deepseek`/`build-hip`, or any AC-1…AC-9 substance. Ready for QAQC re-check. |
| QAQC (re-check) | 2026-12-03 | **PASS — rework closed.** Independent re-runs at `63181a9`: documented relative invocation → exit 0, 0 failures, 0/48; absolute from `/tmp` → exit 0, same; fresh `token-gate.txt`/`regress-summary.txt`/`engine_p1_tokens.txt` `cmp`-identical to the stored artifacts (command ↔ artifact agreement restored); `check_bundle --strict` **PASS (71 checks, 0 warnings)**, `cmp` fixed point; F-2 hardening verified; Strata still `20bd0c5b1` (+21, one file), `build-hip` `d58ee239…` untouched; rework scope held (`8b148b7..63181a9` = bundle-only). Full detail: `workflow/reports/qaqc/HO-STRATA-019-qaqc.md` §6. HO-STRATA-019 verdict: **PASS** → `AUDIT_REVIEW`. |

**Escalation:** a second failure on the same criterion goes to the architect.
