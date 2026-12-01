# HO-STRATA-017 — DeepSeek S6/S7: baseline, GTT/`dmesg` envelope, HO-007 regression

| Field | Value |
|---|---|
| **ID** | HO-STRATA-017 |
| **Type** | ARCHITECT_TO_CODER |
| **State** | **DONE** (2026-11-30, **SIGNED**) — baseline of record: 0.88 tok/s decode, 0.30 tok/s prompt, GTT order 15 GB; HO-007 bit-identical. Approval `workflow/handoffs/HO-STRATA-017-APPROVAL.md`; see §11, §13, §14 |
| **Created / updated (UTC)** | 2026-11-29 / 2026-11-29 |
| **From → To** | Architect → Primary Coder (`coder-primary`) |
| **Work package** | `strata-017-s6-envelope` |
| **Branch (workflow)** | `wp/strata-017-s6-envelope` / base `main` @ `fcc1a7e` |
| **Branch (Strata)** | **read-only** at `strata-016-deepseek-s5` @ `3c2f89555` — no new branch, no source change |
| **Priority / timebox** | P1 · 2 working days |
| **Predecessors** | HO-STRATA-016 (S5) — DONE, SIGNED, merged (`4840e73`) |
| **Decisions** | DEC-047, DEC-048, DEC-052, DEC-053 |

## 0. What this handoff decides

S5 made DeepSeek-MoE-16B a **supported** family and signed that claim on the
token gate. What it did **not** produce is the thing a support claim needs to be
useful: **what it costs on this host**. S6 measures the first baseline and the
resource envelope for the newly supported model, and confirms the existing
Qwen3.6 baseline did not move.

This is a **measurement** handoff. There is no target number to beat and no
engine change to make. A result is "done" when it is measured reproducibly, on
one named profile, with the raw output in the bundle.

## 1. Scope (in)

### 1.1 DeepSeek baseline

- Model: **DeepSeek-MoE-16B-base Q4_K_M**, `f00ecd83…`, at
  `/home/kupipi/.cache/huggingface/hub/models--Lucy-in-the-Sky--deepseek-moe-16b-base-Q4_K_M-GGUF/snapshots/1f2b397c…/deepseek-moe-16b-base-q4_k_m.gguf`.
- Engine: `/home/kupipi/Documents/git/strata/build-deepseek/strata` at
  `3c2f89555` (`8b84f55a…`), `LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib`.
- **Decode — external differential timing.** The DeepSeek path prints **no**
  tok/s line (finding 1, §11), so measure the process wall clock with
  `/usr/bin/time -v` (or `time.perf_counter` in a committed wrapper):
  - run **A**: `--max-new 1` (load + prompt + 1 decode step);
  - run **B**: `--max-new 64` (load + prompt + 64 steps);
  - `decode_time(63) = wall(B) − wall(A)`; `decode_tok/s = 63 / decode_time(63)`.
  - Three A/B pairs; report the three values and the **median**. Load, prompt
    and process overhead cancel in the difference.
- **Prompt — external differential timing, time-boxed.** Same method,
  `--max-new 1`, the same P1 prefix extended to **512 and 2048 tokens** with a
  fixed, reproducible pattern. One measured run per length: the decode baseline
  shows ~1.1 s per position, so the original 4095 arm (~75 min/run) is
  **omitted** and the omission is recorded with its reason (§11). The **slope**
  `(2048 − 512) / (wall(2048) − wall(512))` is the prompt rate (load and the
  single decode step cancel). Commit the generator and the two token files; the
  same tokens every run.
- **Determinism:** two runs at the 64-token setting; `cmp` the token lines.

### 1.2 The resource envelope

- **GTT:** `amd-smi metric -g 0 -m`, a pre-run snapshot, a background poll every
  0.2 s during the 64-token run, and a post-run snapshot (the HO-STRATA-007
  method). Record `TOTAL_GTT`, `USED_GTT`, peak.
- **RSS / high-water:** `/usr/bin/time -v` or `/proc/<pid>/status` `VmHWM`.
- **`dmesg`:** `dmesg -T` before and after the run; grep for `amdgpu` errors,
  resets, `MES`, ring timeouts. Record the exact lines (or "none new").
