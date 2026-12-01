# QAQC report — HO-STRATA-017

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-017 (DeepSeek S6/S7: baseline, GTT/`dmesg` envelope, HO-007 regression) |
| **Reviewer** | QAQC |
| **Date (UTC)** | 2026-11-30 |
| **Verdict** | **PASS** |
| **Scope reviewed** | Workflow branch `wp/strata-017-s6-envelope` @ coder commit `2ed2612` (base `main` @ `fcc1a7e`); Strata **read-only** tree `3c2f89555` (no source diff — this is a measurement handoff); evidence bundle `workflow/evidence/HO-STRATA-017/` @ `afee842`+close |
| **Reviewer model** | `opencode-go/glm-5.3-flash` (recorded per DEC-006 / model policy) |

## 0. Pins verified before review (AC-1 / AC-10)

| Check | Command | Observed | Expected | ✓ |
|---|---|---|---|---|
| Workflow repo | `git status --porcelain`; `git log --oneline -1` | clean; HEAD `2ed2612` "HO-STRATA-017: CODER_DONE — DoD met, §13 CODER_TO_QAQC attached" | `2ed2612` | ✓ |
| Strata HEAD | `git -C …/strata rev-parse HEAD` | `3c2f89555ad5723e4ecfa8e1995fc8921d93b556` | `3c2f89555` | ✓ |
| Strata clean | `git status --porcelain` | empty | empty | ✓ |
| Strata source diff | `git diff --stat 3c2f89555` | empty (AC-10) | empty | ✓ |
| `build-deepseek/strata` | `sha256sum` | `8b84f55a8332be1340decb94f85fcc49ad6f483ceb9e1889b8d6826b986ae432` | `8b84f55a…` | ✓ |
| `build-hip/strata` | `sha256sum` | `d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858` (re-hashed **again after** AC-7/envelope re-runs: unchanged) | `d58ee239…` | ✓ |

## 1. Acceptance criteria re-run

Every criterion below was re-run by QAQC; nothing was taken from the coder's
output on trust.

| # | Criterion | Command | Observed | Pass? |
|---|---|---|---|---|
| **AC-1** | Engine + binaries pinned | §0 table above | all pins match; Strata clean | **PASS** |
| **AC-2** | 64 greedy tokens, deterministic | offline `cmp` of committed B1/B2/B3 + env64 `gen:` line; live 64-token run via the committed wrapper | B1≡B2, B1≡B3, env64≡B1 **all exit 0**; live re-run `walltime_run.py QB1 5 64 p1` → `cmp` vs `B1.tokens.txt` **exit 0** (4 committed + 1 live = 5 identical 64-token sequences); `wc -w` = 64/64/64; first 16 = `8913 13 185 40619 317 254 6077 280 …` = S5 P1 (cross-checked against `HO-STRATA-016/artifacts/runs/engine_p1_tokens.txt`) | **PASS** |
| **AC-3** | Decode baseline (external differential) | `walltime_run.py QA1 5 1 p1` + `walltime_run.py QB1 5 64 p1` (one fresh A/B pair) | QA1 wall **6.221 s**, QB1 wall **76.719 s** → 63/70.498 = **0.894 tok/s**, inside the expected 0.80–0.95 band and consistent with the coder's three raw values (0.882/0.893/0.884, median 0.88); arithmetic re-checked from `runs.tsv`: 63/(77.986−6.552)=0.882, 63/(77.022−6.500)=0.893, 63/(77.482−6.171)=0.883; GNU-time `Elapsed` lines cross-check (`0:06.55`, `1:17.98`, …) | **PASS** |
| **AC-4** | Prompt baseline (time-boxed) — **arithmetic verified, 2048 arm NOT re-run (93.5 min)** | slope arithmetic from committed `runs.tsv` + GNU-time files | 1536/(5609.398−428.671) = 1536/5180.727 = **0.29648 → 0.30 tok/s** as stated; walls cross-checked against raw GNU time: p512r1 `Elapsed 7:08.66` (= 428.66 s), p2048r1 `Elapsed 1:33:29` (= 5609 s), both `Exit status: 0`; prompt files = **512 / 2048 / 4095** tokens, fixed P1-prefix pattern (`549,6077,280,7239,317,…`), committed with hashes in `hashes.txt`; **4095 arm: NOT measured, stated with the time-box reason** (`ac4-prompt.txt`: "p4095: NOT MEASURED — AC-4 time-boxed to 512/2048 (architect commit f101a98…)"); **4096 + 1 never run** (largest run is 2048+1) | **PASS** |
| **AC-5** | GTT/RSS envelope | committed `run_envelope.sh` re-run (~3 min) | peak polled **15254 MB** over 156 samples (mean gap 0.50 s) — same order 15 GB as the coder's 15182 MB (sampling jitter, as the manifest itself disclaims); TOTAL_GTT 47073 MB; pre/post USED_GTT **95 MB** (full release); `env64` VmHWM **10 862 448 kB = 10.36 GiB**, **Swaps 0**, exit 0 → no OOM; poller ran only around `env64`, never around a timed pair (§6) | **PASS** |
| **AC-6** | `dmesg` health | same re-run | new-lines diff grep **exit 1 (none new)**; amdgpu error/reset grep **exit 1**; committed `dmesg-before.txt` and `dmesg-after.txt` have the **same SHA256** (`9d292bc…`, `hashes.txt` lines 11–12) — literally zero new kernel lines across the window, stronger than the coder's claim | **PASS** |
| **AC-7** | HO-007 regression, bit-identical | committed `run_ac7.sh` re-run (~4 min, both builds) | `build-deepseek` diff vs `HO-STRATA-007/artifacts/generated-token-ids.txt` **exit 0**; `build-hip` diff **exit 0**; ids `cmp` equivalent (identical SHA256 `d66cf46…` for both `.ids`, `hashes.txt` lines 22/24); `build-hip/strata` re-hashed `d58ee239…` after the run — **never rebuilt** | **PASS** |
| **AC-8** | Evidence gate | `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-017 --strict` (fresh) | **exit 0 — PASS (82 checks, 0 warnings)**; `cmp` fresh output vs `artifacts/check_bundle.txt` **exit 0** → fixed point reproduced on the committed tree | **PASS** |
| **AC-9** | No claim without artifact; one profile | manifest audit (§2/§3 of this report) | every number in the manifest cites a file in `artifacts/`; profile table has exactly two rows (**P-DS** DeepSeek / **P-QW** Qwen regression), each with model, quant, host, workload; no cross-profile transfer claimed | **PASS** |
| **AC-10** | No source change | `git diff --stat 3c2f89555` (Strata); cumulative | empty; Strata HEAD unchanged at `3c2f89555`; `build-hip` digest unchanged after all QAQC re-runs | **PASS** |

