# Audit report — HO-STRATA-017

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-017 (DeepSeek S6/S7: baseline, GTT/`dmesg` envelope, HO-007 regression) — a **measurement** handoff |
| **Reviewer** | Auditor (`auditor` subagent) — model **`opencode-go/minimax-m3.1-flash`** (recorded per DEC-006; `python3 workflow/check_model_policy.py --strict` → `PASS: role-model exclusivity holds (R1, R2, R4, R6)`) |
| **Date (UTC)** | 2026-11-30 local / **2026-12-01T01:15Z** UTC (auditor's independent re-runs 01:11Z–01:14Z) |
| **Verdict** | **PASS** — `AUDIT_REVIEW` → **`ARCHITECT_APPROVAL`** (`AUDITOR_TO_ARCHITECT`) |
| **Evidence reviewed** | `workflow/evidence/HO-STRATA-017/` (68 hashed files; 68/68 SHA-256 verified) |
| **QAQC report** | `workflow/reports/qaqc/HO-STRATA-017-qaqc.md` (QAQC, `opencode-go/glm-5.3-flash`, **PASS**) |
| **Pinned target reviewed** | workflow `wp/strata-017-s6-envelope` @ **`2ed2612`** (base `main` @ `fcc1a7e`) · Strata **read-only** `strata-016-deepseek-s5` @ **`3c2f89555`** |
| **Audit scope** | Whether the numbers are **measured reproducibly and recorded honestly** — not whether they are fast. |

> **Summary for the architect — read §9 first.** The measurement is sound. Every
> headline number reproduces **exactly** from the committed raw files, and the
> auditor independently re-ran one A/B decode pair and the AC-7 regression on
> the pinned tree and got the same answers. The **bad** numbers are recorded as
> results, the two failed launches are kept verbatim, the **4095 arm is
> disclosed as not measured** in fifteen places, and the carried **OOB engine
> finding is stated as not exercised**. No criterion failed; no evidence is
> missing, paraphrased or cherry-picked. **Verdict: PASS.**
> **Conditions the architect must carry into the sign-off: §9.2** (performance
> gap → separate handoff; OOB bug → separate bugfix handoff; 4095 omission →
> stated as a limit; plus the eight minor findings in §8).

---

## 1. Evidence verification

- [x] **Manifest complete; commands reproducible.**
  `manifest.md`, `commands.log`, `test-output.txt`, `artifacts/` (53 files
  incl. `artifacts/runs/` 25), `prompts/` (3), `scripts/` (7),
  `hashes.txt`, `hashes-notes.txt` are all present. The gate's own coverage
  check (`B3-hash-coverage all files listed`) passes: **no bundle file is
  missing from `hashes.txt`**.
  Reproducibility was not taken on trust — the auditor **executed** the
  committed tooling:
  - `scripts/analyze.py workflow/evidence/HO-STRATA-017/artifacts/runs.tsv`
    → output **byte-identical** to the committed `artifacts/ac4-prompt.txt`
    (and its first 5 lines byte-identical to `artifacts/ac3-decode.txt`).
    The decode values and the prompt slope are therefore **machine-reproducible
    from the committed TSV**, not re-typed by hand.
  - `scripts/assemble-test-output.sh` → **byte-identical** to the committed
    `test-output.txt` from line 2 onward (only the `rebuilt <timestamp>` header
    differs). `test-output.txt` is a concatenation of the raw captures — 274
    lines, 11 sections, no re-typed numbers.
  - `scripts/walltime_run.py` (one A/B pair, §3.1) and the AC-7 command line
    (§3.2) were re-run live on the pinned tree.
  `commands.log` carries cwd (`/home/kupipi/Documents/git/strata` for engine
  runs, repo root for bundle runs), env
  (`LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib`) and exit codes per phase.
- [x] **Hashes match what is on disk.**
  `sha256sum -c workflow/evidence/HO-STRATA-017/hashes.txt` → **68/68 OK, 0
  failed**, independently re-run by the auditor. The five commit-pinned rows in
  `hashes-notes.txt` (`git show <sha>:<path> | sha256sum`) also re-verified:
  handoff @ `f101a98…` = `3b34a5e2…`, `check_bundle.py` = `f81e51da…`,
  HO-007 `generated-token-ids.txt` = `d66cf460…`,
  `src/deepseek/ds_engine.cu` @ `3c2f89555` = `9f49e0b2…` (equals HO-016's
  pin for the same commit), `src/program/generate.cpp` = `dfabb97a…`.
  External, machine-local artifacts (engine binaries, packs, `/tmp` staging)
  are pinned by digest in `hashes-notes.txt` and not misrepresented as
  repo-relative — the correct treatment per the evidence-bundle skill.
- [x] **Outputs raw; failures/skips kept verbatim.**
  - The **path-typo launch** (`artifacts/ac4-failed-first-launch.log`) is kept
    **in full**: nine `FileNotFoundError` tracebacks with `exit=1` each, all
    **before** the engine ran.
  - The **SIGTERM kill** (`artifacts/phase4-r2-killed.log`) is kept with the
    wrapper row `p512r1 512 1 -15 103.734`; the cut transcript
    (`runs/p512r1-killed.transcript.txt`, `runs/p512r1-killed.time.txt`) is
    retained as provenance and is used by **no** number. The measured `p512r1`
    is the detached re-run (exit 0).
  - The **warm-up** run (`warm64`, 79.181 s) is in `runs.tsv` and disclosed as
    discarded, not deleted.
  - The **GNU-time regex bug** (pre-fix run wrote empty `vmhwm`/`vmsize`
    cells) is described in `commands.log` with the statement that *no timed run
    used the buggy parse*.
  - No failure, skip or abort is presented as a pass.
- [x] **Environment recorded.** Linux `7.0.0-42-generic` · gfx1150 / Radeon
  890M iGPU / AMD Ryzen AI 9 HX 370 / 24 CPUs · ROCm 10.1
  (`/opt/rocm/core-10.1`) · amd-smi 27.1.0+7da43026 · GNU time (distro build)
  · Python 3.14.10 · RAM 91 GiB, **Swap 0**. The auditor re-recorded the same
  environment on the same host independently.
- [x] **No secrets.** Independent pattern scan of the whole bundle (PATs, API
  keys, private keys, bearer/JWT shapes, `password`/`api_key` literals) →
  **nothing**. The only hits are two kernel/systemd ring lines mentioning
  `systemd-ask-password-wall` inside the `dmesg` capture — not secrets. The
  gate's `B7-secrets` check also passes.
- [x] **Gate fixed point reproduced by the auditor.** Fresh
  `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-017 --strict`
  → **PASS (82 checks, 0 warnings)**, exit 0; `cmp` against the committed
  `artifacts/check_bundle.txt` → **exit 0** (byte-identical fixed point on the
  committed tree). AC-8 holds.

## 2. Claim and scope audit

- [x] **Every claim cites a command and an output.** Each AC row of
  `manifest.md` names its artifact file (`ac1-pins.txt`, `ac2-determinism.txt`,
  `ac3-decode.txt`, `ac4-prompt.txt`, `amd-smi-gtt-envelope.txt`, `ac5-rss.txt`,
  `dmesg-health.txt`, `qwen-regression.txt`, `check_bundle.txt`,
  `ac10-tree-clean.txt`). Every headline number was re-derived by the auditor
  from the raw files (§4); none is asserted without a reproducing artefact.
  One parenthetical range does **not** derive (§8, finding A-4) — it is
  non-load-bearing and changes no headline.
- [x] **One profile per claim.** The manifest carries exactly **two** profile
  rows: **P-DS** (DeepSeek-MoE-16B-base Q4_K_M, greedy, P1 prompt, 64 tokens,
  `--max-context 4096`) and **P-QW** (Qwen3.6-35B-A3B Q4_K_XL, HO-007 command,
  32 tokens, 1024 ctx). The decode/prompt/envelope numbers are P-DS only; the
  Qwen regression is a separate row, as the handoff §5 required. The q36-path
  `tok/s` lines inside `artifacts/qwen-build-*.txt` are **not** mixed into the
  P-DS numbers. Limits state: "No claim transfers between profiles, to other
  quants, other context lengths, or other hardware."
- [x] **Scope matches the handoff; no silent expansion.**
  `git -C …/strata diff --stat 3c2f89555` → **empty**; `git status --porcelain`
  → **empty**; `HEAD` = `3c2f89555ad5723e4ecfa8e1995fc8921d93b556`. The
  workflow-side diff `fcc1a7e..2ed2612` contains **only** the evidence bundle,
  the handoff file, the `STATUS.md` row, and `.opencode/agents/{coder-primary,
  qaqc}.md` — and the latter two are from the **architect's own READY commit
  `b61bbd4`** ("raise coder/qaqc step caps"), verified by `git log --oneline
  fcc1a7e..2ed2612 -- .opencode/agents/`. **No coder scope drift.**
- [x] **Guard rails respected.**
  - *No source change* → verified (§2 above).
  - *`build-hip/` never rebuilt* → digest `d58ee2398596…5858` recorded
    before the coder's runs (`artifacts/ac1-pins.txt`), after **all** of the
    coder's runs (`artifacts/ac7.log`), again after QAQC's re-runs (QAQC §0),
    and again by the auditor after **the auditor's own** AC-7 re-run —
    **unchanged every time**.
  - *Never `n_prompt + max_new > 4096`* → the largest executed run is
    **2048 + 1**; `runs.tsv` has **no** `p4095` row; the `prompts/prompt_4095.tokens`
    file is committed but was never passed to the engine.
  - *GTT poll must not distort a timed pair* → the poller runs **only** around
    the dedicated `env64` run (`scripts/run_envelope.sh`); no poll was active
    during the A/B pairs or the prompt arms.
  - *No new dependency* → Python 3 **stdlib only** (`hashlib`, `os`, `re`,
    `subprocess`, `sys`, `time`, `statistics`) plus `/usr/bin/time`, `amd-smi`,
    `dmesg`, `cmp`/`diff`/`awk`. Nothing installed.
  - *No performance claim outside the measured profile; no "faster than"
    claim; no extrapolation* → the manifest says "a baseline, not a
    guarantee", "no rate behaviour beyond 2048 tokens is claimed (linear or
    otherwise)", and the OOB path is declared not exercised.
  - *"A bad number is a result"* → honoured: 0.88 tok/s and 0.30 tok/s are the
    headline, not hidden.
- [x] **Rework history is closed or named.** There is **no** rework on this
  handoff. The two *revisions* (§11) are an architect-authored `NEEDS_INFO` →
  `READY (rev 2)` → `READY (rev 3, time-box)` chain, both preserved in the
  handoff log with the coder's rejection reasoning intact. The coder's
  `NEEDS_INFO` (rev 1) was **upheld** by the architect and is the reason the
  two revisions exist — good process, correctly recorded.

## 3. Independent re-runs by the auditor (cheap ones only)

The auditor re-ran what is cheap and left the 93-minute arm alone, exactly as
instructed. **All auditor output was written outside the bundle**
(`/tmp/opencode/audit-HO-STRATA-017/`); no bundle file, no code, no test, no
doc and no config was modified by the auditor.

### 3.1 One A/B decode pair (~85 s, live, on the pinned tree)

Command: the **committed** wrapper, `scripts/walltime_run.py QA_A 5 1 p1` and
`QA_B 5 64 p1`, output dir outside the bundle.

| Run | `--max-new` | tokens generated | wall (perf_counter, s) | GNU `Elapsed` | VmHWM kB | Swaps | exit |
|---|---|---|---|---|---|---|---|
| `QA_A` | 1 | 1 (`gen: 8913`) | **6.727** | `0:06.72` | 10 862 316 | 0 | 0 |
| `QA_B` | 64 | 64 | **78.168** | `1:18.16` | 10 862 072 | 0 | 0 |

`63 / (78.168 − 6.727) = 63 / 71.441 = ` **0.8819 tok/s** — inside the
coder's three raws (0.882/0.893/0.884) and on the median (0.88).

The auditor's `QA_B` `gen:` line is **byte-identical** (`cmp` exit 0) to the
committed `artifacts/runs/B1.tokens.txt` → a **5th** identical 64-token
sequence (the bundle already had 4: B1, B2, B3, env64).

### 3.2 AC-7 HO-007 regression, live, on both builds (~2 min)

The exact HO-016/HO-007 command, re-run by the auditor into a private
capture dir:

```
build-deepseek engine exit 0
build-hip      engine exit 0
build-deepseek diff vs workflow/evidence/HO-STRATA-007/artifacts/generated-token-ids.txt → exit 0
build-hip      diff vs HO-007                                                                     → exit 0
cmp build-deepseek.ids build-hip.ids                                                           → exit 0
d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858  build-hip/strata   (unchanged)
8b84f55a8332be1340decb94f85fcc49ad6f483ceb9e1889b8d6826b986ae432  build-deepseek/strata (unchanged)
```

**Bit-identical to HO-007 on both builds, reproduced independently.**

### 3.3 Not re-run (deliberately)

The **2048-token prompt arm (93.5 min)** was **not** re-run. Its arithmetic was
instead re-derived by the auditor from the committed raw GNU-time files
(`runs/p512r1.time.txt`, `runs/p2048r1.time.txt`) — see §4. The decision to
re-measure live belongs to the architect, and the handoff §13 explicitly marked
that arm optional.

## 4. The numbers — re-derived from the raw artifacts

| Claim | Bundle says | Auditor re-derivation | Verdict |
|---|---|---|---|
| Decode tok/s (pair 1) | 0.882 | `63/(77.986−6.552)` = `63/71.434` = **0.88175** | ✓ |
| Decode tok/s (pair 2) | 0.893 | `63/(77.022−6.500)` = `63/70.522` = **0.89340** | ✓ |
| Decode tok/s (pair 3) | 0.884 | `63/(77.482−6.171)` = `63/71.311` = **0.88351** | ✓ |
| Decode median | **0.88 tok/s** | sorted {0.88175, 0.88351, 0.89340} → median **0.88351** → 0.88 | ✓ |
| Decode formula sanity | 63 extra steps | A-runs emit **1** token (`gen: 8913`), B-runs **64**; block-0 assertion positions **6** (A) vs **69** (B) → 69−6 = 63 | ✓ |
| Prompt slope 512→2048 | `1536/5180.727 = 0.2964 → 0.30 tok/s` | `1536/(5609.398−428.671)` = `1536/5180.727` = **0.296483** → **0.30** | ✓ (see A-1 on the 4-dp truncation) |
| Prompt walls | 428.671 s / 5609.398 s | GNU `Elapsed` `7:08.66` = 428.66 s and `1:33:29` = 5609 s; both `Exit status: 0` | ✓ |
| "Superlinear" per-position cost | 0.84 s/pos @512, 2.74 s/pos @2048 | `428.671/512` = **0.837**; `5609.398/2048` = **2.739**; prefill cost grows 13.3× for 4× the length → faster than linear | ✓ supported by the two measured points |
| Peak GTT | 15182 MB (max of 155 samples, mean gap 0.50 s) | re-computed from `artifacts/gtt-poll.tsv`: **155** rows, **max = 15182**, mean gap **0.500 s** | ✓ as a *sampled max*; see A-2 |
| TOTAL_GTT / pre-post USED_GTT | 47073 MB / 95 → 95 MB | `gtt-pre.txt` and `gtt-post.txt`: `TOTAL_GTT: 47073 MB`, `USED_GTT: 95 MB` both | ✓ (full release, no leak) |
| RSS high-water | VmHWM 10.36 GiB, Swaps 0 | `10862572` kB ÷ 1048576 = **10.3598 GiB**; `Swaps: 0` in every `runs.tsv` row | ✓ |
| `dmesg` | no new lines | `dmesg-before.txt` and `dmesg-after.txt` are **byte-identical** (same SHA-256 `9d292bc…`, 1519 lines); `diff｜grep '^>'` exit 1; amdgpu error/reset grep exit 1. Auditor's own check of the ring: **0** lines dated Nov 30 and **0** `amdgpu` lines dated Nov 29–30; the 41 error-shaped `amdgpu` lines date **Nov 21–27**, i.e. all pre-session | ✓ (zero new lines — stronger than "none new"; see A-8 on the date attribution) |
| Determinism | 4 identical 64-token sequences | `cmp B1≡B2` 0, `B1≡B3` 0, `env64≡B1` 0, `wc -w` = 64/64/64; first 16 = `8913 13 185 40619 317 254 6077 280 7239 13 185 40619 317 254 6077 280` = S5 P1; **+1 by the auditor** | ✓ |
| HO-007 regression | bit-identical on both builds | both `.ids` files `diff` vs HO-007 → exit 0; `cmp` between builds → exit 0; **reproduced live by the auditor** | ✓ |
| 4095 arm | **not measured**, stated | `runs.tsv` has no `p4095` row; `ac4-prompt.txt` line 11 prints "NOT MEASURED — AC-4 time-boxed…", line 13 prints "slope 2048->4095: not computable — 4095 arm omitted" | ✓ disclosed |
| OOB path | carried, **not exercised** | no run has `n_prompt + max_new > 4096` (max executed 2048+1) | ✓ |

**Independent live A/B pair: 0.8819 tok/s** (§3.1) — consistent with the
bundle's median 0.88. **Independent live AC-7: exit 0 on both builds** (§3.2).

**Machine reproducibility of the analysis itself.** Re-running the committed
`scripts/analyze.py` on the committed `artifacts/runs.tsv` reproduces
`artifacts/ac4-prompt.txt` **byte-identically**; re-running the committed
`scripts/assemble-test-output.sh` reproduces `test-output.txt` byte-identically
from line 2 onward. Every number in §4 is therefore derived by committed
code from committed raw files — none was re-typed by the coder or by me.

## 5. Disclosures — are the gaps stated or hidden?

- **The 4095 arm was not measured, and the reason is stated.** The omission is
  disclosed in **at least fifteen places across five files**: the handoff
  (§1.1 scope, §4 AC-4, §9 DoD, §10 signature, §11 architect time-box entry
  and §11 coder close entry); the manifest (P-DS profile row, method block,
  AC-4 results row, headline, limits block); `ac4-prompt.txt` (the
  "NOT MEASURED" line and the "slope 2048->4095: not computable" line);
  `commands.log` (the time-box note); and the `STATUS.md` row. The reason is
  given twice over: the *plan* reason (≈1.1 s/position ⇒ ~75 min/run ⇒ ~6 h
  for the original 3×3 sweep — the auditor re-computed this from the
  then-current estimate) and the *observed* reason (the 2048 arm alone cost
  93.5 min, above the ~38 min estimate). The manifest also states the
  consequence honestly: **"no rate behaviour beyond 2048 tokens is claimed
  (linear or otherwise)"**. **Not hidden.**
- **The OOB finding is carried and not exercised.** `ds_engine.cu` clamps
  `max_context` to 4096 with **no fit guard**; `n_prompt + max_new > 4096`
  writes past the KV cache. It is stated in the handoff §11 (rev 2), the
  manifest method + limits + AC-4 row, the `commands.log` guard note, and
  QAQC §2. The auditor independently confirms the guard was never exercised
  (max executed run 2048+1). **Carried, not exercised — correct.**
- **The 0.88 / 0.30 gap is recorded as a baseline.** It is the manifest's
  headline, not a footnote; the manifest and handoff §11 both point it at a
  **separate performance handoff**; the AC-3 row records "~1.13 s/position on
  this build — no optimisation attempted", and the AC-4 row records the
  superlinear per-position growth with the reason it was not investigated.
  Nothing was spun, and no optimisation was attempted inside a measurement
  handoff (correct per §2).
- **The `~/.cache` Qwen pack is not re-hashed** — `hashes-notes.txt` says so
  explicitly and gives the identity argument (same path as HO-007/HO-012,
  22 853 663 008 B verified in `ac1-pins.txt`, and the bit-identical 32-ID
  output). Stated, not concealed.
- **The manifest's own limits are explicit**: baseline not a guarantee; one
  host, one pack, greedy, this build; the block-0 input assertion (a
  synchronous dequant+compare per position) is part of what "costs what it
  costs" means on this signed build; differential timing subtracts two
  processes so per-run load-time jitter enters the denominator; the `env64`
  envelope run is a separate run under polling.

## 6. QAQC's work — does the report support its PASS?

**Yes.** The QAQC report is a genuine independent review, not a rubber stamp:
it re-ran the pins (§0), the gate and the `cmp` fixed point, AC-2 offline and
**live**, AC-3 with a **fresh A/B pair** (0.894 tok/s), the envelope run
(15254 MB peak, VmHWM 10 862 448 kB, Swaps 0, `dmesg` exit 1), and AC-7 on
both builds — and it re-hashed `build-hip` **after** its own re-runs to prove
it was not rebuilt. The auditor's independent re-runs (§3) land on the same
numbers. Its rulings (method 1a upheld; honesty — no cherry-picking, the
fastest pair 0.893 reported as-is next to the slower ones; 4095 omission
correctly disclosed; two profile rows) all hold up against the artifacts.

**The one scope reduction QAQC made is acceptable and disclosed:** it did not
re-run the 2048 prompt arm (93.5 min) and instead verified the slope
arithmetic from the committed raw GNU-time files. The handoff §13 made that arm
explicitly optional ("architect decides if required"), the raw files *are* the
evidence of record, and the auditor re-derived the same slope from them
independently (§4). A re-measure would change nothing but cost 1.5 h.

### The three cosmetics QAQC raised — do they matter?

| QAQC finding | Auditor ruling |
|---|---|
| **1. Slope written `0.2964`; 1536/5180.727 = 0.296483 → 0.2965 at 4 dp (truncated, not rounded).** | **Does not matter.** The headline is `0.30 tok/s`; the 4-dp intermediate is truncated rather than rounded, which is a presentation nit. No number changes, no criterion fails, no re-run is needed. **Carry as a wording nit only** (A-1). |
| **2. The headline's Qwen figure "~19.5 tok/s" has no inline artifact pointer.** | **Matters slightly — carry it.** The artefact does exist: `workflow/evidence/HO-STRATA-016/test-output.txt:315` → `strata-q36: prompt 5 tokens in 90.8 ms (55.1 tok/s), 32 generated in 1643.4 ms (19.5 tok/s)` (same build `3c2f89555`, same host). This bundle's **own** P-QW rows print **20.2 tok/s** (`artifacts/qwen-build-{deepseek,hip}.txt`). The "~20×" framing was mandated by the architect (§11) and both numbers are on the same host; the manifest explicitly forbids cross-profile transfer. **Action: cite one of the two artifacts inline in any downstream reuse** (A-3). It is a pointer gap, not a false claim. |
| **3. The GTT peak is sampling-limited (cadence ~0.5 s); QAQC's re-run peaked 15254 MB vs the coder's 15182 MB (+0.5 %).** | **Matters as wording, not as a defect.** Both numbers are the max of a ~0.5 s-cadence sample series; a 0.5 % difference is exactly the expected sampling jitter, and the manifest already states "the true peak may be slightly higher than the maximum sample" and commits the raw TSV. **Action: the sign-off must say "order 15 GB ± sampling jitter" and must not quote 15182 MB as an exact peak** (A-2). |
| **4. `prompts/prompt_4095.tokens` committed although the 4095 arm was never measured.** | **Does not matter.** The file documents the rev-2 design (4095 + 1 = 4096 = the clamp) and is hashed; the omission is disclosed in at least fifteen places across five files (§5). Committing the generator's output is not scope drift. |

**Auditor's additions (§8, A-4 and A-8).** Two derived statements in the
manifest do not reproduce exactly from the committed artifacts — a per-position
cost band and a kernel-ring date attribution. Both are non-load-bearing; the
AC-4 headline and the AC-6 conclusion stand on the raw files regardless.

## 7. What is *not* covered by this audit

- The 2048 prompt arm was not re-measured live (§3.3); its arithmetic was
  verified from raw files.
- The DeepSeek engine's **internal** correctness is out of scope here — this
  handoff makes **no** new correctness claim; it rests on S5's signed token
  gate (HO-STRATA-016, `0/48` mismatches). The determinism evidence here
  proves *repeatability on this build*, not parity with a reference.
- The OOB path was deliberately **not** exercised (that is the point).
- No cross-profile, cross-quant, cross-hardware, or beyond-2048-token
  inference is made or supported by this bundle.

## 8. Findings

**No blocker. No major finding. No failed criterion. No rework.**

| # | Severity | Finding | Evidence | Required action | Owner |
|---|---|---|---|---|---|
| **A-1** | Minor | AC-4 slope printed `0.2964`; the true value is `0.296483` (truncated, not rounded → 0.2965 at 4 dp). Headline `0.30 tok/s` unaffected. (Same class as QAQC finding 1.) | `manifest.md` AC-4 row; `commands.log` line 108 | None required. Sign-off wording: **"prompt slope 512→2048 = 0.30 tok/s"**. | Architect (carry) |
| **A-2** | Minor | The GTT "peak" is a **sampled** maximum (155 samples, 0.50 s cadence), not a true peak. The auditor re-derived 15182 MB from the TSV; QAQC's re-run peaked 15254 MB. The manifest's own limits already say the true peak may be higher. | `artifacts/gtt-poll.tsv`; `artifacts/amd-smi-gtt-envelope.txt` | Sign-off wording: **"peak GTT ~15 GB (order of magnitude; sampled at ~0.5 s)"** — do **not** quote 15182 MB as an exact peak. | Architect (carry) |
| **A-3** | Minor | The manifest headline's Qwen comparator "~19.5 tok/s" has **no inline artifact pointer** (AC-9 wants the pointer at the point of claim). The artefacts exist: `workflow/evidence/HO-STRATA-016/test-output.txt:315` (19.5 tok/s) and this bundle's own `artifacts/qwen-build-{deepseek,hip}.txt` (**20.2 tok/s**). | `manifest.md` headline; `artifacts/qwen-build-hip.txt` | Cite one of them inline wherever the "~20×" framing is reused (performance handoff, sign-off). The comparison itself is architect-mandated (§11), same-host, and non-transferable as stated. | Architect → performance handoff |
| **A-4** | Minor | The AC-4 row's parenthetical band **"~1.04–1.14 s/pos in the 6→69 window"** is **not reproducible** from the committed artifacts. The reproducible figures are `63/Δ` over the four differentials = **1.119–1.134 s/pos** (or ÷69 = 1.022–1.035); the manifest's own AC-3 row correctly says "**~1.13 s/position**". The band is a loose envelope; it changes no headline and understates nothing. | `manifest.md` AC-4 row; `commands.log` line 105; `artifacts/runs.tsv` | No re-run. Either correct the band to **~1.12–1.13 s/pos** or drop it in the next bundle revision (text-only; a bundle edit is a coder commit — the auditor may not make it). | Architect (carry) |
| **A-5** | Minor | The QAQC report §5 names `workflow/handoffs/HO-STRATA-017-QAQC_TO_AUDITOR.md` as the transition record and §6 claims it was written, but **that file does not exist** (`find workflow -name "*017*"` → only the handoff and the QAQC report); the QAQC report itself is **untracked** in git (`?? workflow/reports/qaqc/HO-STRATA-017-qaqc.md`). Under HANDOFF_CONTRACT §1/§3 the transition record must be a file. | `workflow/reports/qaqc/HO-STRATA-017-qaqc.md` §5/§6; `git status --porcelain` | **Record nit, not an AC failure.** Commit the QAQC report and record the `QAQC_REVIEW → AUDIT_REVIEW` transition as a file (or have the architect state in `STATUS.md` that the QAQC report is the record). Does not affect any number. | QAQC / Architect |
| **A-6** | Minor | `workflow/STATUS.md`'s HO-017 row still reads `CODER_DONE` with the QAQC re-run list as the next action — stale after QAQC PASS. | `workflow/STATUS.md` line 24 | Architect to update the row to `AUDIT_REVIEW` → `ARCHITECT_APPROVAL`. (The auditor does not edit `STATUS.md`.) | Architect |
| **A-7** | Info | `scripts/gen_prompt.py`'s docstring says "with `--max-new 1` the largest run reaches `n_total = 4096`" — that describes the **4095 file's design envelope**, which was never executed (largest executed run: 2048+1). The manifest, `ac4-prompt.txt` and the handoff are all unambiguous that 4095 was not measured. | `scripts/gen_prompt.py`; `artifacts/runs.tsv` | None. Noted so a later reader does not mis-cite the docstring. | Architect (awareness) |
| **A-8** | Info | The ring's date attribution is loose: the manifest says "Ring's 41 error-shaped lines are **Nov 24**, pre-session" and `dmesg-health.txt` says "all predate the session (Nov 24)". The 41 error-shaped `amdgpu` lines actually date **Nov 21 (18), 24 (19), 25 (2), 26 (1), 27 (1)** — all pre-session, so the conclusion is right, but the single-date label is not. The auditor's own check: **0** kernel lines dated Nov 30, **0** `amdgpu` lines dated Nov 29–30. | `artifacts/dmesg-health.txt`; `artifacts/dmesg-before.txt` | None. The AC-6 conclusion does not depend on the attribution — it rests on the **byte-identical** before/after captures. If the wording is ever touched, say "Nov 21–27". | Architect (awareness) |

## 9. Verdict

### 9.1 Ruling

**PASS.** `AUDIT_REVIEW` → **`ARCHITECT_APPROVAL`**.

- The evidence is complete, hashed, reproducible and raw.
- Every headline number re-derives exactly from the committed raw files, and
  the auditor's **own** live A/B pair (**0.8819 tok/s**) and **own** live AC-7
  (exit 0 on both builds) reproduce the coder's and QAQC's results.
- The failures, the aborted launch and the killed partial run are kept
  verbatim; the 4095 omission is disclosed; the OOB path is carried and not
  exercised; the bad numbers are the headline, not buried.
- Scope and guard rails hold: **no Strata source change**, `build-hip`
  untouched (digest unchanged across the coder's, QAQC's and the auditor's
  runs), no new dependency, no secrets, no cross-profile transfer.
- The QAQC PASS is **supported** by its own re-runs and by the auditor's.
- The eight findings are **minor/cosmetic or record-keeping**; none fails a
  criterion; none moves a number. **No `RW-HO-STRATA-017-1` is required.**

### 9.2 Conditions the architect must carry into the sign-off

1. **Performance gap → a separate handoff (not this one).**
   Decode **0.88 tok/s** (median of 0.882/0.893/0.884; ≈1.13 s/position),
   prompt slope **0.30 tok/s** over 512→2048, and superlinear per-position
   cost (0.84 s/pos @512 → 2.74 s/pos @2048). DeepSeek is **correct but far
   below** the Qwen3.6-35B figure on the same host (19.5 tok/s per HO-016;
   **20.2 tok/s** in this bundle's own P-QW rows). The sign-off must state
   this as the **baseline of record** and must point at the separate
   performance handoff (with the **A-3** inline artifact pointer).
2. **OOB engine bug → a separate bugfix handoff.**
   `src/deepseek/ds_engine.cu` hard-clamps `max_context` to 4096 and has
   **no fit guard**: `n_prompt + max_new > 4096` writes/reads past the KV
   cache. **Not exercised** by S6 (guard rail honoured). The sign-off must
   name the bugfix handoff that adds the guard; S6's sign-off must not be
   read as clearing the defect.
3. **The 4095 omission must remain on the record.**
   AC-4 covers **512 → 2048 only**; the 4095 arm was **not measured**
   (architect time-box `f101a98`; ≈1.1 s/position ⇒ ~75 min/run, and the
   observed 2048 arm already cost 93.5 min). **No rate behaviour beyond 2048
   tokens is claimed** — linear or otherwise. The sign-off must not imply a
   4096-context prompt rate.
4. **Wording.** Use "**order 15 GB**" for GTT (A-2), "**0.30 tok/s**" for the
   prompt slope (A-1) and "**~1.1 s/position**" for the decode cost (A-4).
5. **Records.** Commit the QAQC report and record the transition as a file
   (A-5); update the `STATUS.md` HO-017 row (A-6).
6. **No merge yet.** The merge follows the architect's SIGNED approval, per
   `ENGINEERING_WORKFLOW.md` §9 and the hard rules.

**Transition:** `AUDIT_REVIEW` → **`ARCHITECT_APPROVAL`** (`AUDITOR_TO_ARCHITECT`).
Report: `workflow/reports/audit/HO-STRATA-017-audit.md`.
Evidence path: `workflow/evidence/HO-STRATA-017/`.

## 10. Owner-task oversight (when applicable)

- Owner task: N/A — this is a handoff review, not an owner task intake.
- Checkpoints met: N/A.
- Owner acceptance: N/A.

## 11. Statement

I did not modify code, tests, docs, configuration, `STATUS.md`, `DECISIONS.md`
or the handoff file. This report is the only artifact I wrote. The auditor's
re-runs wrote exclusively to `/tmp/opencode/audit-HO-STRATA-017/` (outside the
bundle). The Strata tree was used **read-only** and was re-verified clean at
`3c2f89555` after the re-runs; `build-hip/strata` was re-hashed and is
unchanged. I did not final-approve — the architect signs.