- **No OOM, no reset.** If either happens, record it verbatim and stop; that is
  a finding, not a retry.

### 1.3 HO-007 regression — bit-identical

- **build-deepseek (S5 code):** the exact HO-016 Qwen command
  `--native <Qwen3.6 pack> --tokens 760,6511,314,9338,369 --n 32 --max-context 1024`
  → the 32 IDs must `diff` clean against
  `workflow/evidence/HO-STRATA-007/artifacts/generated-token-ids.txt`.
- **build-hip (signed control):** the same command → the same 32 IDs.
- Qwen pack: `/home/kupipi/Documents/models/gguf/qwen3.6-35b-a3b/Qwen3.6-35B-A3B-UD-Q4_K_XL.gguf`
  (the path HO-016 used and validated; the older `/tmp/opencode/qwen36/` copy is
  gone).

## 2. Out of scope

- Optimisation of any kind: expert cache, streaming, batching, MTP, speculation,
  pooling, kernel tuning. If a number looks bad, record it — do not fix it.
- Any engine/arithmetic/prompt/greedy/pack/token-count change.
- Throughput or quality claims on other hardware, other quants, or other
  context lengths; no cross-profile transfer.
- `--serve`/API benchmarking, long context beyond 4096, pictures, OLMoE,
  `qwen4exp`.
- Rebuilding `build-hip/` (`d58ee239…`).

## 3. Inputs

| Input | Path / hash | Status |
|---|---|---|
| Strata tree | `/home/kupipi/Documents/git/strata` @ `3c2f89555`, clean | available |
| Engine build | `build-deepseek/strata` `8b84f55a…`; `build-hip/strata` `d58ee239…` | built |
| DeepSeek pack | Q4_K_M `f00ecd83…` | on disk |
| Qwen3.6 pack | 22.9 GB, `Documents/models/gguf/qwen3.6-35b-a3b/` | on disk |
| HO-007 baseline | `workflow/evidence/HO-STRATA-007/artifacts/generated-token-ids.txt` | signed |
| GTT tool | `/usr/bin/amd-smi` (`TOTAL_GTT` 47073 MB at start) | verified |
| `dmesg` | readable (verified 2026-11-29) | verified |
| ROCm | `/opt/rocm/core-10.1` | available |

## 4. Acceptance criteria

No target numbers: the criteria are **measured, recorded, reproducible**.

| # | Criterion | Command / check | Expected |
|---|---|---|---|
| **AC-1** | Engine + binaries pinned | `sha256sum build-deepseek/strata build-hip/strata`; `git rev-parse HEAD`; `git status --porcelain` | `8b84f55a…`, `d58ee239…`, `3c2f89555`, clean |
| **AC-2** | DeepSeek 64 greedy tokens, deterministic | two runs, `--max-new 64`; `cmp` token lines | identical; the first 16 = S5 P1 (`8913 13 185 40619 …`) |
| **AC-3** | Decode baseline (external differential) | 3 × (`--max-new 1` vs `--max-new 64`), same prompt; `wall(B) − wall(A)` | three decode tok/s values + median, each citing the `/usr/bin/time -v` lines and the committed wrapper |
| **AC-4** | Prompt baseline (external differential, time-boxed) | 512 and 2048-token prompts, `--max-new 1`, one run each; slope of wall vs length | the 512→2048 slope + the two wall times, same token files, generator committed; **4095 not measured** and stated as such; **never 4096 + 1** |
| **AC-5** | GTT / RSS envelope | `amd-smi` pre + 0.2 s poll + post; `VmHWM` | peak GTT and RSS recorded; no OOM |
| **AC-6** | `dmesg` health | `dmesg -T` before/after; `amdgpu` grep | no new error/reset, or the exact lines recorded and escalated |
| **AC-7** | HO-007 regression, bit-identical | both builds, 32 tokens, `diff` vs HO-007 | identical on both |
| **AC-8** | Evidence gate | `check_bundle.py workflow/evidence/HO-STRATA-017 --strict` | PASS, fixed point |
| **AC-9** | No claim without an artifact; one profile | every number cites a command + file; profile named | all cite; one profile |
| **AC-10** | No source change | `git diff --stat 3c2f89555` in Strata; cumulative diff | empty; the S5 cumulative unchanged |

