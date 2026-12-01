#!/usr/bin/env python3
"""HO-STRATA-017 AC-4 — prompt generator (rev-2 §11, decision 2a/3).

Fixed, reproducible pattern: the P1 prefix (549,6077,280,7239,317 — the S5
prompt) extended by cycling P1's five ids position-aligned, i.e.
token[i] = P1[i % 5]. Every file therefore starts with P1 itself and the whole
sequence is deterministic. All ids are inside the DeepSeek-MoE-16B vocab
(102400). The lengths are 512 / 2048 / 4095; with --max-new 1 the largest run
reaches n_total = 4096 = the build's max_context clamp exactly — never
4096 + 1 (carried engine finding, handoff §11 rev 2).

Usage: gen_prompt.py [OUT_DIR]
Writes prompt_<N>.tokens (a single line of comma-separated ids — the value of
the --tokens argv) and prints: n  len  sha256  path.
"""
import hashlib
import os
import sys

P1 = [549, 6077, 280, 7239, 317]
OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/opencode/HO-STRATA-017/prompts"
os.makedirs(OUT, exist_ok=True)
for n in (512, 2048, 4095):
    line = ",".join(str(P1[i % len(P1)]) for i in range(n)) + "\n"
    path = os.path.join(OUT, f"prompt_{n}.tokens")
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(line)
    print(f"{n}\t{line.count(',') + 1}\t{hashlib.sha256(line.encode()).hexdigest()}\t{path}")
