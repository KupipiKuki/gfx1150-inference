#!/usr/bin/env bash
# HO-STRATA-020 — record of the gdb-based sampling attempt (AC-2 substitute).
#
# perf is denied (perf_event_paranoid=4), so the plan was a poor-man's profiler:
# gdb launches the engine (legal under ptrace_scope=1, which permits tracing
# one's own descendants) and samples the stack every ~50 ms to get "top symbols
# by %".  The binary is NOT stripped (readelf .symtab present; nm yields 15 794
# symbols), so symbolisation was not the obstacle.
#
# What failed: driving periodic stops from gdb's Python API.  Three documented
# mechanisms were tried, all recorded verbatim below.  gdb does not process the
# inferior's stop event while control is inside a Python loop, so `interrupt`
# never lands as a stopped state that Python can read frames from.
#
# This script reproduces the attempts on a tiny CPU-spin target and on the
# engine itself, and writes the raw output.  Nothing here is edited after the
# fact; the failures are the deliverable for this avenue.
set -u
OUT=${1:-/tmp/opencode/HO-STRATA-020/gdb-attempt.txt}
S=/tmp/opencode/HO-STRATA-020
HERE=$(cd "$(dirname "$0")" && pwd)
STRATA=/home/kupipi/Documents/git/strata
PACK=/home/kupipi/.cache/huggingface/hub/models--Lucy-in-the-Sky--deepseek-moe-16b-base-Q4_K_M-GGUF/snapshots/1f2b397cdb560ffb519aa8371d2f9eebae50d34d/deepseek-moe-16b-base-q4_k_m.gguf
: > "$OUT"
say() { printf '%s\n' "$*" >> "$OUT"; }

say "# HO-STRATA-020 — gdb sampling-profiling attempt, raw transcript"
say "# captured UTC $(date -u +%FT%TZ)   cwd $S"
say
say "## target binary symbol availability (so the failure cannot be attributed to a stripped build)"
say "\$ file $STRATA/build-deepseek/strata"           >> "$OUT"
file "$STRATA/build-deepseek/strata"          >> "$OUT" 2>&1
say "\$ readelf -S ... | grep symtab"                 >> "$OUT"
readelf -S "$STRATA/build-deepseek/strata" | grep -E "symtab|debug" >> "$OUT" 2>&1
say "\$ nm build-deepseek/strata | wc -l"             >> "$OUT"
nm "$STRATA/build-deepseek/strata" 2>/dev/null | wc -l >> "$OUT"
say
say "## attempt 1: gdb python, run + interrupt + read frames (spin target)"
cat > "$S/gdb-a1.gdb" <<'EOF'
set pagination off
python
import gdb
gdb.execute("run")
print("run returned; inferior state:", gdb.selected_inferior().is_valid())
try:
    print("newest frame:", gdb.newest_frame().name())
except Exception as e:
    print("ERROR:", e)
end
quit
EOF
timeout 60 gdb --batch -nx -x "$S/gdb-a1.gdb" --args sleep 5 >> "$OUT" 2>&1
say "(exit $?)"
say
say "## attempt 2: start + continue & + interrupt + events.wait"
cat > "$S/gdb-a2.gdb" <<'EOF'
set pagination off
python
import gdb, time
gdb.execute("start")
gdb.execute("continue &")
time.sleep(0.3)
gdb.execute("interrupt")
try:
    gdb.events.stop.wait(timeout=5)
except Exception as e:
    print("ERROR: gdb.events.stop.wait ->", repr(e))
try:
    print("newest frame:", gdb.newest_frame().name())
except Exception as e:
    print("ERROR: newest_frame ->", repr(e))
end
quit
EOF
timeout 60 gdb --batch -nx -x "$S/gdb-a2.gdb" --args "$S/spin" >> "$OUT" 2>&1
say "(exit $?)"
say
say "## attempt 3: start + continue & + interrupt + gdb.check_events"
cat > "$S/gdb-a3.gdb" <<'EOF'
set pagination off
python
import gdb, time
gdb.execute("start")
gdb.execute("continue &")
time.sleep(0.3)
gdb.execute("interrupt")
try:
    gdb.check_events()
except Exception as e:
    print("ERROR: gdb.check_events ->", repr(e))
for _ in range(100):
    time.sleep(0.02)
    try:
        print("newest frame:", gdb.newest_frame().name()); break
    except Exception as e:
        last = e
else:
    print("ERROR: never observed a stopped inferior; last ->", repr(last))
end
quit
EOF
timeout 90 gdb --batch -nx -x "$S/gdb-a3.gdb" --args "$S/spin" >> "$OUT" 2>&1
say "(exit $?)"
say
say "## attempt 4: the same driver against the real engine (--max-new 1)"
cat > "$S/gdb-a4.gdb" <<'EOF'
set pagination off
python
import gdb, time
gdb.execute("start")
gdb.execute("continue &")
time.sleep(1.0)
gdb.execute("interrupt")
ok = 0
for _ in range(150):
    time.sleep(0.02)
    try:
        print("newest frame:", gdb.newest_frame().name()); ok = 1; break
    except Exception as e:
        last = e
if not ok:
    print("ERROR: no stopped sample from the engine; last ->", repr(last))
end
quit
EOF
export LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib
( cd "$STRATA" && timeout 240 gdb --batch -nx -x "$S/gdb-a4.gdb" \
    --args "$STRATA/build-deepseek/strata" --native "$PACK" \
    --tokens 549,6077,280,7239,317 --max-new 1 --max-context 4096 ) >> "$OUT" 2>&1
say "(exit $?)"
say
say "## conclusion recorded for the handoff"
say "gdb-based symbol sampling is not available on this host with these tools"
say "(gdb 15.1 batch/Python cannot take periodic samples of a running inferior"
say "without perf-style async event processing).  AC-2's 'top symbols by %' is"
say "therefore produced from two LOW-overhead instruments that DO work here:"
say "  (a) rocprofv3 --hip-trace  -> host-side time per HIP API function"
say "      (artifacts/rocprof-summary.txt section C, artifacts/rocp-gpu16/)"
say "  (b) ltrace -c -l libamdhip64.so.7 -> independent per-symbol call counts"
say "      and times (artifacts/ltrace-16.txt)"
say "plus /proc tick accounting for the user/system split"
say "(artifacts/cpu64-summary.txt).  No number in this bundle comes from gdb."
