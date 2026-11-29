#!/bin/bash
# RW-HO-STRATA-016-1 packaging: rebuild test-output.txt (DEC-041 §2 — capture to
# /tmp, then move; `;` never `&&`).
#
# Idempotent by construction: the 2026-11-27 body is read from git at 4508f31
# (the last commit whose test-output.txt is still the untouched original
# capture), never from the file being rewritten. Derived artifact, rebuilt AFTER
# the final capture; the RW sections are spliced from their own artifact files
# and the AC-12 tail from artifacts/verdict-consistency.txt.
cd /home/kupipi/Documents/git/gfx1150-inference || exit 9
B=workflow/evidence/HO-STRATA-016
T=/tmp/opencode/rw1-test-output.txt
git show 4508f31:"$B/test-output.txt" > /tmp/opencode/rw1-to-base.txt; echo "base exit: $?"
{
  echo "# test-output.txt — HO-STRATA-016 — raw outputs, rebuilt after the final capture (DEC-041 §2)"
  echo "# Rebuilt 2026-11-29 for RW-HO-STRATA-016-1: the RW sections at the end carry the no-engine"
  echo "# AC-6 captures, the no-engine configure/build log and the full acceptance re-run, and the"
  echo "# AC-12 tail is the extended 34-check verdict run. Everything above them is the original"
  echo "# 2026-11-27 capture, verbatim (artifacts/flip.txt was not rewritten; it stays the"
  echo "# provenance record of the stale build-hip binary the audit flagged)."
  echo
  sed -n '/^################ AC-1 /,$p' /tmp/opencode/rw1-to-base.txt \
    | awk '/^################ AC-6\/AC-9\/AC-12 flip/ {
             print;
             print "# RW-HO-STRATA-016-1: the build-hip block below is PROVENANCE for the stale 2026-11-15";
             print "# binary — it stops at the PLE guard and carries 0 copies of the family name, so it is";
             print "# NOT the negative direction. That is the no-engine section at the end of this file.";
             next }
           { print }' \
    | awk '/^################ AC-12 verdict consistency/{exit} {print}'
  echo
  echo "################ AC-6 NEGATIVE direction — no-engine build of the reviewed tree (RW-HO-STRATA-016-1) ################"
  cat "$B/artifacts/flip-no-engine.txt"
  echo
  echo "################ AC-6 RW-1 configure + build of the no-engine configuration ################"
  cat "$B/artifacts/build-noengine.txt"
  echo
  echo "################ RW-1 full acceptance re-run (nothing else moved) ################"
  cat "$B/artifacts/rerun-acceptance.txt"
  echo
  echo "################ AC-12 verdict consistency (extended: 34 checks) ################"
  cat "$B/artifacts/verdict-consistency.txt"
} > "$T" 2>&1
echo "assemble exit: $?"
