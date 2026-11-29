#!/usr/bin/env python3
"""RW-HO-STRATA-016-1: recompute the AC-3 token gate from the fresh runs."""
import re
from pathlib import Path

R = Path("/tmp/opencode/HO-STRATA-016-rw1")
B = Path("/home/kupipi/Documents/git/gfx1150-inference/workflow/evidence/HO-STRATA-016")
SIGNED = {
    "P1": "8913 13 185 40619 317 254 6077 280 7239 13 185 40619 317 254 6077 280",
    "P2": "245 919 270 185 185 185 1558 1097 7 64 11 270 1780 185 300 972",
    "P3": "3074 11 5501 11 285 10421 13 185 549 6663 8247 418 254 8247 344 2977",
}


def gen(path: Path) -> str:
    for line in path.read_text(errors="replace").splitlines():
        if line.startswith("gen: "):
            return line[5:].strip()
    return ""


total = 0
print("| Prompt | Engine | Q4_K oracle | f32 oracle | Mismatches |")
print("|---|---|---|---|---|")
for i, name in enumerate(["P1", "P2", "P3"], start=1):
    e = gen(R / f"engine_p{i}_tokens.txt")
    q = gen(R / f"q4k_p{i}_tokens.txt")
    f = gen(R / f"f32_p{i}_tokens.txt")
    es, qs, fs = e.split(), q.split(), f.split()
    mism = sum(1 for a, b in zip(es, qs) if a != b) + abs(len(es) - len(qs))
    total += mism
    print(f"| {name} | {e} | {q} | {f} | {mism} |")
print()
print(f"Mismatches total: {total}  (engine vs Q4_K oracle, 3 prompts x 16 greedy tokens)")
f32agree = sum(1 for i in (1, 2, 3) if gen(R / f"f32_p{i}_tokens.txt") == gen(R / f"q4k_p{i}_tokens.txt"))
print(f"f32-oracle agreement: {f32agree}/3 prompts identical to the Q4_K oracle")
run2 = sum(1 for i in (1, 2, 3) if gen(R / f"engine_p{i}_run2_tokens.txt") == gen(R / f"engine_p{i}_tokens.txt"))
print(f"engine run2 token lines identical to run1: {run2}/3 (AC-5)")
signed = sum(1 for i, n in ((1, "P1"), (2, "P2"), (3, "P3")) if gen(B / f"artifacts/runs/engine_p{i}_tokens.txt").strip() == gen(R / f"engine_p{i}_tokens.txt"))
print(f"fresh engine gen lines identical to the stored artifacts/runs/engine_p*_tokens.txt: {signed}/3")
stored_q = sum(1 for i in (1, 2, 3) if gen(B / f"artifacts/runs/q4k_p{i}_tokens.txt") == gen(R / f"q4k_p{i}_tokens.txt"))
stored_f = sum(1 for i in (1, 2, 3) if gen(B / f"artifacts/runs/f32_p{i}_tokens.txt") == gen(R / f"f32_p{i}_tokens.txt"))
print(f"fresh oracle token lines identical to the stored artifacts/runs/q4k_p*_tokens.txt: {stored_q}/3; f32: {stored_f}/3")
p1ok = gen(R / "engine_p1_tokens.txt") == SIGNED["P1"]
print(f"P1 reproduces the signed HO-STRATA-010 run1.txt: {'yes' if p1ok else 'NO'}")
print("TOKEN GATE: " + ("PASS (0/48)" if total == 0 else f"FAIL ({total}/48)"))
