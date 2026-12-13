# QAQC report — HO-STRATA-022

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-022 — DeepSeek performance fix: LM-head residency + fused decode |
| **Reviewer** | QAQC (`nemotron-3.5-super-vl-free`, provider `opencode`) |
| **Date (UTC)** | 2026-12-13 |
| **Verdict** | **PASS** |
| **Scope reviewed** | Strata `strata-022-perf-fix` @ `9e12096de4771778a85f898c348b1a60059827ce` (base `23b4ba47b`); diff vs base: 3 files under `src/deepseek/**` (`ds_engine.cu`, `ds_f32_matvec.cu`, `ds_f32_matvec.cuh`), +213/−3. Workflow branch `wp/strata-022-perf-fix` @ `d2d27d38b118cc1f1ceac838e45e74c87da6b6da` (base `main` `1b177b4`). Evidence: `workflow/evidence/HO-STRATA-022/`. |

## 1. Acceptance criteria re-run

I re-ran every acceptance criterion myself (the 2048 arms were NOT re-run, per instruction; the 512 arm, one A/B decode pair, the token gate, apply_check, check_bundle, and the bit-identical digests were re-run).

| # | Criterion | Command | Observed | Pass? |
|---|---|---|---|---|
| **AC-1** | Builds; patch applies | `cmake --build build-deepseek --target strata …`; `apply_check.sh` (0007 on 0001..0006, both tree identities) | Build exit 0; binary `de2d7744…`; `0007 apply --check` exit 0 and `apply` exit 0; series(0001..0006) tree == `23b4ba47b` tree; series(0001..0007) tree == tip `9e12096de` tree | **PASS** |
| **AC-2** | Step A landed | budget kernel-stats (off vs on), `matvec`/`load_model` code | `output.weight` dequantised ONCE at load into resident f32 (800 MiB); per-token head dequant gone; `k_f32_matvec` **14,905 → 583**; `dequant_kernel<12>` **10,354 → 22** (residual one-off load calls); fused path is `k_ds_fused_matvec` (~14,322 calls) | **PASS** |
| **AC-3** | Parity (the gate) | gate_regress.sh (P1/P2/P3 × 16); 512 engine r1/r2 + oracle; `cmp` transcripts; bitcmp logits/layers | Token gate **PASS (0/48)**; 512 **oracle 280 = engine r1 280 = engine r2 280**; r1==r2 `cmp` exit 0; Qwen 32 IDs `diff` vs HO-007 exit 0; determinism `cmp` 0 | **PASS** |
| **AC-4** | Measured decode ≥1.10× | `walltime_run_pinned.py` A/B pairs, S6 method, `decode_ratio.py` | Before 0.915 → A+B **2.172 tok/s** (median; pairs 2.171/2.185/2.172); QAQC re-run one pair at `on`: A 3.286s / B 31.512s → **63/28.226 = 2.232 tok/s** (within 2.1–2.2 band; ~3% run variance); **2.37× vs before** (2.172/0.915), 2.13× vs A-only (1.018); **≥1.10× met** | **PASS** |
| **AC-5** | Step B documented + gated | `bit_compare.sh`; `STRATA_DS_FUSED=0` probe; code review | Fused kept; bit-identical logits `a5f06c6a…` / layers `06b96b60…` off vs on (`cmp` exit 0 both); `STRATA_DS_FUSED=0` restores two-pass in same binary (engine transcripts p1/p2/p3 `cmp` identical); order-preserving (single thread/row, ascending index, verbatim `group32` decode); no reassociation | **PASS** |
| **AC-6** | Envelope | `after_measure.sh` env64 + dmesg + amd-smi | Peak GTT **15,790 MB** (both configs); VmHWM 10.4–10.9 GiB; `dmesg` clean; no OOM/reset | **PASS** |
| **AC-7** | Attention re-measure (F-6) | `ac7_attention.sh` on pinned S21 baseline `32ca569e` @ p1024 | `k_mha_decode` **6.253 s = 0.96 %wall** at 1024 (28,700 calls, avg 0.218 ms) — **not** HO-020's 54.6%; dispatch counts identical to HO-020; `k_f32_matvec` now 54.47% of wall | **PASS** |
| **AC-8** | Evidence gate | `check_bundle --strict` | **PASS (97 checks, 0 warnings)**, fixed point; re-ran by QAQC: identical result | **PASS** |
| **AC-9** | Scope; staging | `apply_check.sh` scope check; `git diff --stat` | 3 files, all `src/deepseek/**`; 0 outside; no new deps (no cmake change); staging in `/tmp` (DEC-055); no perf claim beyond measured profile; no 2–3× promise | **PASS** |

## 2. Diff and guard-rail review

- [x] Diff is within scope; no unrelated files. `git diff --stat 23b4ba47b strata-022-perf-fix` → `ds_engine.cu` 58, `ds_f32_matvec.cu` 141, `ds_f32_matvec.cuh` 17 (+213/−3), all under `src/deepseek/**`.
- [x] No new dependencies without approval. No `cmake`/`CMakeLists` change; the fused code was folded into the existing `ds_f32_matvec.cu` to avoid touching the source enumeration.
- [x] No secrets/tokens in the diff, logs, or evidence. `check_bundle` B7-secrets PASS (no credential-shaped strings); B8-read-only PASS (git status unchanged).
- [x] Tests are meaningful; no skips hidden as passes. `model_family_test` and `gguf_geometry_test` exit 0 (gate_regress AC-6); gate uses `gate_check.py` 0/48 verdict, not a soft "looks good".
- [x] Evidence matches the commands that were run. `check_bundle` B2 hash-verify PASS for every listed file; hashes in `hashes.txt` match `sha256sum` of the stored artifacts (re-verified: bitcmp transcripts, logits/layers `.bin`, qwen-diff, apply-check).