## 5. Evidence required

`workflow/evidence/HO-STRATA-017/`: `manifest.md`, `commands.log` (every command,
cwd, env, exit code), `test-output.txt` (raw, rebuilt after the final capture),
`artifacts/` (decode logs ×3, prompt logs ×3, token files, GTT samples, `dmesg`
before/after, the Qwen regression logs ×2, the `cmp`/`diff` outputs), `hashes.txt`,
`hashes-notes.txt`.

**One profile per claim:** gfx1150 / Radeon 890M / Ryzen AI 9 HX 370 / ROCm 10.1 /
DeepSeek-MoE-16B Q4_K_M / greedy / 64 tokens / 4096 max context. The Qwen
regression is a **separate** profile row (Qwen3.6-35B-A3B Q4_K_XL / 32 tokens).

The numbers are a **baseline**, not a guarantee. Say so in the manifest.

## 6. Guard rails

- **No changes to the Strata source**, the prompts, the greedy rule, the pack,
  or the token counts. `git status` in the Strata tree must stay clean.
- **Do not rebuild `build-hip/`.** `build-deepseek/` may be used as built; if it
  must be rebuilt, rebuild only `build-deepseek` and record the command + hash.
- **Never run `n_prompt + max_new > 4096`** on the ds path: it has no fit
  guard and writes OOB (finding 2, §11). Use 4095 + 1 as the maximum.
- The GTT poll must be light (0.2 s) so it does not distort the measurement.
- No performance claim outside the measured profile; no "faster than" claim; no
  extrapolation to other quants or context lengths.
- No secrets; no new dependency.
- A bad number is a **result**, not a failure to hide. Record it and let the
  architect decide.

## 7. Dependencies / blockers

| Dependency | Owner | Status |
|---|---|---|
| S5 signed and merged | Architect | done (`4840e73`) |
| DeepSeek + Qwen packs | environment | present |
| `amd-smi`, `dmesg` | environment | available |
| ROCm 10.1 | environment | available |

## 8. Definition of Ready — MET

- [x] ID/type/from/to/title/work package; branch and base named
- [x] Scope/out-of-scope explicit; no source change
- [x] Inputs linked with hashes/paths
- [x] Every criterion has a command/check; no target numbers invented
- [x] Evidence requirements runnable
- [x] Guard rails explicit, including "record a bad number"
- [x] Dependencies resolved
- [x] Priority/timebox set
- [x] No open `NEEDS_INFO`

## 9. Definition of Done

- [x] AC-1…AC-10 run; raw output in `test-output.txt` (rebuilt by the committed `scripts/assemble-test-output.sh`)
- [x] Decode median + three raw values (**0.882/0.893/0.884, median 0.88 tok/s**); prompt 512/2048 (**428.671 s / 5609.398 s, slope 0.30 tok/s; 4095 omitted — stated**); GTT/RSS peak (**15182 MB / VmHWM 10.36 GiB, Swaps 0**); `dmesg` before/after (**none new**)
- [x] Qwen 32 IDs identical on **both** builds (`diff` exit 0 ×2; ids `cmp` exit 0)
- [x] `check_bundle --strict` PASS with the fixed point (**82 checks, 0 warnings**; stored artifact `cmp` exit 0 against a fresh run on the committed tree)
- [x] Strata tree clean at `3c2f89555`; `build-hip` untouched (`d58ee239…` re-verified after all runs, never rebuilt)
- [x] `CODER_DONE`; the `CODER_TO_QAQC` record attached (§13)

## 10. Signatures

