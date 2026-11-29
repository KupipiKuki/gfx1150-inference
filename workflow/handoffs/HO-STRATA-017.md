# HO-STRATA-017 — DeepSeek S6/S7: baseline, GTT/`dmesg` envelope, HO-007 regression

| Field | Value |
|---|---|
| **ID** | HO-STRATA-017 |
| **Type** | ARCHITECT_TO_CODER |
| **State** | **READY** (2026-11-29) — measurement handoff; no engine change |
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
- **Decode:** prompt P1 (`549,6077,280,7239,317`), **64 greedy tokens**
  (`--max-new 64`), warm-up run discarded, then **3 measured runs**. Record the
  engine's own `prompt … tok/s` and `generated … tok/s` lines; report the
  **median** and the three raw values.
- **Prompt:** the same P1 prefix extended to **512 / 2048 / 4096 tokens** with a
  fixed, reproducible pattern; generate 1 token and record the prompt tok/s.
  Commit the generator and the three token files (or their hashes). The same
  token sequence must be used for every run.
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
| **AC-3** | Decode baseline | 3 measured runs after a discarded warm-up | three raw values + median, each citing the run log |
| **AC-4** | Prompt baseline | 512 / 2048 / 4096-token prompts, 1 generated token | three prompt tok/s values, same token files, generator committed |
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

- [ ] AC-1…AC-10 run; raw output in `test-output.txt`
- [ ] Decode median + three raw values; prompt 512/2048/4096; GTT/RSS peak;
      `dmesg` before/after
- [ ] Qwen 32 IDs identical on **both** builds
- [ ] `check_bundle --strict` PASS with the fixed point
- [ ] Strata tree clean at `3c2f89555`; `build-hip` untouched
- [ ] `CODER_DONE`; the `CODER_TO_QAQC` record attached

## 10. Signatures

| Role | Name/agent | Date | Decision |
|---|---|---|---|
| Sender (Architect) | `architect` (`opencode-go/deepseek-v4.1-flash`) | 2026-11-29 | **READY** |
| Receiver (Coder) | `coder-primary` (`alibaba-token-plan/qwen3.8-flash`) | | |

## 11. Log

- 2026-11-29 Architect: created `READY`. S5 signed the support claim; S6 measures
  the first baseline and the envelope, and re-proves HO-007 bit-identical. No
  target number: a baseline is a measurement, not a promise.

## 12. Task map after this handoff

| Stage | Handoff | Gate | State |
|---|---|---|---|
| **S6/S7** | **this file** | baseline + GTT/`dmesg` envelope + HO-007 bit-identical | **READY** |
| OLMoE | HO-STRATA-018 | tokenizer pre-tokenizer + family path (DEC-032) | held |

## 13. CODER_TO_QAQC record

| Field | Value |
|---|---|
| From → To | Primary Coder → QAQC |
| Date (UTC) | |
| Branch (workflow) | `wp/strata-017-s6-envelope` |
| Strata | read-only `3c2f89555` |
| Evidence | `workflow/evidence/HO-STRATA-017/` |
| Gate results | |
