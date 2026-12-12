# 14 — Local agent seats: coder, QAQC and audit without weekly allotments

**Date:** 2026-11-28
**Status:** assessment — **owner decision required** on the seat map (§6) and the
pilot scope (§8). Not an implementation commitment.
**Trigger:** the paid seats ran out of credit mid-project. QAQC failed with
`Insufficient balance`; the auditor was on the same account. The architect seat
ran `opencode-go/deepseek-v4.1-flash`, the auditor's model at the time; the
shared `deepseek` family was covered by WAIVER-001, not a new violation. (An
earlier draft said "free endpoint"; that was wrong.)
**Scope:** which host runs which model for the four agent seats, what the
engine can and cannot serve, and what Project Maya contributes.

---

## 1. The problem, stated honestly

The workflow assumes five funded seats. When the balance is exhausted:

- QAQC and the auditor stop, and a handoff parks at `CODER_DONE` (S5, DEC-050).
- The architect falls back to a free model, which breaks the family separation
  the workflow rests on.
- The owner cannot simply "run it again next week": the gate, not the work, is
  what failed.

There are two distinct responses and they must not be conflated:

1. **Productivity:** keep the seats running at zero or low cost (free API tier,
   a local server, or expiring credits).
2. **Dogfooding:** make the gfx-inference/Strata engine good enough to serve
   the seats itself. That is a development goal with its own gate (§3).

This note covers both, and keeps them separate.

---

## 2. Verified inventory (2026-11-28)

### 2.1 Hosts

| Host | CPU / GPU | Memory | Engine status | Role in this plan |
|---|---|---|---|---|
| **gfx1150** (this box) | Ryzen AI 9 HX 370 / Radeon 890M (`gfx1150`) | 91.94 GiB, 45.92 GiB GTT | Strata `build-hip` signed (`d58ee239…`), `build-deepseek` (S5) | development, dogfood, S6/S7 envelope |
| **128 GB box** | Ryzen AI Max 395-class (`gfx1151`) | 128 GB unified | stock Strata path; llama.cpp not built | **coder + QAQC host** |
| **64 GB box** | Ryzen AI Max 385-class (`gfx1151`) | 64 GB unified | stock Strata path; llama.cpp not built | second seat / overflow |

All three are `gfx1151`-class except the dev box. That matters: the same engine
and the same model files run on both large boxes.

### 2.2 Models on disk

| Model | Size | Architecture | Engine that runs it |
|---|---:|---|---|
| **Qwen3-Coder-Next Q4_K_M** | **49.96 GB** | `qwen3next` (48 layers, 512 experts, 2 KV heads) | **llama.cpp only** |
| Qwen3.6-35B-A3B UD-Q4_K_XL | 22.9 GB | `qwen35moe` | Strata **and** llama.cpp |
| Qwen3.8-Flash-Next (Coder IQ1_M) | ~30 GB (not downloaded) | `qwen4exp` | Strata |
| DeepSeek-MoE-16B Q4_K_M | ~10 GB | `deepseek` | Strata (S5, in progress) |
| Mistral-7B, OLMoE-1B-7B, TinyLlama | 0.7–4.4 GB | `llama`, `olmoe` | llama.cpp |

Qwen3-Coder-Next is **already fully downloaded** (107 GB HF cache: Q4_K_M plus
UD-Q6_K shards); the Q4_K_M file is 49.96 GB.

### 2.3 The support gate — the decisive finding

`strata --families` on this host:

```text
build-hip       qwen4exp qwen35moe
build-deepseek  qwen4exp qwen35moe deepseek
```

`include/strata/artifact/model_family.hpp` recognises three architectures and
refuses anything else with `model_family_not_supported`. **`qwen3next` is not
one of them.** Qwen3-Coder-Next, Devstral and Inkling2 all fall outside the
current engine.

llama.cpp (the pinned reference at `78e05298…`) *does* carry them:
`qwen3next` in `src/llama-arch.cpp`, `src/models/inkling2.cpp`,
`models/templates/unsloth-mistral-Devstral-Small-2507.jinja`. But the local
build is **CPU-only** (`GGML_CUDA=OFF`, no HIP/Vulkan) and has **no
`llama-server` binary** — only the libraries.

**Consequence:** the pilot runs on **llama.cpp**, not Strata. Strata remains the
project under development and the dogfood target; adding `qwen3next` to Strata
is a new attention/MoE path, not a configuration change, and is out of scope
for the pilot.

---

## 3. What "gfx-inference runs the tasks" would actually require