| Role | Name/agent | Date | Decision |
|---|---|---|---|
| Sender (Architect) | `architect` (`opencode-go/deepseek-v4.1-flash`) | 2026-11-29 | **READY** |
| Receiver (Coder) | `coder-primary` (`alibaba-token-plan/qwen3.8-flash`) | 2026-11-29 | **NEEDS_INFO** — AC-3/AC-4 untestable on pinned build (see §11). Returns to Architect to revise the two checks; no measurement started, no source touched. |
| Sender (Architect, rev 2) | `architect` (`opencode-go/deepseek-v4.1-flash`) | 2026-11-29 | **READY (rev 2)** — options 1a / 2a / 3 (§11). |
| Receiver (Coder, rev 2) | `coder-primary` (`alibaba-token-plan/qwen3.8-flash`) | 2026-11-29 | **IN_PROGRESS** — rev 2 accepted; DoR re-checked, every AC now testable on the pinned build (see §11). |
| Receiver (Coder, close) | `coder-primary` (`alibaba-token-plan/qwen3.8-flash`) | 2026-11-30 | **CODER_DONE** — AC-1…AC-10 measured (4095 time-boxed out, stated); bundle at `workflow/evidence/HO-STRATA-017/`, gate PASS 82/0 fixed point; §13 attached. |

## 11. Log

- 2026-11-29 Architect: created `READY`. S5 signed the support claim; S6 measures
  the first baseline and the envelope, and re-proves HO-007 bit-identical. No
  target number: a baseline is a measurement, not a promise.
