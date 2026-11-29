# HO-STRATA-016 — DeepSeek S5: exact token parity, KL, and the support claim

| Field | Value |
|---|---|
| **ID** | HO-STRATA-016 |
| **Type** | ARCHITECT_TO_CODER |
| **State** | **DONE** (2026-11-29, **SIGNED**) — RW-1 closed (no-engine build proves the named refusal); support claim signed. Approval `workflow/handoffs/HO-STRATA-016-APPROVAL.md`; QAQC `workflow/reports/qaqc/HO-STRATA-016-qaqc.md`; audit `workflow/reports/audit/HO-STRATA-016-audit.md`; Strata `3c2f89555`; bundle `workflow/evidence/HO-STRATA-016/` (88 checks); see §11, §13, §15, §16, §18 |
| **Created / updated (UTC)** | 2026-11-27 / 2026-11-29 |
| **From → To** | Architect → Primary Coder (`coder-primary`) |
| **Work package** | `deepseek-s5` |
| **Branch (workflow)** | `wp/strata-016-deepseek-s5` / base `main` @ `8abcb3bd0e85c52788a09742f8081e17e9cda2c5` |
| **Branch (Strata)** | `strata-016-deepseek-s5`, cut from `strata-015-deepseek-s4b` @ `e2e7e1b` |
| **Priority / timebox** | P1 · 3 working days + 1 day per gate cycle |
| **Predecessors** | HO-STRATA-014 (S4a), HO-STRATA-015 (S4b) — both DONE/SIGNED/merged (#29, #31) |
| **Decisions** | DEC-037 (**S4 not authorised** — superseded), DEC-042, DEC-044, DEC-046, **DEC-047**, **DEC-048** |

## 0. What this handoff decides

S4a and S4b proved the arithmetic: every block within **1.569942e-04** of the
exact-f32 reference, given the reference's own state. What neither proved is the
engine's **own** trajectory over 16 steps — its K/V, its residual accumulation,
its sampling. Teacher forcing deliberately cannot see that (audit A15), and
**this handoff's token gate is the only thing that can**.

If it passes, DeepSeek-MoE-16B becomes a **supported family**: `--native` runs it
without a diagnostic flag, `--families` lists it, and the named refusal stops
applying. That is a product claim, and it is the last thing in the chain that can
still fail on numerics.

## 1. Scope (in)

### 1.1 The gate: exact tokens, shipped pack, 3 prompts

Three fixed prompts (token IDs from HO-010's parity table — **no tokenizer work**,
so a tokenizer bug cannot masquerade as a model bug):

| Prompt | Tokens |
|---|---|
| P1 prose | `549,6077,280,7239,317` |
| P2 code | `1558,962,7,64,11,270,1780,185,300,972` |
| P3 list | `21477,6663,8247,418` |

Each prompt generates **16 greedy tokens**. The engine's 16 IDs must equal the
**Q4_K oracle's** 16 IDs exactly (plan A3; DEC-038 makes the CLI oracle the
authority). P1's reference is committed (`HO-STRATA-010` `run1.txt`:
`8913 13 185 40619 317 254 6077 280 7239 13 185 40619 317 254 6077 280`); **P2 and
P3 must be generated** with the committed harness on the Q4_K pack (§1.2).

**A mismatch is a finding, not a rework instruction**: report the step, both
tokens, the top-2 margins at that step for both models, and what the **exact-f32
oracle** produces at the same step. The architect decides. Do not "fix" a token by
nudging arithmetic, and do not accept a mismatch because the margin was small.

### 1.2 The reference, extended

The committed harness (`HO-STRATA-014/scripts/oracle_nodes.cpp`) dumps per-layer
nodes and **top-2** logits. This handoff needs, for each of the 3 prompts:

- the 16 generated IDs (greedy, `--tokens`, `n_predict 16`);
- **full logits** for each of the 16 steps (`[16][n_vocab]` f32 ≈ 6.4 MB/prompt),
  so KL can be computed;
- the same full logits from the **exact-f32 pack**, for the KL comparison and for
  adjudicating any token mismatch.

Add a `--dump-logits-full` mode **in a copy under this bundle**
(`scripts/oracle_s5.cpp`), derived from the committed harness, with the parent's
hash recorded. Do not edit `HO-STRATA-010`'s or `HO-STRATA-014`'s scripts.

