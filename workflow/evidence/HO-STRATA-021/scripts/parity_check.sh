#!/usr/bin/env bash
# HO-STRATA-021 AC-3 + AC-6 — 512-token parity + determinism verdict.
# Reads $R/{oracle_p512.txt,engine_p512_r1.txt,engine_p512_r2.txt} (transcripts
# containing `gen: ` lines, captured by run_oracle_p512.sh / run_engine_p512.sh),
# extracts the gen lines, and checks:
#   AC-3  engine r1 token == oracle token (single greedy token at 512 prompt)
#   AC-6  engine r1 == engine r2 (determinism through the new shared-memory kernel)
# Writes the verdict to stdout; exit 0 iff both hold. Raw gen-line files stay
# untouched (this script only reads).
set -u
R=${1:-/tmp/opencode/HO-STRATA-021/runs}
gen() { grep '^gen: ' "$1" | head -1 | sed 's/^gen: //'; }
O=$(gen "$R/oracle_p512.txt")
E1=$(gen "$R/engine_p512_r1.txt")
E2=$(gen "$R/engine_p512_r2.txt")
echo "oracle 512 gen: $O"
echo "engine 512 r1 : $E1"
echo "engine 512 r2 : $E2"
fail=0
if [ -z "$O" ] || [ -z "$E1" ] || [ -z "$E2" ]; then
  echo "AC-3: FAIL — empty gen line (a run did not complete)"; fail=1
elif [ "$O" = "$E1" ]; then
  echo "AC-3: PASS — engine token identical to Q4_K oracle token at 512 prompt"
else
  echo "AC-3: FAIL — engine $E1 != oracle $O"; fail=1
fi
if [ "$E1" = "$E2" ]; then
  echo "AC-6: PASS — 512-token engine runs r1 == r2 (deterministic)"
else
  echo "AC-6: FAIL — r1 $E1 != r2 $E2"; fail=1
fi
# token counts (each line must be exactly 1 generated token at --max-new 1 / --n 1)
for f in oracle_p512 engine_p512_r1 engine_p512_r2; do
  echo "$f gen-line word count: $(gen "$R/$f.txt" | wc -w)"
done
exit $fail
