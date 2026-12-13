#!/usr/bin/env python3
"""HO-STRATA-017 — committed run wrapper (rev-2 §11, decision 1a: external
differential wall clock; no engine tok/s exists on the ds path).

Usage: walltime_run.py LABEL N_PROMPT MAX_NEW TOKENS_SRC [OUT_DIR]

TOKENS_SRC is "p1" (the S5 prompt 549,6077,280,7239,317) or a token file path
(one line of comma-separated ids produced by gen_prompt.py); the ids are
passed to the engine as a single --tokens argv (decision 3 — the ds path has
no --tokens-file).

Runs, with cwd /home/kupipi/Documents/git/strata and
LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib:

    /usr/bin/time -v -o OUT_DIR/LABEL.time.txt
        build-deepseek/strata --native PACK --tokens T --max-new MAX_NEW
                              --max-context 4096

Engine stdout+stderr are joined into OUT_DIR/LABEL.transcript.txt.  The timing
of record is time.perf_counter() around the subprocess; the raw GNU time
Elapsed line, Maximum resident set size and Swaps are parsed from the -o file
and cited alongside it.  Appends (and prints) one TSV row:

    label  n_prompt  max_new  exit  wall_s  elapsed_s  vmhwm_kbytes  swaps
    time_file  transcript_file

into OUT_DIR/runs.tsv.  No engine or source is modified; this is a pure
client-side timer.  (This build of GNU time prints "Maximum resident set size
(kbytes)" and no Virtual-memory line; the first warm64 attempt, logged in
commands.log, emitted empty cells under the pre-fix regex and was re-run.)
"""
import os
import re
import subprocess
import sys
import time

STRATA = "/home/kupipi/Documents/git/strata"
BIN = os.environ.get("STRATA_BIN", os.path.join(STRATA, "build-deepseek", "strata"))
PACK = ("/home/kupipi/.cache/huggingface/hub/"
        "models--Lucy-in-the-Sky--deepseek-moe-16b-base-Q4_K_M-GGUF/snapshots/"
        "1f2b397cdb560ffb519aa8371d2f9eebae50d34d/deepseek-moe-16b-base-q4_k_m.gguf")
P1 = "549,6077,280,7239,317"


def parse_time_v(path):
    txt = open(path, encoding="utf-8", errors="replace").read()
    m = re.search(r"Elapsed \(wall clock\).*?:\s*([\d:]+(?:\.\d+)?)", txt)
    el = ""
    if m:
        s = 0.0
        for part in m.group(1).split(":"):
            s = s * 60 + float(part)
        el = f"{s:.3f}"
    m = re.search(r"Maximum resident set size \(kbytes\): (\d+)", txt)
    vmhwm = m.group(1) if m else ""
    m = re.search(r"Swaps: (\d+)", txt)
    swaps = m.group(1) if m else ""
    return el, vmhwm, swaps


def main():
    label, n_prompt, max_new, src = sys.argv[1:5]
    out_dir = sys.argv[5] if len(sys.argv) > 5 else "/tmp/opencode/HO-STRATA-017/runs"
    os.makedirs(out_dir, exist_ok=True)
    tokens = P1 if src == "p1" else open(src, encoding="utf-8").read().strip()
    env = dict(os.environ, LD_LIBRARY_PATH="/opt/rocm/core-10.1/lib")
    transcript = os.path.join(out_dir, f"{label}.transcript.txt")
    timefile = os.path.join(out_dir, f"{label}.time.txt")
    cmd = ["/usr/bin/time", "-v", "-o", timefile, BIN,
           "--native", PACK, "--tokens", tokens,
           "--max-new", max_new, "--max-context", "4096"]
    t0 = time.perf_counter()
    with open(transcript, "w", encoding="utf-8") as fh:
        rc = subprocess.run(cmd, cwd=STRATA, env=env,
                            stdout=fh, stderr=subprocess.STDOUT).returncode
    wall = time.perf_counter() - t0
    el, vmhwm, swaps = parse_time_v(timefile)
    row = [label, n_prompt, max_new, str(rc), f"{wall:.3f}", el, vmhwm, swaps,
           os.path.basename(timefile), os.path.basename(transcript)]
    with open(os.path.join(out_dir, "runs.tsv"), "a", encoding="utf-8") as fh:
        fh.write("\t".join(row) + "\n")
    print("\t".join(row))


main()
