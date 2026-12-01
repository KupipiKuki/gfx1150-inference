#!/usr/bin/env python3
"""HO-STRATA-019 AC-4 — token gate re-check after the fit-guard rebuild.

Parses the raw transcripts captured by scripts/gate_regress.sh (engine and
Q4_K reference oracle, one per S5 prompt, --n/--max-new 16) and recomputes
the HO-STRATA-016 AC-3 gate: per-position comparison of the `gen:` lines,
3 prompts x 16 greedy tokens = 48 positions.  Also checks the fresh lines
against the signed references (HO-STRATA-010 run1.txt P1, HO-STRATA-016
AC-3 P2/P3) and against the stored HO-016 artifacts.  No logits dumps are
needed for the gate: the token lines are dump-independent (HO-016
ac7-nodump.txt).
"""
import sys
from pathlib import Path

RUNS = Path(sys.argv[1] if len(sys.argv) > 1 else "/tmp/opencode/HO-STRATA-019/runs")
B16 = Path("/home/kupipi/Documents/git/gfx1150-inference/workflow/evidence/HO-STRATA-016")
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
print("| Prompt | Engine (fixed build) | Q4_K oracle | Mismatches |")
print("|---|---|---|---|")
for i, name in enumerate(["P1", "P2", "P3"], start=1):
    e = gen(RUNS / f"engine_p{i}_tokens.txt")
    q = gen(RUNS / f"q4k_p{i}_tokens.txt")
    es, qs = e.split(), q.split()
    mism = sum(1 for a, b in zip(es, qs) if a != b) + abs(len(es) - len(qs))
    total += mism
    print(f"| {name} | {e} | {q} | {mism} |")
print()
print(f"Mismatches total: {total}  (engine vs Q4_K oracle, 3 prompts x 16 greedy tokens)")

# P1 signed reference comes from the committed HO-010 run1.txt `gen:` line.
p1_ref = gen(Path("/home/kupipi/Documents/git/gfx1150-inference/workflow/evidence/HO-STRATA-010/artifacts/runs/run1.txt"))
ok_signed = sum(1 for i, n in ((1, "P1"), (2, "P2"), (3, "P3")) if gen(RUNS / f"engine_p{i}_tokens.txt") == SIGNED[n])
print(f"fresh engine gen lines == signed HO-016 AC-3 references: {ok_signed}/3")
print(f"P1 == HO-STRATA-010 run1.txt reference line: {'yes' if p1_ref == SIGNED['P1'] and gen(RUNS / 'engine_p1_tokens.txt') == p1_ref else 'NO'}")
ok_h016 = sum(1 for i in (1, 2, 3)
              if gen(RUNS / f"engine_p{i}_tokens.txt") == gen(B16 / f"artifacts/runs/engine_p{i}_tokens.txt")
              and gen(RUNS / f"q4k_p{i}_tokens.txt") == gen(B16 / f"artifacts/runs/q4k_p{i}_tokens.txt"))
print(f"fresh engine AND oracle lines identical to the stored HO-016 artifacts: {ok_h016}/3")
print("TOKEN GATE: " + ("PASS (0/48)" if total == 0 else f"FAIL ({total}/48)"))
sys.exit(0 if total == 0 and ok_signed == 3 and ok_h016 == 3 else 1)