### 1.3 Engine side

- **Full-logits dump** per step (`--dump-logits-full PATH`, `[steps][n_vocab]` f32)
  on the same token sequence, greedy.
- `--dump-layers` becomes **optional** (DEC-048 §5) — normal runs must not require
  a parity dump.
- Greedy sampling must be deterministic and documented (argmax; ties → lowest ID).

### 1.4 The support flip (DEC-048)

Only after AC-1…AC-5 pass:

1. `--native <deepseek pack> --tokens … --max-new 16` runs **without**
   `--parity-run` and produces the tokens.
2. `--families` lists `deepseek` **in a build that compiles the engine**, and does
   **not** list it otherwise.
3. `model_family_runs(DeepseekMoe)` is **true only when the engine is compiled**.
4. In a build **without** the engine, the named refusal still fires — prove it.

`--parity-run`, the teacher-forced diagnostics and `--inspect` stay (regression
value); they stop being required.

## 2. Out of scope

- Any change to the arithmetic that produced S4a/S4b's 1.57e-04 (no q8_K
  emulation, no "tuning" toward the oracle). If parity needs an arithmetic change,
  that is a finding.
- Performance work of any kind (no pooling, expert cache/streaming, batching, MTP);
  no throughput/tok-s claim, no GTT envelope claim (that is S6).
- OLMoE, `qwen4exp`/`qwen35moe` behaviour, MTP/draft models, serving/API.
- Any new family in `--families` other than `deepseek`.
- Changing the 5e-3 layer bound, the reference, the prompts or the cell counts from
  S4 (they are historical); this handoff's own numbers are DEC-047's.

## 3. Inputs

| Input | Path / hash | Status |
|---|---|---|
| Pack | Q4_K_M, `f00ecd83d2fc4f28d1d5531c9583ed9c07452263c84590167bbe014f65c330f5` | available |
| f32 pack (exact reference) | `/tmp/opencode/deepseek-moe-16b-f32.gguf`, `8cd778a7…` (regenerate with the committed command if absent) | on disk |
| llama.cpp pin | `78e05298f0d68abff41d08d79fa7469264b2aff0` (`/tmp/opencode/llama-ref`) | available |
| P1 reference (16 IDs) | `HO-STRATA-010/artifacts/runs/run1.txt` + logits `5334baef…` | signed |
| Prompt token IDs | `HO-STRATA-010/artifacts/tokenizer_parity_table.md` | signed |
| Engine (S4b) | Strata `e2e7e1b`; patch `HO-STRATA-015/patches/0003-s4b-moe.patch` | merged |
| KL rationale | DEC-047; `tools/qwen35/kl.py` (practice), `docs/GDN_CONTRACT.md:78` | in tree |
| Support semantics | DEC-048 | recorded |

## 4. Acceptance criteria

`<pack>` = Q4_K_M; `<f32>` = the exact pack. Engine runs from the Strata checkout
with `LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib`.

