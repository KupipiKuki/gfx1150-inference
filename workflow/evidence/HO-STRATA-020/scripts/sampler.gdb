set pagination off
set print pretty off
set logging off

python
import gdb, time, collections, sys, os

OUT   = os.environ["GS_OUT"]
DUR   = float(os.environ.get("GS_DUR", "20"))
PER   = float(os.environ.get("GS_PERIOD", "0.05"))
MAXBT = int(os.environ.get("GS_DEPTH", "12"))

leaf = collections.Counter()     # innermost frame symbol
frame = collections.Counter()    # every frame in the leaf MAXBT chain
raw  = collections.defaultdict(collections.Counter)   # per-thread leaf
n_samples = 0
n_failed = 0

gdb.execute("run")               # stops at main? no: runs until exit/stop

def bt_all():
    """Collect one sample: the leaf symbol of every thread, plus the chain."""
    global n_samples, n_failed
    cur = gdb.selected_thread()
    try:
        for th in gdb.selected_inferior().threads():
            try:
                th.switch()
                fr = gdb.newest_frame()
                i = 0
                leafsym = None
                while fr is not None and i < MAXBT:
                    name = fr.name() or "?"
                    sal = fr.find_sal()
                    f = name
                    if sal and sal.symtab:
                        f = f"{name}  [{os.path.basename(sal.symtab)}:{sal.line}]"
                    if i == 0:
                        leafsym = f
                        frame[f] += 1
                        raw[th.num][f] += 1
                    fr = fr.older()
                    i += 1
                if leafsym:
                    leaf[leafsym] += 1
                    n_samples += 1
            except Exception:
                n_failed += 1
    finally:
        try:
            cur.switch()
        except Exception:
            pass

def dump():
    with open(OUT, "w") as fh:
        fh.write(f"# HO-STRATA-020 gdb sampling profiler (poor-man's profiler)\n")
        fh.write(f"# perf is unavailable (perf_event_paranoid=4) -> ptrace-based sampling of\n")
        fh.write(f"# the engine's own child via gdb, which ptrace_scope=1 permits.\n")
        fh.write(f"# period target {PER}s; samples {n_samples}; failed {n_failed}\n")
        fh.write("# NOTE: gdb stops all threads to take a sample, so wall time is\n")
        fh.write("# inflated by the sampling itself; the DISTRIBUTION over symbols is\n")
        fh.write("# the measurement, not the absolute duration.\n\n")
        tot = sum(leaf.values()) or 1
        fh.write("=== LEAF symbol (innermost frame) by sample count ===\n")
        fh.write(f"{'count':>7} {'pct':>6}  symbol\n")
        for s, c in leaf.most_common(40):
            fh.write(f"{c:>7} {100*c/tot:>5.1f}%  {s}\n")
        fh.write("\n=== ANY-FRAME (leaf + up to %d callers) ===\n" % MAXBT)
        ftot = sum(frame.values()) or 1
        fh.write(f"{'count':>7} {'pct':>6}  symbol\n")
        for s, c in frame.most_common(40):
            fh.write(f"{c:>7} {100*c/ftot:>5.1f}%  {s}\n")
        fh.write(f"\n=== threads seen: {len(raw)} ===\n")
        for tn, ctr in sorted(raw.items(), key=lambda kv: -sum(kv[1].values()))[:6]:
            s = sum(ctr.values())
            top = ", ".join(f"{k}={v}" for k, v in ctr.most_common(3))
            fh.write(f"thread {tn}: {s} samples | {top}\n")

try:
    while True:
        time.sleep(PER)
        gdb.execute("interrupt")          # stops the inferior
        bt_all()
        gdb.execute("continue")
except gdb.GdbError:
    pass
except KeyboardInterrupt:
    pass
finally:
    dump()
end
