# Project audit — 2026-12-11

| Field | Value |
|---|---|
| Auditor | Auditor (OT-STRATA-002 intake), subagent spawned by the architect session |
| Model | `alibaba-token-plan/qwen4-max` (family `qwen4`, DEC-056; steps 100) |
| Verdict | **PASS WITH CONDITIONS** |
| Handoffs reviewed | 016, 017, 019, 020, 021 (full re-verification); 001/005/007/008/010/011/012/013/014/015 traced by approval/board/citation |
| Task | OT-STRATA-002 (`workflow/handoffs/OT-STRATA-002.md`, brief `OT-STRATA-002-BRIEF.md`) |
| Repo state audited | workflow: branch `workflow/auditor-qwen4-2026-12-11` @ `f135bc3`, `main` @ `03a3208`, tree clean. Strata: `strata-021-attn-scores` @ `23b4ba47b`, tree clean, branches `main` + `strata-021-attn-scores` |
| Date (UTC) | 2026-12-11 |

**Independence caveat (DEC-056, disclosed as required):** the auditor (`qwen4`)
and the coders (`qwen3.8`) share the **Alibaba/Qwen vendor** but are different
model generations; R7 treats them as different families and the owner explicitly
chose this seat. QAQC is `alibaba-token-plan/glm-5.3` (Zhipu, family `glm`) and
the architect is `opencode-go/deepseek-v4.1-flash` (DeepSeek) — separate vendors.
`python3 workflow/check_model_policy.py --strict` re-run by the auditor:
**PASS** (R1, R2, R4, R6), exit 0. This caveat bounds the independence of this
audit; it is recorded per DEC-056 §"Independence caveat, disclosed".

**Verdict rationale.** All five signed bundles re-verify independently
(hashes, strict gates, fixed points, verdict checks, byte-identical
re-derivations). No Blocker: no hash failure, no claim without an artifact, no
silent scope change found. One **Major** process gap (the DeepSeek support claim
has no recorded owner acceptance — plan S7 requires it) and five **Minor**
findings. The signed PASS verdicts are not re-litigated; findings are carried
with evidence. Conditions are listed in §4.

---

## 0. Re-verification log

All commands run from `/home/kupipi/Documents/git/gfx1150-inference` unless
noted. Mutable outputs staged under `/tmp/opencode/audit-020/` and
`/tmp/opencode/audit-sha-*.txt` (DEC-055 discipline; nothing written into any
bundle). This report is the only repo file the auditor wrote.

