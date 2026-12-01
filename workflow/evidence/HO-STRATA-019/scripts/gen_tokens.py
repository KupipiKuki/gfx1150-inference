#!/usr/bin/env python3
"""HO-STRATA-019 — fixed-pattern --tokens argv generator.

Pattern (identical convention to HO-STRATA-017 scripts/gen_prompt.py): the
S5 P1 prefix (549,6077,280,7239,317) cycled position-aligned, i.e.
token[i] = P1[i % 5].  Every prompt therefore starts with P1 itself and the
whole sequence is deterministic.  All ids are inside the DeepSeek-MoE-16B
vocab (102400).

Usage: gen_tokens.py N           (N = number of ids)
Prints a single line of comma-separated ids — the value of the --tokens
argv.  The digest of the exact argv string (newline stripped by the caller's
command substitution) is recorded in commands.log for N = 4096, 4095, 5000.
"""
import sys

P1 = [549, 6077, 280, 7239, 317]
if len(sys.argv) != 2 or not sys.argv[1].isdigit() or int(sys.argv[1]) <= 0:
    sys.stderr.write("usage: gen_tokens.py N (positive integer)\n")
    sys.exit(2)
n = int(sys.argv[1])
print(",".join(str(P1[i % len(P1)]) for i in range(n)))