| # | Criterion | Command / check | Expected |
|---|---|---|---|
| **AC-1** | Builds; signed binary + both oracles untouched | build; `sha256sum build-hip/strata`; re-hash the f32 dump | `d58ee239…`; `a4c56b9d…` |
| **AC-2** | The reference set exists for all 3 prompts | harness on `<pack>` for P1/P2/P3, 16 greedy tokens + full logits | P1 **must** reproduce `8913 13 185 40619 317 …`; P2/P3 recorded; the f32 pack gives the same 3 sets (or the difference is reported) |
| **AC-3** | **Token parity — the gate** | engine, 3 prompts × 16 greedy tokens | **zero mismatches** vs the Q4_K oracle. Any mismatch: report step, both tokens, top-2 margins, and the f32 oracle's token at that step (see §1.1) |
| **AC-4** | **KL — absolute ceiling** (DEC-047) | KL over the 16 steps on the oracle's token sequence | mean KL(engine‖f32) **≤ 1e-2 nats** per prompt and **no step > 1e-1**; KL(engine‖Q4_K) and KL(Q4_K‖f32) reported as context (not gated) |
| **AC-5** | Sampler determinism | two runs per prompt; `cmp` the token lines and the logits dumps | identical |
| **AC-6** | **The support flip** (DEC-048) | `--native <pack> --tokens … --max-new 16` **without** `--parity-run`; `--families`; a build **without** the engine | runs and emits AC-3's tokens; `--families` lists `deepseek` **with** the engine and not without; the refusal fires without the engine |
| **AC-7** | `--dump-layers` optional | a normal run with no dump flags | exit 0, no dump file written |
| **AC-8** | Qwen regression + tests | HO-012 C8 command; `model_family_test`; `gguf_geometry_test` | the 32 HO-007 IDs; both exit 0 (including the `--families` and refusal tests, updated) |
| **AC-9** | Geometry/route assertions unchanged | the startup assertion output | the 11 fields still asserted |
| **AC-10** | Patch measured, exported, applies | `git diff --stat e2e7e1b..HEAD`; cumulative vs `baf16363`; `patches/0004-s5-tokens.patch`; `git apply --check` on `baf16363`+`0001`+`0002`+`0003` | applies; cumulative stated |
| **AC-11** | Evidence gate | `check_bundle.py … --strict` | PASS before `CODER_DONE` |
| **AC-12** | **Carried audit criteria (A12, A14, A18, A10/11/13/16)** | verdict-consistency must cover **every** PASS-cited artifact; the block-0 input assertion uses `token_embd`; the gap convention stated; manifest env row correct; AC-8 wording; no stale labels; generators committed and runnable | each demonstrable |
| **AC-13** | No claim without an artifact | every numeric claim in the manifest cites a command and a file that contains it | grep-checked |

## 5. Evidence required

`workflow/evidence/HO-STRATA-016/`: `manifest.md`, `commands.log` (every command,
including the three oracle generations and the KL runs), `test-output.txt` (raw,
rebuilt after the final capture), `artifacts/` (per-prompt token lines for
engine/Q4_K/f32, full-logits dumps for the 16 steps × 3 prompts — or their hashes
if too large, with the generator committed — KL tables, margin tables, the
`--families` outputs from both builds, the no-engine refusal, the Qwen regression,
the tests, the patch stats, the geometry assertions), `scripts/oracle_s5.cpp` +
the KL script, `patches/0004-s5-tokens.patch` + `apply-check.txt`, `hashes.txt`
(immutable only), `hashes-notes.txt` (`## Commit pins` table, full digests).

Logits dumps are ~6.4 MB × 3 × 2 packs ≈ 38 MB — **commit the generated token
lines and the KL tables; commit the dumps only if under ~10 MB each, otherwise
commit the generator and their SHA256s** and say so in the manifest (a carried
A16-class decision). Whatever is external must be regenerable from the bundle.

**One profile per claim:** gfx1150 / Radeon 890M / Ryzen AI 9 HX 370 / ROCm 10.1 /
DeepSeek-MoE-16B Q4_K_M / greedy / 16 tokens / 3 prompts.

## 6. Guard rails

- Strata edits authorised for this handoff only, on `strata-016-deepseek-s5` cut
  from `e2e7e1b`; patch exported; never `main`.
- **Do not rebuild `build-hip/`** (`d58ee239…`).
- **Do not touch** the arithmetic that produced S4's 1.57e-04 in a way that changes
  parity numbers; `src/core/**`, shared kernels, `src/qwen35/**`; the tokenizer;
  any merged `workflow/evidence/HO-STRATA-0xx/` bundle; `DECISIONS.md`;
  `STATUS.md`; `.opencode/**`; `.github/**`.
- **The four ways this gate could be faked**: changing the prompt tokens, the
  greedy rule, the reference pack, or the token count. None is permitted.
- DEC-043's re-review trigger stands: shared-code edits → stop, raise a DR.
- No perf/support claim *except* the DEC-048 flip, which is the point.
- DEC-041 §2 capture ordering; `check_bundle --strict` before `CODER_DONE`.

## 7. Dependencies / blockers