| # | Command | Result | Exit |
|---|---|---|---|
| 1 | `git log --oneline -1` | `f135bc3 DEC-056: auditor re-seated…` | 0 |
| 2 | `git status --porcelain` | empty (clean) | 0 |
| 3 | `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-016 --strict` | **PASS (88 checks, 0 warnings)** | 0 |
| 4 | `… HO-STRATA-017 --strict` | **PASS (86 checks, 0 warnings)** | 0 |
| 5 | `… HO-STRATA-019 --strict` | **PASS (71 checks, 0 warnings)** | 0 |
| 6 | `… HO-STRATA-020 --strict` | **PASS (88 checks, 0 warnings)** | 0 |
| 7 | `… HO-STRATA-021 --strict` | **PASS (79 checks, 0 warnings)** | 0 |
| 8 | `sha256sum -c workflow/evidence/HO-STRATA-016/hashes.txt` | **51 OK, 0 FAILED** | 0 |
| 9 | `sha256sum -c …/HO-STRATA-017/hashes.txt` | **72 OK, 0 FAILED** | 0 |
| 10 | `sha256sum -c …/HO-STRATA-019/hashes.txt` | **57 OK, 0 FAILED** | 0 |
| 11 | `sha256sum -c …/HO-STRATA-020/hashes.txt` | **68 OK, 0 FAILED** | 0 |
| 12 | `sha256sum -c …/HO-STRATA-021/hashes.txt` | **66 OK, 0 FAILED** | 0 |
| 13 | `python3 workflow/evidence/HO-STRATA-016/scripts/verdict_check.py` | **34 checks, 0 failures, RESULT: PASS** | 0 |
| 14 | Stored gate tails (`artifacts/check_bundle.txt`, all five) | 88 / 86 / 71 / 88 / 79 — identical to the fresh runs (fixed points hold) | 0 |
| 15 | `cd /home/kupipi/Documents/git/strata && git log --oneline -1 && git status --porcelain && git branch` | `23b4ba47b HO-STRATA-021…`; clean; `main`, `strata-021-attn-scores` | 0 |
| 16 | `sha256sum build-hip/strata build-deepseek/strata` (strata repo) | `d58ee2398596d1a1…f5858` ✓ pin; `32ca569e97e5f366…fb32c3` ✓ pin | 0 |
| 17 | `grep -n "context fit guard" src/deepseek/ds_engine.cu` | lines 701, 713 (guard present) | 0 |
| 18 | `grep -rn "scores\[256\]" src/deepseek/` | no match — fixed buffer absent | 1 |
| 19 | `grep -rn "red\[256\]" src/deepseek/` | `ds_kernels.cu:56` (per-thread staging; see F-4) | 0 |
| 20 | `gunzip -c artifacts/rocp-gpu16/kernel_trace.csv.gz \| sha256sum` | `4101f4da6bcbe76e…ac5684e` = hashes-notes pin ✓ | 0 |
| 21 | `gunzip -c artifacts/rocp-gpu16/hip_api_trace.csv.gz \| sha256sum` | `b8b12978304cf843…c5ebe` = pin ✓ | 0 |
| 22 | `gunzip -c artifacts/rocp-gpu128/kernel_trace.csv.gz \| sha256sum` | `217dc18005c2198b…50e890` = pin ✓ | 0 |
| 23 | `python3 …/HO-STRATA-020/scripts/analyze_trace.py <gpu16 kernel csv> <gpu16 hip csv> 23.882` | **byte-identical** to `artifacts/rocprof-summary.txt` (`diff` exit 0): 46,725 dispatches, busy 87.0 %, `k_f32_matvec` 52.6 % of wall, dequant 33.1 % | 0 |
| 24 | `python3 …/call_site_budget.py <gpu16 kernel csv> 5 16 23.882` | **byte-identical** to `artifacts/call-site-budget.txt`; **20 OK / 0 BAD** | 0 |
| 25 | `python3 …/per_position.py <gpu128 csv>` | **byte-identical** to `artifacts/per-position-p128.txt` | 0 |
| 26 | `python3 …/per_position.py artifacts/rocp-gpu1024/k_mha_decode_rows.csv 28 2048` | knee 497, 26.17→66.87 µs, 2.56× identical; 4 span/floor lines differ ≤0.2 % (disclosed, see §1 Q5) | 0 |
| 27 | `python3 …/per_position.py /tmp/opencode/HO-STRATA-020/gpu1024/rocp/p1024_kernel_trace.csv 28 2048` | **byte-identical** to `artifacts/per-position-p1024.txt` (full pinned trace) | 0 |
| 28 | `sha256sum /tmp/opencode/HO-STRATA-020/gpu1024/rocp/p1024_kernel_trace.csv` | `d754ca629d0475c3…69d723` = pin ✓ (499 MB external trace intact) | 0 |
| 29 | `sha256sum /tmp/opencode/HO-STRATA-016-dumps/*` (12 files) | all 12 digests = `HO-STRATA-016/hashes-notes.txt` table ✓ | 0 |
| 30 | `sha256sum /tmp/opencode/deepseek-moe-16b-f32.gguf` (65.5 GB) | `8cd778a7fd6a077f…591f27` = HO-016 pin ✓ | 0 |
| 31 | `python3 workflow/check_model_policy.py --strict` | **PASS** (R1, R2, R4, R6); five seats as DEC-056 | 0 |
| 32 | `du -sh .git workflow/evidence` | 30 M / 33 M = cleanup record ✓ | 0 |
| 33 | `du -sh strata/.git strata/build-hip strata/build-deepseek` | 118 M / 147 M / 151 M = cleanup record ✓; `build-noengine` absent (pruned as recorded) | 0 |
| 34 | `ls /tmp/noengine-*.log` | all four RW-1 build logs still present (regeneration inputs intact) | 0 |
| 35 | `git show 3f52c8c:…/rocp-gpu16/kernel_trace.csv.gz \| gunzip -c \| sha256sum` (also `223316c`, `HEAD`) | `4101f4da…` at all three commits — artifact unchanged since CODER_DONE | 0 |
| 36 | Hand arithmetic on `HO-STRATA-017/artifacts/runs.tsv` | 63/71.434=0.882, 63/70.522=0.893, 63/71.311=0.884 → median **0.88**; 1536/5180.727=0.296→**0.30**; 10862572 kB = **10.36 GiB** ✓ | — |

**Auditor errors, disclosed (both corrected, neither is a bundle defect):**

1. An initial `sha256sum -c` run from *inside* each bundle directory failed
   ("No such file or directory") because `hashes.txt` paths are repo-root
   relative. Re-run from the repo root: all OK (rows 8–12).
2. An extraction loop used `basename kernel_trace.csv.gz` for **both** the
   gpu16 and gpu128 traces, so the p128 extraction overwrote the gpu16 file in
   the auditor's staging. The overwritten file (286,317 dispatches) was briefly
   mistaken for a mis-packaged gpu16 artifact. Cross-checking the git blob at
   `223316c`, `3f52c8c` and `HEAD` (row 35) showed the committed artifact is and
   always was the correct `4101f4da…` trace; re-extraction with distinct names
   (rows 20–24) reproduces every recorded number byte-identically. **The
   suspected HO-020 packaging defect does not exist**; the hashes-notes
   verification claim is true.

**Known count drifts — resolved against re-derived counts:**