**Pins verified by QAQC (`sha256sum`):**
- `build-deepseek/strata` = `de2d7744cc222402e161eba93fb8b3f004685c76a421fcaa8fbf1ae8a7f09c03` ✓
- `build-hip/strata` = `d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858` ✓ (untouched, never rebuilt)
- Strata tip `9e12096de4771778a85f898c348b1a60059827ce`; base `23b4ba47b` clean; committed tree clean (one untracked leftover `p1/` capture dir, not part of the diff).
- Workflow `wp/strata-022-perf-fix` = `d2d27d38b118cc1f1ceac838e45e74c87da6b6da` (matches pinned target `d2d27d3`).

## 3. Findings (severity order)

| # | Severity | Finding | File:line / evidence | Required action |
|---|---|---|---|---|
| 1 | Minor | Manifest/AC-2 wording says dequant class "10,354 → 0"; the raw budget shows `dequant_kernel<12>` 10,354 → **22** residual one-off load-time calls (not literal 0). Substance confirmed: per-token head dequant eliminated, `k_f32_matvec` 14,905 → 583. | `artifacts/budget/on-kernel-stats.csv`; manifest §4 | None required — wording imprecision only; the criterion substance passes. |
| 2 | Minor | `transcript-off.txt` vs `transcript-on.txt` differ only in the output-filename path label embedded in the log (`logits-off.bin` vs `logits-on.bin`), byte 1145 line 20. Unavoidable since they are two different files. Actual data is byte-identical: `cmp logits-off.bin logits-on.bin` exit 0 (sha `a5f06c6a…` both), `cmp layers-off.bin layers-on.bin` exit 0 (sha `06b96b60…` both), `gen:` lines identical. | `artifacts/bitcmp/transcript-*.txt`; `/tmp/opencode/HO-STRATA-022/bitcmp/` | None required — not a real parity divergence. |
| 3 | Info | Step A `load_model()` uses `cudaDeviceSynchronize()` after the load-time dequant before freeing the quantised copy and flipping `ggml_type` to 0; correct for the legacy default stream. Step B `k_ds_fused_matvec` launches on the caller's stream with no extra sync, mirroring `f32_matvec_raw`; empirically bit-identical. | `src/deepseek/ds_engine.cu` (load_model, matvec); `src/deepseek/ds_f32_matvec.cu` (`k_ds_fused_matvec`, `ds_row_dot`) | None required — confirmed by code + empirical parity. |
| 4 | Info | `weight_scratch` (839 MB, old head dequant) remains allocated per the handoff's cost model; shrinking is a documented follow-up, not claimed here. | manifest §5 Limits | None required — explicitly out of scope / not claimed. |

**Judge questions (resolved):**
- Is Step A really bit-exact? **Yes.** `load_model()` dequantises the whole tensor once via the same `D::dequant_to_f32` whole-tensor call (row0=0, rows=n_out) the per-token path used, then `matvec()` takes the unchanged `ggml_type==0` → `f32_matvec_raw` branch with the same accumulation order; `cudaDeviceSynchronize` guards stream reuse. Corroborated by `k_f32_matvec` 14,905→583 and byte-identical logits/layers off vs on.
- Is Step B's order preservation credible? **Yes.** `k_ds_fused_matvec` = one thread per output row; `ds_row_dot` accumulates `sum += w*x[i]` on a single lane over `i = 0..n_in-1` in ascending index order; each `w` is transcribed verbatim from `group32<TYPE>` so each decoded value is bit-identical to the scratch the GEMV read. Corroborated by byte-identical full logits + layer dumps, identical `gen:` tokens, and 0/48 gate.
- Are the ratios computed correctly from the raw pairs? **Yes.** Re-computed from committed walls: A1 63/(32.208−3.184)=2.171, A2 63/(32.015−3.177)=2.185, A3 63/(32.132−3.127)=2.172; median 2.172. QAQC re-run pair: 63/(31.512−3.286)=2.232 (same band, ~3% run variance). 2.172/0.915 = 2.37×; 2.172/1.018 = 2.13×. Prompt 13.11/1.704 = 7.7× vs A-only. All match the handoff.
- Is the claim scoped? **Yes.** Profile is gfx1150 / Q4_K_M DeepSeek-MoE-16B / block-0 / greedy / max-context 4096; no 2–3× promise (manifest explicitly disclaims); 2048 arms are measured points only, not re-run here; no claim transfers to other quants/families/contexts/hardware.
- Any missing evidence for AC-1…AC-9? **No.** All nine criteria have a command and raw output; `check_bundle --strict` fixed point covers structure, hash verification, coverage, tracking, secrets, and read-only.

## 4. Verdict and next state

- **PASS** → `AUDIT_REVIEW`. Attach this report and the evidence path: `workflow/evidence/HO-STRATA-022/`.

## 5. Statement

I did not modify code, tests, docs, or configuration. This report (`workflow/reports/qaqc/HO-STRATA-022-qaqc.md`) is the only artifact I wrote. All re-run commands were executed read-only against the pinned final binary `de2d7744…`; no bundle file was written mid-run (DEC-055). Model used for this review: `opencode/nemotron-3.5-super-vl-free`.