## 2. Diff and guard-rail review

- [x] **Diff is within scope; no unrelated files.** `git diff --name-only fcc1a7e..2ed2612` =
  `workflow/evidence/HO-STRATA-017/**` (bundle), `workflow/handoffs/HO-STRATA-017.md`,
  `workflow/STATUS.md` (the HO-017 row), and `.opencode/agents/{coder-primary,qaqc}.md`
  ("raise coder/qaqc step caps" — from the **architect's own READY commit** `b61bbd4`,
  not coder scope drift). No Strata source files anywhere in the diff.
- [x] **No new dependencies.** Wrapper/tooling is pure Python 3 stdlib + `/usr/bin/time`,
  `amd-smi`, `dmesg` — all named in the handoff.
- [x] **No secrets.** Pattern scan over the bundle found nothing; the gate's own
  B7-secrets check passes (credential-shaped strings: none).
- [x] **No skip hidden as a pass.** Every observed failure is kept verbatim, not hidden:
  the path-typo launch (nine pre-engine exit 1: `ac4-failed-first-launch.log`), the
  00:19Z SIGTERM kill mid-`p512r1` (partial row **discarded**, cut transcript + kill log
  kept for provenance as `p512r1-killed.*` and `phase4-r2-killed.log`), and the empty
  cells from the pre-fix GNU-time regex. The bad headline numbers (0.88 tok/s; 0.30
  tok/s) are recorded as results, per §6 "a bad number is a result".
- [x] **Evidence matches the commands run.** Raw GNU-time `Elapsed` values in
  `runs/*.time.txt` match every wall in `runs.tsv` and every derived number in
  `ac3-decode.txt` / `ac4-prompt.txt`; token-file byte counts match 512/2048/4095
  token counts; gate output is byte-identical to a fresh run.
- [x] **OOB guard never exercised.** No run exceeded `n_prompt + max_new = 4096`
  (largest = 2048+1); the carried OOB finding (`ds_engine.cu` clamps `max_context`
  to 4096 with no fit guard) is stated as **not exercised** in the manifest (method
  §2a and findings §3) and marked for a separate bugfix handoff.
- [x] **GTT poll never distorted a timed pair** — dedicated `env64` run only.
- [x] **`build-hip` untouched** — digest identical before and after all runs (coder's
  and mine).

## 3. Findings (severity order)