- HO-016: 73 (CODER_DONE, DEC-050) → 86 (RW-1 convergence, `7f9162b`) → 87
  (final convergence `779ad3d`; audit R-1 caught the stale manifest prose) →
  **88** today. Manifest now says 88 in all three places (lines 9, 47, 135);
  approval says 88; fresh gate says 88. Closed. (The brief's "82" belongs to
  HO-017's drift, below.)
- HO-017: coder's stored artifact said **82**; four files tracked after the
  last hash regeneration; gate re-converged at **86** at sign-off (approval
  §4.5 discloses this; "no claim depends on the count"). Fresh gate: 86 ✓.
- HO-020: **88** after the hash-composition correction; fresh gate 88 ✓;
  approval 88 ✓; 68/68 hashes ✓.
- The hashes-notes "exactly" wording (HO-020) was scoped at sign-off (approval
  C-1): the **full pinned trace** reproduces `per-position-p1024.txt`
  byte-identically (auditor row 27 confirms); the rows-extract differs only in
  4 span/floor-derived lines by ≤0.2 % (row 26; QAQC Finding 1). Closed.

---

## 1. Answers to the eight questions

| # | Question | Answer | Evidence | Confidence |
|---|---|---|---|---|
| 1 | **The support claim** | **Correctly scoped and evidenced; architect-signed; owner acceptance NOT recorded — a real gap (F-1).** The claim is a *correctness* claim: 0/48 mismatches (3 prompts × 16 greedy tokens, engine == Q4_K oracle == exact-f32 oracle), plus 512-token parity (280==280, 513 positions, max abs diff 0). The flip is proven both directions, including a **live no-engine build** of the reviewed tree (RW-1 Option A; gfx906 config disclosed). The 4096 boundary is explicitly **not live-tested** in three records. OT-STRATA-001 §7 accepts only the *build/support portion* and the *qwen35moe baseline* (both 2026-11-16, before S5); its decision 4 (DeepSeek pack) is still OPEN. Plan 13 S7 requires "owner accepts" — unmet for DeepSeek. | `HO-STRATA-016/artifacts/token_parity.txt` (0/48 table); `flip.txt` (`--families` lists deepseek; run without `--parity-run`, exit 0); `flip-no-engine.txt` (3c2f89555, named refusal); `verdict_check.py` 34/34 (row 13); `HO-STRATA-021/artifacts/parity-512.txt`; `HO-STRATA-019-APPROVAL.md:40` (C-1 "no boundary-accept run at exactly 4096"); `HO-STRATA-021-APPROVAL.md:52` ("not a live 4096-token parity run"); `HO-STRATA-017/manifest.md:35-38` ("4095 NOT measured… 4096+1 was never run"); `OT-STRATA-001.md:92-93,131`; `13-family-support-test-plan.md:135-138` (S7) | High |
| 2 | **Evidence integrity** | **All five signed bundles verify.** Strict gates PASS at exactly the approval counts (88/86/71/88/79); `sha256sum -c` all OK (51/72/57/68/66); stored gate outputs are byte-identical fixed points; `verdict_check` 34/34; every external pin re-hashed intact (12 dumps, 499 MB p1024 trace, three gz traces, both binaries, 65.5 GB f32 pack). All known count drifts are disclosed and closed (§0). One citation defect found: the cleanup record points at `HO-STRATA-017/artifacts/build-noengine.txt`, which does not exist — the file is in **HO-016** (F-3). No other citation to a missing/changed file found. | Rows 3–14, 20–30, 35; `REPO_CLEANUP_2026-12-11.md:52-54` vs `ls workflow/evidence/HO-STRATA-017/artifacts/build-noengine.txt` → "No such file or directory"; `HO-STRATA-016/artifacts/build-noengine.txt` exists | High |
| 3 | **Memory safety** | **Both fixes correct, complete and tested; one known coupling carried (F-4).** HO-019: guard at `ds_engine.cu:701-720` refuses `max_new > ctx \|\| n_prompt > ctx − max_new` (ctx = min(--max-context, 4096)) **before** `load_model()`/allocation, exit 2, named message; 5/5 cases incl. the `max_new > ctx` branch; positive control reproduces signed S5 P1. HO-021: `scores[256]` absent (grep exit 1); dynamic shared `4·n_kv ≤ 16384 B < 48 KB` default at the single launch site; 512 parity + r1==r2 determinism; 0/48 and Qwen regression kept. **Sweep:** the only remaining fixed-size array in the attention path is `red[256]` (`ds_kernels.cu:56`) — per-*thread*, not per-position; safe because the launch fixes `blockDim.x = 256` (`ds_engine.cu:398`), but the coupling is enforced only by comments (S21 C-2, carried to HO-022). `idx_h[6]`/`w_h[6]` (`ds_engine.cu:480-481`) are top-6 routing constants, not context-indexed. No other fixed-size array indexed by context found in `src/deepseek/`. | Rows 17–19; `HO-STRATA-019/artifacts/fit-guard-summary.txt` (5/5, exit 2, <5000 ms, no "after model load"); `HO-STRATA-021/artifacts/ac2-buffer.txt`, `parity-512.txt`; `ds_kernels.cu:51-56,70,92,102,110`; `ds_engine.cu:394-398`; `HO-STRATA-021-APPROVAL.md:39-48` (C-2) | High (static sweep + recorded tests; no new GPU run) |
| 4 | **The baseline** | **Reproducible and honestly scoped.** Decode re-derived by hand from `runs.tsv`: 0.882/0.893/0.884 → median **0.88 tok/s**; prompt slope 1536/5180.727 = 0.296 → **0.30 tok/s**; `VmHWM` 10,862,572 kB = **10.36 GiB**, Swaps 0. GTT peak polled **15,182 MB** over 155 samples (0.50 s mean gap) — "**order 15 GB**" is sound, sampling-limited wording, not a precise peak claim. dmesg: **no new kernel lines** across the window; pre-existing Nov 24 page-fault lines disclosed as pre-session. Method: external differential (wall(B)−wall(A), `perf_counter`), `time -v` cross-check; `perf` denied (`paranoid=4`) verbatim in HO-020 with the §6-authorized fallback instruments. 4095 arm not measured — stated with reason (time-box; ~75 min/run); no rate behaviour beyond 2048 claimed; one profile per claim, no transfer. | Row 36; `HO-STRATA-017/artifacts/ac3-decode.txt`, `ac5-rss.txt`, `amd-smi-gtt-envelope.txt`, `gtt-poll.tsv`, `dmesg-health.txt`; `manifest.md:35-38,69-72,87-110`; `HO-STRATA-017-APPROVAL.md:18-20,42-45,55-56`; `HO-STRATA-020/artifacts/perf-denied.txt` | High |
| 5 | **The performance diagnosis** | **Supported — every headline number re-derived byte-identically from the committed bundle.** 87.0 % GPU busy, zero overlap (sum = union = 20.770 s of 23.882 s); `k_f32_matvec` 52.6 % of wall (14,905 launches); dequant 33.1 %; LM head 146.8 + 345.8 = 492.6 ms of 1.135 s/token = **43.4 %**; attention serial (`<<<1,16>>>`, 1 wavefront), 54.6 % of the 1024-token wall; **knee n_kv ≈ 497**, 26.17 → 66.87 µs/element, 2.56× step; `call_site_budget` **20 OK / 0 BAD**. Recommendations are bounded and claim-free: all gains marked ⟶projected, hard ceiling ≤1.15× from the measured 13 % idle, floor 1.49×, parity risks stated, six refuted hypotheses kept. **Caveat (F-6):** the profile is pinned to the **pre-HO-021 engine** (`20bd0c5b1`, binary `3a763ad6…`); on the current engine (`23b4ba47b`) attention is block-per-head parallel, so the attention share/knee must be re-measured before HO-022 banks the 54.6 % figure. The rows-extract vs full-trace ≤0.2 % span/floor difference is disclosed and was closed at sign-off (C-1); the auditor confirmed the full-trace derivation is byte-identical. | Rows 20–28; `artifacts/rocprof-summary.txt`, `call-site-budget.txt`, `per-position-p1024.txt`, `kernel-stats-p1024.txt`, `hypotheses.md:13,137-144,313-321`; `HO-STRATA-020-APPROVAL.md:27-39,50-62`; QAQC report AC-3/AC-4 and Finding 3 | High |
| 6 | **Plan vs execution** | **S0–S6 complete for DeepSeek; S7 partial (owner acceptance unmet, F-1).** S0 oracle (HO-010, signed/merged #22), S0b OLMoE oracle (HO-011, #23, DEC-032 fail-closed tokenizer amendment), S1–S3 (HO-012, #24, DEC-037), S4 split S4a/S4b (HO-014 #29 / HO-015, DEC-043 dedicated path after T1/T2; DEC-044 arithmetic-exact reference; DEC-046 teacher-forced), S5 (HO-016 #32, RW-1 closed, DEC-047/048), S6 (HO-017 #34), plus post-plan fixes HO-019 #36 / HO-021 #39 and diagnosis HO-020 #41. **Deviations recorded:** DEC-002/021 (Route 2 instead of Route 3; the M0–M2 capability-abstraction program of `00-context-brief.md` §4 / Route 3's P2 is **not executed** — deferred with five triggers), DEC-029/031 (Mixtral out; three-model set owner-fixed), DEC-032, DEC-043. **Unmet:** M0–M2 capability abstraction (Route 3, deferred by decision); **OLMoE** (HO-018 held — needs owner scope; DEC-032 two gaps; no handoff file exists, consistent with the hold recorded in HO-016/017/019/020/021); **`qwen4exp` unmeasured** (plan §5 states it explicitly; HO-017 manifest lists it under "Not tested"); **owner acceptance** (F-1). | `13-family-support-test-plan.md:84-158`; `STATUS.md` rows; DEC-002/021/029/031/032/043/044/046/047/048; `HO-STRATA-016.md:248` (OLMoE held); `HO-STRATA-017/manifest.md:108-109` | High |
| 7 | **Process integrity** | **The gates worked; the failures are disclosed, not hidden.** Seats: DEC-049 (disclosed qwen3.8 substitution, closure step), DEC-050 (owner chose **wait**, no silent QAQC substitution — the support claim was explicitly not in force while parked), DEC-052 (five-role re-seat, WAIVER-001 retired, live probes + policy PASS), DEC-054 (execution seats to alibaba-token-plan; Kimi denial live-verified; judgment seats kept independent), DEC-056 (auditor qwen4, vendor caveat disclosed). Policy re-run PASS (row 31). DEC-053: QAQC hit its 50-step cap; the architect transcribed the report **with provenance**, raw outputs preserved in-bundle (`artifacts/qaqc-review.txt`, hash-verified); the audit then **corrected QAQC ruling #3** and failed AC-6 → RW-1 → PASS: the review chain caught a real overstatement. Step caps adopted afterwards (coder-primary 120, qaqc 80, auditor 100 — verified in `.opencode/agents/*.md`) plus the write-report-early rule. DEC-055: the F-1 evidence-script defect (writing into a committed bundle) is recorded; staging rule binds from HO-022. Count drifts disclosed and closed (§0). **Defects carried:** board staleness (F-2); DEC-051 exists only on the parked `workflow/handoff-only` branch and the stale "free endpoint" claim persists in `14-local-agent-seats.md:8,160` on that branch — `d0909aa` corrected DECISIONS.md/EXECUTION_MODES.md but **not** the seats doc (F-5). Both unmerged branches exist and are far behind main (330/398 files diff); DEC-052 forbids merging `handoff-only` as-is. | DEC-049/050/052/053/054/055/056; `HO-STRATA-016-APPROVAL.md` §3 (process, caps); `.opencode/agents/{coder-primary,qaqc,auditor}.md:4`; `git show workflow/handoff-only:planning/strata-engine/14-local-agent-seats.md` lines 8, 160; `git show d0909aa --stat`; `git diff main workflow/handoff-only --stat` (330 files), `git diff main docs/session-handoff-2026-11-23 --stat` (398 files); `REPO_CLEANUP_2026-12-11.md:30-35` | High |
| 8 | **Repo hygiene** | **The cleanup record is accurate in substance; one citation error (F-3).** Verified: workflow `.git` 30 M, evidence 33 M untouched, local branches 3 at cleanup (+1 auditor branch created for this audit = 4 now), only `origin/main` remote; Strata `.git` 118 M, branches `main` + `strata-021-attn-scores` @ `23b4ba47b`, `build-hip` 147 M (`d58ee239…` ✓) and `build-deepseek` 151 M (`32ca569e…` ✓) kept; `build-noengine` pruned. **Nothing pruned that the evidence needs:** the no-engine binary is regenerable — exact configure/build commands in `HO-STRATA-016/artifacts/build-noengine.txt`, binary digest `27d8b3a7…` pinned in hashes-notes, and all four full build logs still in `/tmp`. Cited ancestor SHAs (`3c2f89555`, `20bd0c5b1`) resolve (pin checks, rows 3–7). External inputs intact and digest-verified: 65.5 GB f32 pack (`8cd778a7…` ✓), 12 dumps (78.6 MB apparent = "78 MB" ✓, all digests ✓), 499 MB p1024 trace ✓. The citation error: §2 calls build-noengine "a build output of **S6**" regenerable from "**HO-STRATA-017**/artifacts/build-noengine.txt" — it is the **S5/RW-1 (HO-016)** no-engine build and the file is in HO-016. | Rows 15–16, 28–30, 32–34; `REPO_CLEANUP_2026-12-11.md` §1–§5; `HO-STRATA-016/hashes-notes.txt` (no-engine digests, dump table); `du -sb --apparent-size /tmp/opencode/HO-STRATA-016-dumps/` = 78,643,200 | High |

---

## 2. Findings

No Blockers. One Major, five Minor. Signed PASS verdicts are not reopened;
findings are carried with evidence per OT-STRATA-002 §2.

| # | Severity | Finding | Evidence | Required action | Owner |
|---|---|---|---|---|---|
| F-1 | **Major** | **The DeepSeek support claim has no recorded owner acceptance.** Plan 13 S7 gates on "architect signs; **owner accepts**". OT-STRATA-001 §7 records acceptance only of the build/support portion and the qwen35moe baseline (2026-11-16, pre-S5); its decision 4 (DeepSeek pack choice) is still OPEN. HO-016 is architect-signed (2026-11-29) and fully evidenced, but the owner-acceptance step of the plan and of the OT contract (§11) is unmet. The claim must not be presented as owner-accepted until recorded. | `13-family-support-test-plan.md:135-138`; `OT-STRATA-001.md:92-93` (acceptance table), `:131` (decision 4 OPEN); `HO-STRATA-016-APPROVAL.md` (SIGNED, no owner signature); `HANDOFF_CONTRACT.md` §11 | The owner accepts or rejects the DeepSeek-MoE-16B correctness claim (scoped: gfx1150, Q4_K_M `f00ecd83…`, greedy, 0/48 at 16 tokens + 512 parity, 4096 boundary not live-tested); the auditor records it in OT-STRATA-001/OT-STRATA-002. No code rework needed. | **Owner** (auditor records) |
| F-2 | Minor | **STATUS board staleness.** The prose block is dated 2026-11-25 and contradicts the rows ("the model still does not run", "support flag stays false until S5" — while HO-016/017 rows say DONE/SIGNED). Stale next-actions/blockers: HO-001 "merge per DEC-015" (merged long ago: `fe54d79`/`a18f12f`, PR #15); HO-014 "next: HO-015"; HO-015 "merge via merge/* PR; next: HO-016"; HO-016 "next: write S6"; HO-021 blocker "S20 review/sign pending" (S20 signed 2026-12-11). | `STATUS.md:32-51` (prose), `:10,24,28,29,30` (rows); `git log --oneline main \| grep strata-001` → `a18f12f Merge pull request #15` | Architect refreshes the prose block and the stale next-action/blocker cells; add the OT-002 outcome row when accepted. | Architect |
| F-3 | Minor | **Cleanup record citation error.** `REPO_CLEANUP_2026-12-11.md` §2: build-noengine described as "a build output of **S6**, regenerable from **HO-STRATA-017**/artifacts/build-noengine.txt". The file does not exist in HO-017 (`ls` → No such file or directory); it is `HO-STRATA-016/artifacts/build-noengine.txt`, the **S5/RW-1** no-engine build. Regenerability itself is intact (commands, digest `27d8b3a7…`, `/tmp` logs all present). | `REPO_CLEANUP_2026-12-11.md:52-54`; `ls workflow/evidence/HO-STRATA-017/artifacts/build-noengine.txt` (exit 2); `HO-STRATA-016/artifacts/build-noengine.txt:1-8`; `HO-STRATA-016/hashes-notes.txt` (no-engine rows) | Architect corrects the cleanup record's bundle/stage citation (a docs correction in the architect's remediation response, not a bundle change). | Architect |
| F-4 | Minor | **`red[256]` ↔ `blockDim.x` coupling (known S21 C-2, carried).** `k_mha_decode` stages per-thread maxima in `__shared__ float red[256]`; safety depends on the launch site fixing 256 threads. Correct today (single launch site, `<<<n_head, 256, 4·n_kv>>>`), but enforced only by comments — a future launch-config change would silently overflow. Not a current defect; already carried into HO-022 by the approval. | `ds_kernels.cu:51-56,79` (`red[tid]`); `ds_engine.cu:396-398`; `HO-STRATA-021-APPROVAL.md:47-48` (C-2) | HO-022 (which reworks this kernel) adds a compile-time/static assertion or sizes `red[]` dynamically with the block; keep the C-2 carry visible in the HO-022 handoff. | Architect → coder (HO-022) |
| F-5 | Minor | **DEC-051 is branch-only; the stale "free endpoint" claim survives on the parked branch.** `main`'s DECISIONS.md jumps DEC-050 → DEC-052 while DEC-052 cites DEC-051, which exists only on `workflow/handoff-only`. On that branch, `14-local-agent-seats.md:8` still says the architect "is currently running `opencode/deepseek-v4.1-flash-free`" and `:160` lists the auditor on a "free endpoint"; commit `d0909aa` corrected DECISIONS.md and EXECUTION_MODES.md but **not** the seats doc. DEC-052 forbids merging the branch as-is (it archives the active agents). Merging without fixes would land a stale claim and archived agents on main. | `grep -n DEC-051 workflow/DECISIONS.md` (only references at :1364,:1386); `git show workflow/handoff-only:planning/strata-engine/14-local-agent-seats.md` lines 8, 160; `git show d0909aa --stat` (2 files, not the seats doc); DEC-052 §Consequences | Owner decides the branch's fate (§4). If merged: land DEC-051 into main's DECISIONS.md, correct the seats doc's session-model claim, and do not overwrite the active agent files. | Owner (decision) / Architect (execution) |
| F-6 | Minor | **The diagnosis of record is one engine generation old (disclosed, but the re-measurement duty should be explicit).** HO-020 profiled `20bd0c5b1` (engine `3a763ad6…`, pre-HO-021). Its "attention is serial… 54.6 % at 1024" figures describe the old `<<<1,16>>>` kernel; the current engine `23b4ba47b` runs block-per-head with parallel P1/P3/P4 (P2 still serial). The pins and QAQC Finding 3 disclose the tree movement, and one-profile-per-claim holds — but HO-022's acceptance frame cites the S6 baseline and the diagnosis's attention curve without an explicit "re-measure attention on `23b4ba47b`" requirement. | `HO-STRATA-020.md:12,79,89` (read-only `20bd0c5b1`); `hashes-notes.txt` (engine `3a763ad6…`); `HO-STRATA-020-qaqc.md` Finding 3; `ds_kernels.cu:30-52` (new design); `HO-STRATA-020-APPROVAL.md:37-39` (fix measured against S6) | The HO-022 handoff states that attention shares/knee are re-measured on `23b4ba47b` before any gain is claimed against them; the S6 comparison is re-baselined or explicitly labelled cross-generation. | Architect (HO-022 handoff) |

**Observations (not defects):**

- O-1: OT-STRATA-002's repo pin (`main` @ `080b4f2`) is two merges behind the
  audited main (`03a3208`: cleanup + OT handoff, then DEC-056 on the auditor
  branch). Expected movement after the handoff was written; the audit ran at
  `f135bc3` with a clean tree.
- O-2: the support flip's negative direction was captured on a **gfx906**
  no-engine configuration (disclosed in approval §3 and `flip-no-engine.txt`).
  The claim is compile-time honesty ("a build without the engine refuses by
  name"), not a gfx906 runtime claim — properly scoped.
- O-3: the rows-extract vs full-trace ≤0.2 % span/floor difference in
  `per-position-p1024.txt` is disclosed (QAQC F-1; hashes-notes scoped at
  sign-off, C-1). The auditor confirmed the full pinned trace reproduces the
  artifact byte-identically (row 27).
- O-4: the dumps' `du -sh` (76 M disk) vs the record's "78 MB" is apparent-size
  vs disk-usage rounding: `du -sb --apparent-size` = 78,643,200 B ✓.
- O-5: the auditor's own two staging errors (§0) are disclosed; neither
  reflects a bundle defect. The brief's "HO-016 82→86→88" conflates HO-017's
  82 with HO-016's chain; the verified HO-016 chain is 73→86→87→88, all
  disclosed, all closed.

---

## 3. Claims status

| Claim | State | Evidence | Scope |
|---|---|---|---|
| "DeepSeek-MoE-16B is supported" (**correctness**, not performance) | **Evidenced, architect-signed (2026-11-29), merged #32; owner acceptance PENDING (F-1)** | 0/48 token gate (`token_parity.txt`), KL ceiling (max step 5.99e-06 ≤ 1e-2), flip both ways (`flip.txt`, `flip-no-engine.txt`), `verdict_check` 34/34, bundle 88/0 | gfx1150 / Radeon 890M, Q4_K_M `f00ecd83…`, greedy, 3×16 tokens; +512-token parity (HO-021). **4096 boundary not live-tested** (stated in HO-017/019/021 records). No transfer to other quants/hardware. |
| 512-token parity after the attention fix | Signed (HO-021, 2026-12-09), merged #39; re-verified | `parity-512.txt`: oracle 280 == engine 280, 513 positions max abs diff 0, r1==r2; 0/48 kept; Qwen identical | Same profile; bit-identical to old kernel **where the old kernel was defined** (n_kv ≤ 256), safe above (C-3) |
| Context fit guard (refuse > 4096 before allocation) | Signed (HO-019, 2026-12-03), merged #36; re-verified | 5/5 guard cases; code at `ds_engine.cu:701-720`; 0/48 + Qwen regression kept | Guard, not a feature; does not lift the 4096 clamp; boundary-accept at exactly 4096 not run (C-1) |
| S6 baseline: 0.88 tok/s decode, 0.30 tok/s prompt, GTT order 15 GB, VmHWM 10.36 GiB | Signed (HO-017, 2026-11-30), merged #34; **re-derived by hand** | `runs.tsv` arithmetic (row 36); `ac3-decode.txt`, `ac5-rss.txt`, `gtt-poll.tsv` (peak 15,182 MB, 155 samples), `dmesg-health.txt` (no new lines) | Profile P-DS, engine `3c2f89555` (pre-019/021); 512/2048 prompt arms only; 4095 not measured; baseline of record, **not a target or guarantee** |
| Diagnosis: GPU-bound 87.0 %, `k_f32_matvec` 52.6 %, LM head 43.4 %/token, attention serial, knee 497 | Signed (HO-020, 2026-12-11), merged #41; **re-derived byte-identically** | Rows 23–27; `rocprof-summary.txt`, `call-site-budget.txt` (20 OK/0 BAD), `per-position-p1024.txt` | Profile P-DS-HO20 on **pre-021 engine** `20bd0c5b1`; ≤1024 positions traced; 2048 figure labelled a model; attention figures need re-measurement on `23b4ba47b` (F-6) |
| Recommended fix gains (≤1.15× residency; 1.49× floor, 2–3× fused) | **Projections, not claims** — correctly marked ⟶projected | `hypotheses.md:13,137-144,313-321`; no measured speedup anywhere | HO-022 must measure against S6 + 0/48 gate; no performance claim is in force |
| Qwen3.6-35B-A3B baseline (32 deterministic tokens, ~19.5–20 tok/s) | Signed (HO-007), **owner-accepted 2026-11-16** (OT-001 §7); regression bit-identical in 016/017/019/021 | `OT-STRATA-001.md:93`; `HO-STRATA-007/artifacts/generated-token-ids.txt` (hash-pinned, re-verified in every bundle) | gfx1150, UD-Q4_K_XL pack; the ~20× DeepSeek ratio is quoted from these signed baselines, not re-measured |
| `qwen4exp` "supported" | Compile-time listing only; **unmeasured — stated** | Plan §5 ("supported, unmeasured fourth point"); HO-017 manifest "Not tested: … qwen4exp" | No runtime claim made; downloading/measuring is owner scope |
| OLMoE | **No support claim; held** (HO-018 not written) | HO-016/017/019/020/021 follow-up tables ("held, needs owner scope"); DEC-032 (tokenizer + family path: two gaps) | S0b oracle exists (HO-011 signed); engine path not started |

---

## 4. What the owner must decide

1. **Accept or reject the DeepSeek-MoE-16B support claim** (F-1) — the
   correctness claim as scoped in §3. Record it in OT-STRATA-001/OT-STRATA-002;
   this closes plan S7. Recommendation: **accept** — the evidence chain
   re-verifies end-to-end and the boundary limits are honestly stated.
2. **`workflow/handoff-only` branch** (F-5): merge-with-fixes (land DEC-051,
   correct `14-local-agent-seats.md`, keep active agents), archive, or delete.
   DEC-052 forbids merging as-is. Recommendation: **archive** (or merge only
   the DEC-051 record + corrected seats doc); the fallback mode is superseded
   by DEC-052/055.
3. **`docs/session-handoff-2026-11-23` branch**: merge as history, archive, or
   delete. Recommendation: **archive** — current STATUS.md supersedes it.
4. **The 65.5 GB `/tmp/opencode/deepseek-moe-16b-f32.gguf` pack**: keep, or
   delete and regenerate when parity work resumes. Digest verified intact
   (`8cd778a7…`). Recommendation: **keep until HO-022's parity gate is
   signed** (regeneration is expensive; /tmp is volatile — if kept, consider
   a durable location).
5. **The performance target for HO-022**: the baseline is 0.88/0.30 tok/s
   (~20× below Qwen3.6 on the same host); projections are ≤1.15× (residency)
   then 1.49× floor / 2–3× plausible (fused decode). What decode/prompt rate
   is acceptable, and is the parity risk of the fused kernel worth it?
6. **OLMoE (HO-018)**: open with owner scope (tokenizer pre-tokenizer + family
   path, DEC-032) or keep held. `qwen4exp` measurement is the same kind of
   decision (cheap, no engine work).

The architect responds to every Blocker/Major with a remediation plan
(OT-STRATA-002 §7.3); F-1's remediation is the owner decision itself, recorded
by the auditor. F-2/F-3 are architect docs corrections; F-4/F-6 bind the
HO-022 handoff; F-5 follows decision 2.

## 5. What was not verified

- **No new GPU runs.** The audit re-verified stored raw evidence and
  re-derived every derived number with the committed scripts; it did not
  re-run the engine. Specifically not re-run live: the 0/48 token gate from
  scratch (re-checked via `verdict_check.py` 34/34 over the hash-verified raw
  run files), the 512-token parity, the guard cases, the S6 timing arms.
- **A full 4096-token parity/prefill run** — never performed by anyone
  (hours at the measured prompt rate); the boundary rests on the clamp +
  guard inequality + the 512 live run, and is **stated as not live-tested**
  in the signed records. This audit does not upgrade that.
- **The 65.5 GB f32 pack regeneration** and the **no-engine rebuild** — not
  re-built; inputs/commands/digests verified intact instead (rows 29–30, 34).
- **OLMoE and `qwen4exp` runs** — held/unmeasured by decision; nothing to
  verify.
- **HO-022** — not written; its acceptance frame is reviewed only as a
  recommendation (F-6).
- **GitHub-side PR state** — merge commits verified in local git history
  (#15/#22/#23/#24/#29/#32/#34/#36/#39/#41); the remote PR pages were not
  fetched.
- **Live model-catalogue availability** — seats verified via
  `check_model_policy.py --strict` and the DEC records, not a live one-call
  probe (DEC-052/054/056 record the probes at their dates).
- **The full 499 MB p1024 trace was digest-verified and re-derived
  byte-identically (row 27)** — listed here only to note it lives in `/tmp`
  (volatile); its committed extracts + digest pin are the durable record.

## 6. Signatures

| Role | Name / model | Date (UTC) | Decision |
|---|---|---|---|
| Auditor | `auditor` · `alibaba-token-plan/qwen4-max` (qwen4) | 2026-12-11 | **PASS WITH CONDITIONS** — report issued; owner decisions §4; architect remediation requested for F-1…F-6 |
| Architect (response) | | | pending |
| Owner (acceptance) | | | pending — record in OT-STRATA-002 §9 |

*This report is the only artifact the auditor wrote. No code, test, doc,
config, STATUS, DECISIONS, handoff, or bundle file was modified. All
re-derivation outputs are staged under `/tmp/opencode/audit-020/`,
`/tmp/opencode/audit-sha-*.txt`, `/tmp/opencode/audit-f32-pack.sha`.*