- 2026-11-29 Coder (`coder-primary`): **accepted, verified DoR, then rejected
  `NEEDS_INFO`.** Pre-flight pins confirm the contract inputs are intact and the
  Strata tree is read-only-clean:
  - `git -C …/strata rev-parse HEAD` = `3c2f89555ad5723e4ecfa8e1995fc8921d93b556`
    (branch `strata-016-deepseek-s5`); `git status --porcelain` empty (AC-10 ok).
  - `sha256sum build-deepseek/strata` =
    `8b84f55a8332be1340decb94f85fcc49ad6f483ceb9e1889b8d6826b986ae432`;
    `build-hip/strata` = `d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858`.
  - DeepSeek pack = `f00ecd83d2fc4f28d1d5531c9583ed9c07452263c84590167bbe014f65c330f5`;
    Qwen pack present (22,853,663,008 B); HO-007 baseline file present.

  **Why the handoff is not READY to measure — two acceptance criteria cannot be
  executed as written on the pinned build. This is a testability defect in AC-3
  and AC-4, not a blocker to resolve by assumption. The receiver MUST NOT invent
  an alternative measurement (§4 of the contract: "The coder MUST NOT invent
  criteria. If a criterion is ambiguous, the handoff returns NEEDS_INFO").**

  **Finding 1 — AC-3 / AC-4: the engine emits no DeepSeek-path tok/s line.**
  The criterion requires "capture the engine's **own** `prompt … tok/s` and
  `generated … tok/s` lines" (AC-3) and "record the prompt tok/s" from the
  engine (AC-4). Those lines exist only on the qwen35 path, not the deepseek
  path:
  - `grep -n "chrono\|steady_clock\|clock_gettime\|gettimeofday"
     src/deepseek/ds_engine.cu` → **no match** (exit 1). The deepseek `run()`
    prints geometry assertions, a dequant spot-check, a block-0 assertion, and
    `gen:` (`ds_engine.cu:992`); it **never times prompt or generate** and has
    no timer import at all.
  - `strings -a build-deepseek/strata | grep -c "strata-deepseek.*tok/s"` → **0**.
  - `strings -a build-deepseek/strata | grep -c "strata-q36: prompt %zu tokens
     in %.1f ms (%.1f tok/s)"` → **1** (only the q36 string is compiled in).
  - Corroborated by the S5 bundle: HO-STRATA-016 engine transcripts
    (`artifacts/runs/engine_p*_tokens.txt`, committed) contain the `gen:` line
    and the block-0 assertion but **no** `prompt … tok/s` / `generated … tok/s`
    line, whereas the *Qwen* regression line
    `strata-q36: prompt 5 tokens in … (… tok/s), 32 generated in … (… tok/s)`
    is present (`artifacts/qwen_regression.txt`).
  Impact: AC-3 "three raw values + median" and AC-4 "three prompt tok/s values"
  have no engine field to cite. Guard rails forbid source change (§6: "No
  changes to the Strata source") and rebuilding the engine path. Therefore the
  coder cannot produce the required number without either (a) editing the
  source (out of guard rails → needs a deviation) or (b) inventing a
  wall-clock/`/usr/bin/time -v` tok/s that is **not** "the engine's own" figure
  the criterion names. Both are the architect's call, not the coder's.

  **Finding 2 — AC-4 / §1.1 prompt extension to 4096: the pinned engine clamps
  `--max-context` to 4096 and the deepseek path does not fit a 4096-token
  prompt + 1 generated token without an out-of-bounds KV write.**
  - `src/deepseek/ds_engine.cu:707`:
    `const int max_context = (int) std::min<int64_t>(o.max_context, 4096);` —
    the deepseek path **caps** max_context at 4096 internally (Options default
    is 1024; there is **no** way to raise it past 4096).
  - `:319-320` allocates `kcache`/`vcache` as `n_layers * max_context * N * 4`,
    i.e. `max_context` positions per layer, indexed at
    `layer_cache_off = (layer_idx * b.max_context + pos) * N` (`:363`).
  - The loop runs `pos` from `0` to `n_total-1` where
    `n_total = n_prompt + max_new` (`:726`, `:927`), writing K/V at every
    `pos` (`:388-389`). With a **4096-token prompt** and `--max-new 1`,
    `n_total = 4097 > max_context (4096)`, so `pos` reaches 4096 and
    `layer_cache_off` addresses row 4096 of a 4096-row cache → **OOB device
    write**. The generic `generate.cpp` guard (`:4931`,
    `o.tokens.size() > o.max_context - o.max_new`) is on a **different** code
    path and never runs for `--native` deepseek.
  - Empirically this is either a `CUDA_ERROR_ILLEGAL_ADDRESS`/refusal or a
    silent corruption — neither yields a trustworthy AC-4 prompt tok/s. The
    profile also states "4096 max context", so 4096 prompt + 1 generated
    exceeds the supported envelope, not just the buffer.
  Impact: the "4096-token prompt, 1 generated token" arm of AC-4 is not
  measurable on the pinned build as specified. The 512 and 2048 arms are fine.

  **Finding 3 — AC-4 mechanism: the deepseek path has no `--tokens-file`.**
  `src/deepseek/ds_engine.cu` parses only `--tokens` (comma-separated integer
  list via `parse_i64_list`, `:638-643`); `--tokens-file` is a
  `generate.cpp` (pack/oracle) option and is **silently ignored** on the
  deepseek path (guard `// ignore other flags silently`, `ds_engine.cu:670`).
  §1.1 says "commit the generator and the three token files (or their
  hashes). The same token sequence must be used for every run." On the native
  deepseek engine the only in-scope mechanism is a long `--tokens 1,2,3,…`
  string built
  by a shell/python wrapper from the committed token files. That is workable,
  but it is a mechanism the criterion did not state — recorded so the architect
  can confirm it satisfies AC-4 (no source change, no new dependency: pure
  argv).

  **Decision needed from Architect** (options, coder does not pick):
  1. **AC-3 / AC-4 timing (Finding 1).** Either (1a) redefine the decode/prompt
     rate as the coder-measured wall-clock from the committed run wrapper
     (`/usr/bin/time -v` or `perf_counter` around the engine process, minus a
     separately-recorded fixed load/alloc overhead), and drop the "engine's own
     tok/s" wording; **or** (1b) issue a small source handoff to add a
     `strata-deepseek: … tok/s` timer line (new build-deepseek rebuild + hash;
     this is a **deviation** from "no source change" and needs its own HO/DR).
  2. **AC-4 4096 arm (Finding 2).** Either (2a) cap the prompt baseline at the
     safe envelope — e.g. **4095** prompt + 1 (so `n_total = 4096`), and note
     4096 is unreachable without `--max-context > 4096` which the build clamps;
     **or** (2b) drop the 4096 arm to 2048; **or** (2c) authorise the
     source/deviation to lift the clamp. Coder needs an explicit, testable
     target.
  3. **AC-4 mechanism (Finding 3).** Confirm the long `--tokens` argv (built from
     the committed token files by a wrapper) is the intended path on the native
     engine, or specify an alternative that does not require source change.

  **Everything else is testable and ready** — AC-1 pins verified; AC-2
  (determinism `cmp` + first-16 = S5 P1) is a decode run, no timing needed; the
  GTT/RSS/`VmHWM`/`dmesg` envelope (AC-5/AC-6) is independent of the engine's
  stdout tok/s and can use `/usr/bin/time -v` + `amd-smi` polling; AC-7 (Qwen
  32-ID regression, `diff` vs HO-007) uses the q36 path and is unaffected. Once
  the architect revises AC-3/AC-4's checks to be testable on this build (or
  grants the narrow source/deviation for the timer + context clamp), the handoff
  can go back to READY and the coder will measure in the stated order.

  **No code, tests, docs, or build artifacts were modified by the coder.** Strata
  tree re-verified clean at `3c2f89555`; `build-hip/` untouched. This handoff
  returns to the Architect for the AC-3/AC-4 revision above.