The honest answer to *"could the project we are working on run the tasks?"*:

- **Today, no** for Qwen3-Coder-Next: the family is not implemented.
- **Today, yes** for Qwen3.6-35B-A3B (`qwen35moe`) and, after S5 signs,
  DeepSeek-MoE-16B (`deepseek`) — but those are not the strongest coding
  models available.
- **To run Qwen3-Coder-Next in Strata** needs: a `qwen3next` family descriptor,
  the hybrid attention path, 512-expert grouped GEMM/routing, and the shared
  expert — a work package of its own, not a flag.

So the pilot should not block on Strata. It should prove the *seats* work
locally with llama.cpp, and treat "move the seat onto Strata" as a later,
separate work package that the pilot's measurements justify (or not).

---

## 4. Performance: measured vs expected vs unknown

One profile per claim. Do not transfer numbers between hosts.

| Host / model | Output | Prompt | Status |
|---|---:|---:|---|
| gfx1150, Qwen3.6-35B-A3B | **20.0 tok/s** | ~125–130 tok/s (community) | **measured** (HO-007) / community |
| gfx1151 128 GB, Qwen3.8 IQ3_S | 56–60 tok/s | 1,200–1,300 tok/s @8K; 42 tok/s @128K | maintainer-measured |
| gfx1151 128 GB, Qwen3.8 Q4_K_XL | ~52 tok/s | ~1,100 tok/s | maintainer-measured |
| gfx1151 128 GB, DeepSeek V4.1 IQ2 | 19–21 tok/s code | 87–177 tok/s @4k–32k | maintainer-measured |
| **gfx1151 128 GB, Qwen3-Coder-Next Q4_K_M** | **unknown** | **unknown** | **to be measured by the pilot** |

The number that decides agent usability is **prompt throughput**, not decode.
A 32k-token context (system prompt + tool schemas + files) takes ~4 minutes on
the APU at ~125 tok/s and ~27 seconds on a Strix Halo at ~1,200 tok/s. That is
the reason the APU is the dev box and the 128 GB box is the seat host.

---

## 5. Recommended topology

```text
128 GB (gfx1151)   coder-primary   Qwen3-Coder-Next Q4_K_M   49.96 GB
                   QAQC            Qwen3.6-35B-A3B          22.9 GB
                   -> 73 GB of weights, fits the ~112 GB GTT pool;
                      run one at a time if KV pressure appears.

 64 GB (gfx1151)   coder-secondary Qwen3.6-35B-A3B or Devstral Small
                   (one model at a time; 50 GB + context is tight)

gfx1150 (dev)      S6/S7 envelope; Strata dogfood; deepseek family
                   NOT a production seat — agent traffic would contaminate
                   the GTT/dmesg measurement S6 exists to make.
```

Why not put the coder on the 64 GB box: Qwen3-Coder-Next at 50 GB plus KV and
the OS is too tight for long agent contexts. It fits; it does not leave room to
work.

---

## 6. Seat map when the allotment runs out

The policy needs **four distinct families** (architect, auditor, coder, QAQC).
Local gives three (`qwen3next`, `qwen35moe`, `deepseek`), so at least one
judgment seat must stay on an API — or the owner waives a rule.

**Recommended map (zero-cost where possible):**

| Role | Source | Family | Why |
|---|---|---|---|
| Architect | API, free or funded (`flint-40b-free`, `big-pickle`, or `deepseek-v4-pro`) | not deepseek if the auditor is deepseek | judgment; keep off local until quality is proven |
| Auditor | **`opencode-go/deepseek-v4.1-flash`** (WAIVER-001) at the time; later `minimax-m3.1-flash`, then `qwen4-max` (DEC-056) | deepseek → minimax → qwen4 | the re-seat history; WAIVER-001 covered architect/auditor deepseek until DEC-052 |
| coder-primary | **local, 128 GB: Qwen3-Coder-Next Q4_K_M** | qwen3next | volume seat; 50 GB, fast |
| coder-secondary | local 64 GB: Qwen3.6-35B-A3B | qwen35moe | low-priority volume |
| QAQC | local 128 GB: Qwen3.6-35B-A3B, or free API (`mimo-v2.6-flash-free`, `nemotron-…-free`) | qwen35moe / mimo | must differ from the coder |

Two caveats the owner must accept:

1. **R7 does not understand local models.** It parses API model IDs
   (`deepseek-v4-pro` → `deepseek`); a GGUF has an architecture
   (`qwen3next`). `check_model_policy.py` needs a `family:` field per local
   model before it can enforce anything about them.