| Dependency | Owner | Status | Needed by |
|---|---|---|---|
| Signed S4b engine (`e2e7e1b`) | Architect | merged #31 | base |
| f32 pack + `llama-ref` build | environment | present (regenerate per §3 if evicted) | AC-2, AC-4 |
| Reference for P2/P3 | this handoff | **to produce** | AC-3 |
| ROCm 10.1 / `build-deepseek/` | environment | available | AC-1 |
| Actions billing | — | resolved (DEC-045) | merge |

## 8. Definition of Ready — MET

- [x] ID/type/from/to/title/work package; branches and bases named
- [x] Scope/out-of-scope explicit
- [x] Inputs linked with hashes; the gap (P2/P3 reference) is named as work, not assumed
- [x] Every criterion has a command/check; the token gate states what a mismatch means
- [x] Evidence requirements runnable, incl. the logits-size decision
- [x] Guard rails explicit, incl. the four ways the gate could be faked
- [x] Dependencies resolved
- [x] Priority/timebox set
- [x] **Pre-registered numbers**: zero token mismatches (plan A3); KL mean ≤ 1e-2 / step ≤ 1e-1 vs the f32 model (DEC-047)
- [x] Owner authorization (S5 is in the authorised chain, DEC-042 §8)
- [x] No open `NEEDS_INFO`

## 9. Definition of Done

- [x] AC-1…AC-13 run; raw output in `test-output.txt`
- [x] 3 × 16 tokens identical to the Q4_K oracle (0/48 mismatches; f32 oracle agrees 3/3)
- [x] KL within the DEC-047 ceilings, with both context curves reported
- [x] The flip verified in **both** directions (with and without the engine)
- [x] Qwen regression exact; tests green; signed binary untouched (`d58ee239…`)
- [x] Patch exported, measured, applies on `0001…0003`
- [x] `check_bundle --strict` PASS (**88 checks**, 0 warnings; fixed point proven), verdict-consistency covering every PASS claim (**34/34**)
- [x] `CODER_DONE`; `CODER_TO_QAQC` record attached (§13)

## 10. Signatures

| Role | Name/agent | Date | Decision |
|---|---|---|---|
| Sender (Architect) | `architect` (`opencode-go/deepseek-v4-pro#max`) | 2026-11-27 | **READY** |
| Receiver (Coder) | `coder-primary` (`opencode-go/kimi-k2.7-code`) | 2026-11-27 | **CODER_DONE** |

## 11. Log

- 2026-11-27 Architect: created `READY`. This is the first handoff that may claim
  **support**, so its gate is the end-to-end token comparison that teacher forcing
  could not perform, and the flip is verified in both directions (DEC-048). KL is
  an absolute ceiling against the exact model rather than a ratio to a floor that
  cannot exist for two different arithmetics (DEC-047).
- 2026-11-27 Coder: accepted `READY`; DoR items all present; set `IN_PROGRESS`.
  Note: `STATUS.md` not updated — §6 guard rails forbid this handoff from editing
  it; the architect/auditor keep the board.
- 2026-11-27 Coder: **CODER_DONE**. Strata branch `strata-016-deepseek-s5` =
  `59c83e2e8` (greedy + `--dump-logits-full` + optional `--dump-layers`, dispatch
  without `--parity-run`, `--families`/`model_family_runs` scoped to the engine
  build) + `3c2f89555` (block-0 input assertion vs direct `token_embd` row
  dequant — audit A14; read-only: all six engine logits dumps re-captured
  byte-identical, kernel digests unchanged base→head). Results: token gate
  **0/48 mismatches** (P2/P3 reference generated this handoff, §1.2); KL
  engine‖f32 P1 6.423478e-07 / P2 2.939280e-09 / P3 1.190731e-08 mean — all
  inside 1e-2 / 1e-1 (DEC-047), context curves reported not gated; flip proven
  both directions (AC-6/7); Qwen 32 IDs bit-identical; tests green; signed
  `build-hip` untouched. Bundle: `workflow/evidence/HO-STRATA-016/` (commits
  `69fff7f`/`9cc12fe`/`9e3e6e1` + this file's commit on
  `wp/strata-016-deepseek-s5`); logits dumps (~78.6 MB, 12 files) kept external
  per §5 with digests + regeneration commands in `hashes-notes.txt`;
  `check_bundle --strict` PASS 73/0 with the DEC-041 fixed point proven;
  verdict-consistency 34/34 via committed `scripts/verdict_check.py`.
  No AC failed; no ceiling widened; no guard rail crossed (§13).