- **2026-11-29 Architect — re-issued `READY` (rev 2).** The `NEEDS_INFO`
  rejection (§11 above) is upheld: AC-3/AC-4 cited output the pinned build does
  not emit, and the 4096 arm is memory-unsafe. Decisions:
  1. **Timing — option 1a.** External **differential wall clock** (`--max-new 1`
     vs `--max-new 64`; slope for prompt lengths). No source change, no new
     build. The load and process overhead cancel in the difference.
  2. **Context — option 2a.** The prompt baseline tops out at **4095 + 1 = 4096**
     (the ds path's clamp). **Do not run 4096 + 1.**
  3. **Mechanism — option 3.** Long `--tokens` argv assembled from committed token
     files; no `--tokens-file` on the ds path.
  - **Carried engine finding (not fixed in S6):** `src/deepseek` hard-clamps
    `max_context` to 4096 and has **no fit guard**; `n_prompt + max_new >
    max_context` writes/reads past the KV cache (`ds_engine.cu` attention rows).
    S6 must not exercise it. A separate bugfix handoff should add the guard.
  - AC-2, AC-5…AC-10 are unchanged and were already testable.
- 2026-11-29 Coder (`coder-primary`): **accepted rev 2 → `IN_PROGRESS`.** DoR
  re-checked: AC-3/AC-4 now name an executable method (external differential
  wall clock via `/usr/bin/time -v` + committed wrapper; prompt arm 4095 + 1;
  long `--tokens` argv from committed token files). Every criterion has a
  testable check on `3c2f89555` with `8b84f55a…`/`d58ee239…` pins. One stale
  wording recorded (not fixed by the coder — it is the sender's file): §9 DoD
  line "prompt 512/2048/**4096**" is superseded by rev-2 AC-4/§1.1
  ("512 / 2048 / **4095**", "never 4096 + 1"); DoD is evaluated against the
  rev-2 AC-4. Execution order: pins → AC-2 (+AC-3 A/B pairs share the 64-token
  B runs) → AC-4 → AC-5/AC-6 envelope run (dedicated, poll not distorting the
  timed pairs) → AC-7 both builds → bundle + gate.

- **2026-11-29 Architect — AC-4 time-box after the decode finding.** AC-3
  measured **0.88 tok/s** (median of 0.882 / 0.893 / 0.884), i.e. ~1.1 s per
  position. The 512/2048/4095 × 3 sweep would take ~6 h and the 4095 arm ~75 min
  per run. AC-4 is time-boxed to **512 and 2048, one run each** (~47 min); the
  4095 point is **not measured** and the manifest must say so and why. This is a
  measurement-scope reduction, not a relaxed gate. The 0.88 tok/s is the
  baseline's headline: DeepSeek is **correct but ~20× slower than Qwen3.6**
  (20 tok/s) on this build. Fixing it is a separate performance handoff, not S6.
- 2026-11-30 Coder (`coder-primary`): **resumed under the time-box (f101a98).**
  Record of the interruption, kept verbatim in the bundle: the 3×3 rev-2 sweep's
  background shell received SIGTERM at 2026-11-30T00:19Z mid-`p512r1` (wrapper
  row `exit=-15`); per directive the partial data was **discarded** — the TSV
  row removed, the cut transcript kept for provenance as
  `artifacts/runs/p512r1-killed.*`, the kill log as
  `artifacts/phase4-r2-killed.log`. No engine process survived; Strata re-
  verified clean at `3c2f89555`; `build-hip/strata` re-hashed `d58ee239…`.
  The two time-boxed arms (`p512r1`, `p2048r1`, `--max-new 1`, one run each)
  were relaunched at 00:20:42Z through a **detached** (`setsid nohup`) serial
  driver so a shell/turn boundary cannot kill a measured run mid-flight.
  4095: **not measured** — stated in the manifest with the cost reason.
  Enqueue after AC-4: AC-5/AC-6 envelope (dedicated `env64` run), AC-7 on both
  builds, bundle assembly + gate, then `CODER_DONE`.
- 2026-11-30 Coder (`coder-primary`): **CODER_DONE.** All phases executed in
  the accepted order on `3c2f89555` (clean at every checkpoint; final
  `git diff --stat 3c2f89555` empty — `artifacts/ac10-tree-clean.txt`).
  Numbers (profile P-DS unless noted): AC-2 4/4 identical 64-token sequences,
  first-16 = S5 P1; AC-3 decode differential **0.882 / 0.893 / 0.884, median
  0.88 tok/s** — the headline: correct but ~20× under the Qwen3.6 figure on
  the same host; a performance handoff, not S6, owns it. AC-4 (time-box
  `f101a98`): wall(512) **428.671 s**, wall(2048) **5609.398 s**, slope
  **0.2964 → 0.30 tok/s**; **4095 NOT measured**, stated with reason; the
  observed p2048 cost (93.5 min) exceeded the time-box estimate — per-position
  cost grows superlinearly (0.84→2.74 s/pos between 512 and 2048 windows),
  recorded, not investigated. AC-5: pre/post USED_GTT 95 MB, **peak polled
  15182 MB** (155 samples, achieved cadence ~0.50 s incl. amd-smi call time),
  VmHWM **10.36 GiB**, Swaps **0**, no OOM. AC-6: **no new dmesg lines at
  all**; ring's 41 error-shaped amdgpu lines date Nov 24 (pre-session); the
  00:19Z SIGTERM kill left no kernel trace (verified — `dmesg-health.txt`).
  AC-7 (P-QW): 32 IDs `diff` exit **0** vs HO-007 on **both** builds, ids
  `cmp` 0; `build-hip` re-hashed `d58ee239…` after all runs, never rebuilt.
  Evidence: `workflow/evidence/HO-STRATA-017/` — gate `check_bundle --strict`
  **PASS, 82 checks, 0 warnings**, fixed point `cmp` exit 0 (iters 81→82→st;
  post-edit re-verification produced byte-identical output with nothing to
  commit — the convergence proof itself is in the close-out commit `afee842`
  and §13). Incidents recorded verbatim, not hidden: path-typo launch (all
  nine pre-engine exit 1), the turn-boundary SIGTERM kill (partial row
  discarded, provenance kept), the GNU-time regex fix before any timed run.
  Handoff to QAQC per §13.

## 12. Task map after this handoff

| Stage | Handoff | Gate | State |
|---|---|---|---|
| **S6/S7** | **this file** | baseline + GTT/`dmesg` envelope + HO-007 bit-identical | **CODER_DONE (2026-11-30)** — measured; gate 82/0; §13 attached |
| OLMoE | HO-STRATA-018 | tokenizer pre-tokenizer + family path (DEC-032) | held |

## 13. CODER_TO_QAQC record

| Field | Value |
|---|---|
| From → To | Primary Coder → QAQC |
| Date (UTC) | 2026-11-30 |
| Branch (workflow) | `wp/strata-017-s6-envelope` (base `main` @ `fcc1a7e`); rev-2/rev-3 commits `5779569`/`33522ca`/`f101a98`; bundle content commit `afee842`; this record + close-out in the following commit (`git log --oneline` for the exact SHA) |
| Strata | read-only `strata-016-deepseek-s5` @ `3c2f89555ad5723e4ecfa8e1995fc8921d93b556`, clean at every checkpoint; **no source, build or pack change** |
| Evidence | `workflow/evidence/HO-STRATA-017/` (`manifest.md`, `commands.log`, `test-output.txt`, `artifacts/` + `artifacts/runs/`, `prompts/`, `scripts/`, `hashes.txt`, `hashes-notes.txt`) |
| Gate results | `check_bundle.py workflow/evidence/HO-STRATA-017 --strict` → **PASS, 82 checks, 0 warnings**; fixed point proven (`cmp` exit 0, stored artifact == fresh run; post-final-edit run byte-identical → nothing to commit) |
| Headline | **decode median 0.88 tok/s** (raws 0.882/0.893/0.884); prompt slope 512→2048 **0.30 tok/s**; envelope peak **15182 MB GTT / 10.36 GiB VmHWM**, Swaps 0, no OOM; **dmesg none new**; Qwen HO-007 32 IDs **bit-identical on both builds** |
| Recorded findings (not fixed, per guard rails) | ① ds path emits no tok/s line (rev-2 Finding 1 — measured externally per `f101a98`); ② ds path clamps `max_context` 4096 with **no fit guard** → OOB at `n_prompt+max_new > 4096` — needs a separate bugfix handoff; ③ superlinear prompt cost + the ~20× decode gap vs Qwen3.6 — needs a separate performance handoff |
| **QAQC must re-run** | 1. AC-1 pins: `sha256sum build-deepseek/strata build-hip/strata`, `git rev-parse HEAD`, `git status --porcelain` in Strata (30 s). 2. Gate: fresh `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-017 --strict`; `cmp` vs `artifacts/check_bundle.txt` — must be exit 0. 3. AC-7 (cheap, ~2×2 min): `bash workflow/evidence/HO-STRATA-017/scripts/run_ac7.sh`; both diff exits 0. 4. AC-2 (cheap): offline `cmp` of committed `B{1,2,3}.tokens.txt` + first-16 check; optionally one live 64-token run (~80 s) cmp against `B1.tokens.txt`. 5. AC-3 (one pair ~85 s): `walltime_run.py QA1 5 1 p1 …` + `… QB1 5 64 p1 …`; expect 63/(QB1−QA1) ≈ 0.8–0.95. 6. AC-4 (optional; the 2048 arm costs ~94 min): verify the slope arithmetic from `artifacts/runs.tsv` (1536/5180.727 = 0.2964); a live 512-only arm (~7 min) cannot produce the slope — full re-measure is a re-run of both arms, architect decides if required. 7. AC-5/6 (~3 min): `bash .../scripts/run_envelope.sh`; peak GTT order 15 GB ± allocation jitter, VmHWM ≈ 10.36 GiB, Swaps 0, `dmesg` new-lines grep exit 1. 8. AC-10: `git diff --stat 3c2f89555` empty; `build-hip` digest unchanged after the re-runs |
| Limits QAQC should hold claims to | P-DS / P-QW profile rows in `manifest.md`; baseline not a guarantee; no extrapolation to other quants/contexts/hardware; 4095+ not measured, 4096+1 never runnable on this build |

## 14. Sign-off — SIGNED (2026-11-30)

- **QAQC:** PASS (`glm-5.3-flash`) — pins, gate `cmp`, AC-2 live, one A/B pair
  (0.894), envelope, both AC-7 diffs.
- **Audit:** PASS (`minimax-m3.1-flash`) — 68/68 hashes, gate fixed point, live
  A/B pair 0.8819, both AC-7 diffs, 8 minor findings (A-1…A-8), none blocking.
- **Corrections at sign-off:** A-4 band → 1.119–1.134 s/pos; QAQC/audit reports
  committed; gate re-converged at **86/0** (the coder's stored artifact said 82;
  four files were tracked after its last hash regeneration — no claim depends on
  the count).
- **Baseline of record (P-DS):** decode **0.88 tok/s** (median), prompt **0.30
  tok/s** (512→2048), peak GTT **order 15 GB**, `VmHWM` 10.36 GiB, `dmesg`
  clean. **P-QW:** Qwen3.6 32 IDs bit-identical to HO-007 on both builds.
- **Carried:** a **performance handoff** (the 0.88/0.30 gap, ~20× below Qwen3.6)
  and a **bugfix handoff** (the ds path's missing fit guard: `n_prompt +
  max_new > 4096` writes past the KV cache; not exercised here). The 4095 arm
  stays on the record as not measured.
- **Merge:** PR to `main`; Strata read-only at `3c2f89555`.