| # | Severity | Finding | File:line / evidence | Required action |
|---|---|---|---|---|
| 1 | Minor | The AC-4 slope is written as `0.2964`; 1536/5180.727 = 0.296483…, which rounds to **0.2965** at 4 dp (the value is truncated, not rounded). The headline `0.30 tok/s` is unaffected. | `manifest.md` results table (AC-4 row); `commands.log` (~line 108) | None (cosmetic; no re-run needed). Auditor may note it. |
| 2 | Minor | The manifest headline cites the Qwen figure as "~19.5 tok/s" without naming the artifact inline; the artifact exists (`workflow/evidence/HO-STRATA-016/test-output.txt:315`, same build `3c2f89555`, same host) **and** this bundle's own P-QW rows print **20.2 tok/s** (`artifacts/qwen-build-{deepseek,hip}.txt`). The "~20×" comparison is host-relative context mandated by the architect (§11 log), not a transfer claim; the manifest explicitly forbids cross-profile transfer. | `manifest.md` headline; `artifacts/qwen-build-hip.txt` | None. Suggest the auditor cite the 20.2 tok/s in-bundle artifact in the audit report. |
| 3 | Minor | The GTT peak is sampling-limited (cadence ~0.5 s incl. `amd-smi` call time); my re-run peaked at 15254 MB vs the coder's 15182 MB (+72 MB). The manifest already states the true peak "may be slightly higher than the maximum sample" and commits the raw TSV. | `artifacts/gtt-poll.tsv`; `run_envelope.sh` output | None. Claim stays "order 15 GB ± sampling jitter" — do not quote 15182 as exact. |
| 4 | Minor | `prompts/prompt_4095.tokens` is committed although the 4095 arm was never measured. This is per rev-2 decision 3 (generator + token files committed) and the omission is disclosed; not scope drift. | `prompts/prompt_4095.tokens`; `ac4-prompt.txt` | None. |

No blocker, no major finding. No failed criterion.

## 4. Rulings

1. **Method ruling (rev-2, upheld).** The DeepSeek path emits no tok/s line
   (verdicts 1a/2a/3 of the architect, §11): the external differential wall clock
   via the committed wrapper is the accepted method. QAQC verified the method is
   what actually ran — `walltime_run.py` times `perf_counter` around
   `/usr/bin/time -v build-deepseek/strata …`, appends `runs.tsv`, and the raw
   `Elapsed` cross-checks agree to the third digit.
2. **Honesty ruling.** The headline numbers (0.88 tok/s decode; 0.30 tok/s
   prompt slope) are recorded with raw walls, raw GNU-time lines, three values +
   median (decode), warm-up discarded, and two failed/aborted launches kept
   verbatim. No cherry-picking: the coder's B2 (the fastest pair, 0.893) is
   reported as-is next to the slower ones, and the median is computed from all
   three.
3. **4095 omission ruling.** Correctly disclosed in three places (handoff §9,
   manifest method + AC-4 row, `ac4-prompt.txt`) with the cost reason
   (~1.1 s/position → ~75 min/run; observed p2048 cost 93.5 min already exceeded
   the estimate, per-position cost superlinear). No rate claim beyond 2048
   tokens is made ("no rate behaviour beyond 2048 tokens is claimed
   (linear or otherwise)" — manifest limits).
4. **Profile ruling.** Exactly two profile rows (P-DS, P-QW); the Qwen regression
   is a separate row as required; no performance claim beyond the measured
   profiles; the ~20× Qwen comparison is host-relative context the architect
   mandated, carried with artifacts, and explicitly non-transferable.

## 5. Verdict and next state

- **PASS** → `AUDIT_REVIEW`. Report: `workflow/reports/qaqc/HO-STRATA-017-qaqc.md`.
  Evidence path: `workflow/evidence/HO-STRATA-017/`. QAQC→Auditor handoff:
  `workflow/handoffs/HO-STRATA-017-QAQC_TO_AUDITOR.md`.
- The auditor should carry to the architect: (a) the carried **OOB engine
  finding** (`n_prompt + max_new > 4096` writes past the KV cache, no fit guard)
  — stated as not exercised, needs a separate bugfix handoff; (b) the carried
  **superlinear prompt cost / ~20× decode gap** — needs a separate performance
  handoff; (c) findings 1–3 above (cosmetic).

## 6. Statement

I did not modify code, tests, docs, or configuration. This report and the
QAQC_TO_AUDITOR handoff are the only artifacts I wrote. All acceptance
criteria were re-run independently on the pinned tree; the 2048 prompt arm was
not re-run (93.5 min) and its arithmetic was verified from the committed raw
time files instead, per the coder's §13 re-run list and the handoff's
time-box.
