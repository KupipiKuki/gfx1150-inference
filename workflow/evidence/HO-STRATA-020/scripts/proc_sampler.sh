#!/usr/bin/env bash
# HO-STRATA-020 AC-2/AC-3 — /proc + amd-smi sampler.
#
# WHY THIS EXISTS: kernel.perf_event_paranoid=4 denies perf_event_open on this
# host and there is no passwordless sudo, so `perf stat` / `perf record` cannot
# run (raw errors in artifacts/perf-denied.txt).  The handoff guard rail says to
# record the error and fall back to amd-smi + /proc sampling.  This script reads
# /proc/PID only — it does not ptrace, stop, signal, or modify the process, and
# it does not touch the Strata tree.
#
# Usage: proc_sampler.sh PID OUT_TSV [PERIOD_S]
#
# Cadence is best-effort and measured, not assumed: every row carries its own
# unix timestamp and the achieved dt.  One `amd-smi metric` call costs ~0.15-0.30
# s here, so the achieved cadence is ~0.55-0.60 s rather than the 0.2 s target;
# the handoff's "0.2 s cadence" is therefore reported as *achieved ~0.55 s*, and
# the CPU-side signal (which needs no amd-smi) is also captured at a finer
# cadence by cpu_sampler.sh.
#
# Columns:
#   t_unix dt total_ticks cores_used_all main_ticks cores_used_main utime_s
#   stime_s runtime_ns waittime_ns n_threads ctxt_vol ctxt_nonvol rss_kb
#   gfx_act_pct dram_r_mbs dram_w_mbs uclk_mhz gfxclk_mhz socket_W apu_W
#   used_gtt_MB used_vram_MB
set -u
pid=$1
out=$2
period=${3:-0.2}
HZ=$(getconf CLK_TCK)

printf 't_unix\tdt\ttotal_ticks\tcores_used_all\tmain_ticks\tcores_used_main\tutime_s\tstime_s\truntime_ns\twaittime_ns\tn_threads\tctxt_vol\tctxt_nonvol\trss_kb\tgfx_act_pct\tdram_r_mbs\tdram_w_mbs\tuclk_mhz\tgfxclk_mhz\tsocket_W\tapu_W\tused_gtt_MB\tused_vram_MB\n' > "$out"

prev_t=""; prev_total=""; prev_main=""
while kill -0 "$pid" 2>/dev/null; do
    t0=$(date +%s.%N)

    # ---- total CPU across every thread of the process, in USER_HZ ticks.
    # /proc/PID/task/*/stat: field 14 = utime, field 15 = stime.  comm is
    # parenthesised and may contain spaces and ')', so strip through the LAST
    # ") " before splitting.
    total=0
    for tf in /proc/"$pid"/task/*/stat; do
        line=$(cat "$tf" 2>/dev/null) || continue
        f="${line##*) }"
        set -- $f
        u=${12:-0}; s=${13:-0}
        total=$((total + u + s))
    done

    # ---- main thread detail
    line=$(cat "/proc/$pid/stat" 2>/dev/null) || { sleep "$period"; continue; }
    f="${line##*) }"
    set -- $f
    mu=${12:-0}; ms=${13:-0}; main=$((mu + ms))
    set -- $(cat "/proc/$pid/schedstat" 2>/dev/null || echo "0 0 0")
    rt=${1:-0}; wt=${2:-0}
    nthr=$(ls "/proc/$pid/task" 2>/dev/null | wc -l)
    # /proc/PID/status labels are tab-separated -> $2 via awk.  This kernel
    # (7.0.0-42) prints them lowercase; match case-insensitively.
    cv=$(awk 'tolower($1) ~ /^voluntary_ctxt_switches:/ {print $2}' "/proc/$pid/status" 2>/dev/null); cv=${cv:-NA}
    cnv=$(awk 'tolower($1) ~ /^nonvoluntary_ctxt_switches:/ {print $2}' "/proc/$pid/status" 2>/dev/null); cnv=${cnv:-NA}
    rss=$(awk '/^VmRSS:/{print $2}' "/proc/$pid/status" 2>/dev/null); rss=${rss:-NA}

    # ---- one amd-smi table read per row
    M=$(/usr/bin/amd-smi metric -g 0 2>/dev/null)
    eval "$(printf '%s' "$M" | awk '
        /^[[:space:]]*APU_AVERAGE_GFX_ACTIVITY:/    {printf "gfx=%s;  ",  $2}
        /^[[:space:]]*APU_AVERAGE_DRAM_READS:/      {printf "dr=%s;   ",  $2}
        /^[[:space:]]*APU_AVERAGE_DRAM_WRITES:/     {printf "dw=%s;   ",  $2}
        /^[[:space:]]*APU_AVERAGE_UCLK_FREQUENCY:/  {printf "uclk=%s; ",  $2}
        /^[[:space:]]*APU_AVERAGE_GFXCLK_FREQUENCY:/{printf "gclk=%s; ",  $2}
        /^[[:space:]]*APU_AVERAGE_SOCKET_POWER:/    {printf "sw=%s;   ",  $2}
        /^[[:space:]]*APU_AVERAGE_APU_POWER:/       {printf "apuw=%s; ",  $2}
        /^[[:space:]]*USED_GTT:/                    {printf "gtt=%s;  ",  $2}
        /^[[:space:]]*USED_VRAM:/                   {printf "vram=%s; ",  $2}
    ')"

    if [ -z "$prev_t" ]; then dt=0; ca=NA; cm=NA
    else
        dt=$(echo "$t0 $prev_t" | awk '{printf "%.3f", $1-$2}')
        ca=$(echo "$total $prev_total $dt $HZ" | awk '{if($3>0) printf "%.3f", ($1-$2)/$4/$3; else print "NA"}')
        cm=$(echo "$main $prev_main $dt $HZ"   | awk '{if($3>0) printf "%.3f", ($1-$2)/$4/$3; else print "NA"}')
    fi
    uts=$(echo "$mu $HZ" | awk '{printf "%.2f", $1/$2}')
    sts=$(echo "$ms $HZ" | awk '{printf "%.2f", $1/$2}')
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
        "$t0" "$dt" "$total" "$ca" "$main" "$cm" "$uts" "$sts" "$rt" "$wt" "$nthr" "$cv" "$cnv" "$rss" \
        "${gfx:-NA}" "${dr:-NA}" "${dw:-NA}" "${uclk:-NA}" "${gclk:-NA}" \
        "${sw:-NA}" "${apuw:-NA}" "${gtt:-NA}" "${vram:-NA}" >> "$out"
    prev_t=$t0; prev_total=$total; prev_main=$main
    sleep "$period"
done
printf '# sampler stopped: process %s gone at %s\n' "$pid" "$(date +%s.%N)" >> "$out"