2. **A 16B DeepSeek is not an auditor.** Localising the auditor honestly needs
   DeepSeek V4.1 (Project Maya, §7), not DeepSeek-MoE-16B.

**Not recommended:** running the architect on the same family as the auditor
(the current session's deviation), or letting QAQC share the coder's family to
save a download.

---

## 7. Project Maya — what it is and what to take

`project-maya` is **`mw00/project-maya` (`maya-ds4`)**, MIT, "Project Maya is
itself built on Strata." It was vendored into Strata as `src/dsv41` (51 files),
`tools/dsv41`, packaging and `third_party/project-maya/{LICENSE,NOTICE.md}`,
then **removed on 2026-11-11** in the owner-approved "DeepSeek out (6/7)/(7/7)"
commits. Our pin `baf16363` is post-removal, which is why S1–S5 re-implemented
DeepSeek independently.

It is fully recoverable offline: `git show e5806740a^:src/dsv41/...`.

**Methodology worth lifting** (not the kernels — V4.1 is 40 layers / 384 experts
/ MLA+DSA / Engram; our target is 16B / 64+2 experts):

| Maya component | Why it matters here |
|---|---|
| Restore points + prefix sharing (A0–A5) | prompt cache across agent turns and tool calls — the largest latency win for coding |
| `--parallel` + piece-wise prompt reads | serve coder and QAQC concurrently on one box |
| Expert-cache recent slots; refill from the GGUF mapping | exactly the GTT envelope S6 must measure |
| `ds4_ring_link` (ring sized by measured host link) | bandwidth-aware scheduling on unified memory |
| `cachesim.py`, `umaprobe.cpp`, `dsv41_fit.py` | capacity planning before downloading 100+ GB |
| Q4_K dequantizer / IQ kernels | cross-check against `ds_kernels` |

**Before re-adding anything**, read the removal rationale: "no DeepSeek engine
is built, packaged, signed or put into a feed" — a product decision, not a
numeric failure, but one that should be understood rather than reversed by
accident.

---

## 8. Pilot — the first work package

**Goal:** prove the coder and QAQC seats run locally on the 128 GB box, with
tool calls, and measure what they cost in time and quality.

**In scope**

1. Build llama.cpp for `gfx1151` on the 128 GB box — Vulkan first (no ROCm
   version dance), HIP as the fallback — with `llama-server`.
2. Serve `Qwen3-Coder-Next-Q4_K_M.gguf` with a 32k context; record the exact
   build, flags and hashes.
3. Connect OpenCode to the server (the `strata connect opencode` equivalent:
   provider base URL, model name, `limit.input`).
4. Serve Qwen3.6-35B-A3B on the same box (or the 64 GB box) as the QAQC seat.
5. Run **one real, small handoff** with coder and QAQC local; keep the API
   baseline for comparison.
6. Measure: decode tok/s, prompt tok/s at 4k/16k/32k, tool-call success rate,
   GTT/RSS high-water mark, `dmesg` for resets, wall-clock per handoff step.

**Out of scope**

- Any Strata source change; any `qwen3next` family work.
- Performance claims outside the measured profile; no "faster than API" claim.
- Using the pilot's results to sign S5 or to change the support flag.

**Acceptance**

- `llama-server` answers a chat completion **and a tool call** through the
  OpenCode provider.
- The coder produces a diff on the pilot handoff; QAQC reviews it and writes a
  report; both artifacts are in the evidence bundle.
- The measured table is complete (no "looks good"), with one profile named.
- A go/no-go on moving the coder seat to local permanently.

**Guard rails**

- 128 GB box only for the 50 GB model; do not co-locate with S6 measurements.
- No secrets in the server config or logs (API key is local-only).
- One work package, one branch; the pilot does not touch the S5 branch.

---

## 9. Decisions needed from the owner

1. **Seat map** (§6): free API tier for architect/auditor, local for
   coder/QAQC — or fund the paid seats?
2. **The 3-day Copilot window:** Copilot is authenticated in OpenCode but does
   not surface models to the agent tool. Worth one attempt to refresh/enable;
   do not plan around it.
3. **Pilot host access:** SSH to the 128 GB box is not reachable from the dev
   host (connection timed out). Either enable it or run the pilot on that box.
4. **Strata or llama.cpp for the seats:** the pilot assumes llama.cpp; moving a
   seat to Strata later is a separate work package.
5. **Project Maya:** fund the methodology study now, or defer it to S6/S7?