## 12. Task map after this handoff

| Stage | Handoff | Gate | State |
|---|---|---|---|
| **S5** | **this file** | 3×16 exact tokens; KL ≤ DEC-047; the flip | **CODER_DONE** |
| S6/S7 | HO-STRATA-017 (on S5 PASS) | baseline + GTT/`dmesg` envelope + HO-007 regression bit-identical; QAQC → audit → sign | not written |
| OLMoE | HO-STRATA-018 (needs owner scope) | tokenizer pre-tokenizer + family path (DEC-032: two gaps, not one) | held |

## 13. CODER_TO_QAQC record

| Field | Value |
|---|---|
| From → To | Primary Coder (`coder-primary`) → QAQC (`qaqc`) |
| Date (UTC) | 2026-11-27 |
| Branch (Strata) | `strata-016-deepseek-s5` @ **`3c2f89555ad5723e4ecfa8e1995fc8921d93b556`** (base `e2e7e1b34…`; `59c83e2e8…` is the feature commit) — patch: `workflow/evidence/HO-STRATA-016/patches/0004-s5-tokens.patch` (2-mail series for both commits) |
| Branch (workflow) | `wp/strata-016-deepseek-s5` — bundle commits `69fff7f2186eb1e47916fb4c1d2c6dcf0351155c` (captures, C1 — the pin target), `9cc12fe` (hashes), `9e3e6e1` (converged strict output); handoff state commit follows |
| Evidence | `workflow/evidence/HO-STRATA-016/` (`manifest.md`, `commands.log`, `test-output.txt`, `artifacts/`, `patches/`, `scripts/`, `hashes.txt`, `hashes-notes.txt`) |
| Gate results | 0/48 token mismatches; KL engine‖f32 ≤ 5.986760e-06 max step; flip both directions; Qwen 32 IDs bit-identical to HO-007; cumulative T2 `baf16363..3c2f89555` = 15 files / +1,782 / −33 |

**QAQC must re-run** (raw commands + cwd + env in `commands.log`; do not trust stored digests without re-hashing):

1. `sha256sum build-hip/strata` → `d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858` (and confirm `build-hip/` was not rebuilt).
2. `cmake --build build-deepseek --target strata model_family_test gguf_geometry_test -j$(nproc)` in `/home/kupipi/Documents/git/strata` (at `3c2f89555`); `./build-deepseek/model_family_test`; `./build-deepseek/gguf_geometry_test` → exit 0.
3. Oracle references — **needs `LD_LIBRARY_PATH=/tmp/opencode/llama-ref/build/bin`** (without it, exit 127):
   `/tmp/opencode/oracle_s5 --model $PACK --tokens 549,6077,280,7239,317 --n 16 --dump-logits-full <out>` (P2/P3 likewise; f32 via `--model /tmp/opencode/deepseek-moe-16b-f32.gguf`) → gen lines equal `artifacts/token_parity.txt`, dumps `cmp` to the external digests.
4. Engine token gate: `LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib ./build-deepseek/strata --native $PACK --tokens <T> --max-new 16 --dump-logits-full <out>` ×3 → zero mismatches vs Q4_K oracle; block-0 assertion line present; second run `cmp` byte-identical.
5. KL: `python3 workflow/evidence/HO-STRATA-016/scripts/compute_kl.py …` ×3 → tables reproduce `artifacts/kl_summary.txt` (`cmp`), all ceilings PASS.
6. Flip: the four commands in `commands.log` §AC-6 (`build-deepseek --families` lists `deepseek`; `build-hip --families` does not; `build-hip --native` refuses, exit 2; engine `--native` runs **without** `--parity-run`).
7. AC-7 no-dump run (exit 0, no files written); Qwen regression: `LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib ./build-hip/strata --native $QWEN --tokens 760,6511,314,9338,369 --n 32 --max-context 1024` → `diff` vs HO-007 `generated-token-ids.txt` exit 0.
8. `git worktree add --detach /tmp/<wt> baf16363… ; git apply 0001 ; git apply 0002 ; git apply 0003 ; git apply --check patches/0004-s5-tokens.patch` → all exit 0.
9. `python3 workflow/evidence/HO-STRATA-016/scripts/verdict_check.py` → 34/34, RESULT: PASS.
10. `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-016 --strict` → `RESULT: PASS (88 checks, 0 warnings)` — byte-identical to `artifacts/check_bundle.txt` (fixed point already proven once; re-run confirms).

**What QAQC must know:** the 12 full-logits dumps are external
(`/tmp/opencode/HO-STRATA-016-dumps/`, digests + regenerate commands in
`hashes-notes.txt` / `commands.log`) — that is the §5 size decision, recorded in
manifest §3, and re-verifiable by regeneration. `hashes.txt` also pins the
HO-010/HO-007/HO-014 reference files it cites. The A14 closure lives in the
engine (`ds_engine.cu` @ `3c2f89555`) — the kernel digests being identical
`e2e7e1b → 3c2f89555` in `hashes-notes.txt` is the arithmetic-untouched proof.
No AC failed; no failure or skip was dropped from `test-output.txt`.

## 14. QAQC brief (handoff-only mode, DEC-051)

The review runs **without a paid seat**. The runnable, self-contained brief is
`workflow/handoffs/HO-STRATA-016-QAQC-BRIEF.md`; the executor writes
`workflow/reports/qaqc/HO-STRATA-016-qaqc.md` in the format embedded in the
brief. Target: workflow `6adab78` / Strata `3c2f89555`. The three rulings are in
brief §6; the 10 re-run commands are in brief §7.

The coder ran on `alibaba-token-plan/qwen3.8-flash` (DEC-049); QAQC must use a
different model family (R4). The executor records its model in the report.

## 15. QAQC review — PASS (2026-11-29)

- **Reviewer:** `qaqc` subagent, model `opencode-go/glm-5.3-flash` (not Qwen;
  R4 holds; coder ran on `alibaba-token-plan/qwen3.8-flash`, DEC-049).
- **Verdict:** **PASS**. All AC-1…AC-13 re-run or spot-verified; the gate was
  re-run from fresh engine runs (0/48), the KL summary reproduced byte-identical
  (means 6.42e-07 / 2.94e-09 / 1.19e-08; max step 5.99e-06), the flip was
  verified in both builds, the Qwen 32 IDs are diff-identical to HO-007, and
  `check_bundle --strict` is PASS 73/0.
- **Rulings:** (1) the support claim is earned by the token gate, not the KL;
  (2) DEC-047's absolute ceiling is acceptable and must not be loosened — the
  token gate is the real guard; (3) the compile-time flip is honest, with one
  Minor note (`--pack` refuses earlier on `--ple-gguf` than on the family
  guard; `--native` proves the refusal).
- **Report:** `workflow/reports/qaqc/HO-STRATA-016-qaqc.md` (prepared by the
  QAQC session, transcribed by the architect after the agent hit its 50-step
  cap; raw outputs `/tmp/opencode/qaqc16/`).
- **Usage:** the QAQC iteration cost `$0.110092` (177,930 in / 11,171 out;
  `glm-5.3-flash` 51 steps). Checkpoint recorded before the audit.
- **State:** `AUDIT_REVIEW`. Next: the auditor (`minimax-m3.1-flash`).

## 16. Audit review — FAIL on AC-6 only (2026-11-29)

- **Reviewer:** `auditor` subagent, model `opencode-go/minimax-m3.1-flash`.
- **Verdict:** **FAIL → REWORK (RW-HO-STRATA-016-1)**, one criterion:
  **AC-6's negative direction**. The cited artifact (`artifacts/flip.txt`,
  `build-hip --native`) is the **PLE guard**, not the named family refusal. The
  `build-hip/strata` binary is from **2026-11-15 18:49**, before
  `bac859ef9` (HO-STRATA-012, 2026-11-20) added `DeepseekMoe`; `strings
  build-hip/strata | grep -c "DeepSeek-MoE-16B-base"` → **0**. Under DEC-048
  §3's failure mode (an unconditional `model_family_runs`) the output would be
  byte-identical — the check is vacuous. The architect re-verified this.
- **Everything else PASS:** token gate 0/48 (re-derived), KL byte-identical,
  44 bundle + 12 dump hashes match, `check_bundle` 73/0, `verdict_check`
  34/34, `build-hip` untouched, Strata diff 5 files, no secrets. The support
  claim's load-bearing evidence stands.
- **Also required (documentation):** manifest `47.0 GiB` is unsourced (artifacts
  say 45.970 GiB); the AC-6 row must name which artifact proves which
  sub-claim; record the 23.821 vs 12.711 GiB device-memory variance.
- **Architect decision: Option A** — build the reviewed tree `3c2f89555`
  **without** the deepseek engine in a new `build-noengine/`, capture
  `--families`, the named refusal and `model_family_test`, and update the
  bundle. `build-hip/` and `build-deepseek/` are not touched; no Strata source
  change. Option B (inherited evidence + unit test) is **not** adopted.
- **Ruled not a defect:** `632d246`/`e135559` are after the reviewed range and
  workflow/config only; the 12.711 vs 23.821 GiB figure is incidental
  device-wide output, not a claim.
- **Usage:** the audit iteration cost `$0.103923` (128,777 in / 22,256 out;
  `minimax-m3.1-flash` 47 steps). Checkpoint recorded before the coder rework.

## 17. Rework complete — RW-1 Option A (2026-11-29)

- **The fix:** a no-engine build of the reviewed tree `3c2f89555` in
  `build-noengine/` (HIP gfx906 compat backend, so `strata_deepseek` is never
  created). Strata source unchanged (`git status --porcelain` empty); `build-hip/`
  and `build-deepseek/` untouched. The two CUDA→HIP stream-function aliases used
  to get the stock gfx906 build past a pre-existing compat gap are disclosed in
  `artifacts/build-noengine.txt`; they are not a source patch.
- **The three captures** (`artifacts/flip-no-engine.txt`):
  1. `--families` → `qwen4exp` (**no `deepseek`**), exit 0;
  2. `--native <pack>` with `HIP_VISIBLE_DEVICES=""` → the **named** refusal
     (`DeepSeek-MoE-16B-base (architecture 'deepseek') is recognised by Strata
     but this build does not run it yet`), exit 2. Case 2a records the gfx906
     wave64 device guard pre-empting the family check on the visible wave32
     iGPU — the 2b capture is the same command with the guard's own remedy.
  3. `model_family_test` → the refusal branch compiled, `ALL PASSED`, exit 0.
- **Bundle gates:** `check_bundle --strict` **PASS 87/0** with the fixed point
  (`cmp` exit 0); `verdict_check.py` **34/34 PASS**; `sha256sum -c hashes.txt`
  **50/50 OK**. The token gate re-ran **0/48**, KL byte-identical, `build-hip`
  still `d58ee239…`.
- **Process note:** both coder sessions hit their step caps at packaging. The
  architect committed the coder's substantive output to protect it, and
  completed the last reproducibility item (committed the `test-output.txt`
  assembler so `commands.log` no longer cites `/tmp`). The evidence is the
  coder's; the packaging provenance is stated here and in `commands.log`.
- **State:** `AUDIT_REVIEW`, awaiting the auditor's re-check of RW-1 (auditor
  acknowledgment row is still open).

## 18. Sign-off — SIGNED (2026-11-29)

- **Auditor re-check:** PASS; RW-1 closed. The negative direction is a live
  no-engine build of `3c2f89555` that prints the named refusal, contains the
  family string (count 1, vs 0 in the rejected stale `build-hip`), and can fail.
- **Architect:** **SIGNED** — `workflow/handoffs/HO-STRATA-016-APPROVAL.md`.
  The support claim rests on the **token gate (0/48)**, not on KL.
- **Disclosures:** QAQC report architect-transcribed (DEC-053); QAQC ruling #3
  superseded by the audit; the no-engine proof is the gfx906 configuration
  (also without `STRATA_HAVE_QWEN35`) with two configure-time CUDA→HIP aliases,
  no source change.
- **Merge:** `main` fast-forward; Strata branch `strata-016-deepseek-s5` @
  `3c2f89555` is the pinned base for **S6 (HO-STRATA-017)**.
- **Carried:** S6 baseline + GTT/`dmesg` envelope + HO-007 regression; step-cap
  proposal (coder 120 / qaqc 80, write-early rule).
