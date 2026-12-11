#!/usr/bin/env bash
# HO-STRATA-020 AC-2 — fine-cadence CPU sampler (no amd-smi call, so it can hit
# ~0.05 s; the utime/stime split is the CPU-bound vs GPU-bound discriminator:
# a thread blocked in amdgpu ioctl / stream sync burns SYSTEM time or sleeps, a
# thread doing host math burns USER time).
#
# Usage: cpu_sampler.sh PID OUT_TSV [PERIOD_S]
set -u
pid=$1; out=$2; period=${3:-0.05}
HZ=$(getconf CLK_TCK)
printf 't_unix\tdt\ttotal_u\ttotal_s\tcores_all\tcores_u\tcores_s\tmain_u\tmain_s\tn_threads\n' > "$out"
readcpu() {   # -> "total_u total_s main_u main_s nthr"
    tu=0; ts=0
    for tf in /proc/"$pid"/task/*/stat; do
        line=$(cat "$tf" 2>/dev/null) || continue
        f="${line##*) }"; set -- $f
        tu=$((tu + ${12:-0})); ts=$((ts + ${13:-0}))
    done
    line=$(cat "/proc/$pid/stat" 2>/dev/null); f="${line##*) }"; set -- $f
    printf '%s %s %s %s %s' "$tu" "$ts" "${12:-0}" "${13:-0}" "$(ls "/proc/$pid/task" 2>/dev/null | wc -l)"
}
prev=""; prev_t=""
while kill -0 "$pid" 2>/dev/null; do
    t0=$(date +%s.%N); cur=$(readcpu) || break
    set -- $cur; tu=$1; ts=$2; mu=$3; ms=$4; nthr=$5
    if [ -z "$prev" ]; then dt=0; ca=NA; cu=NA; cs=NA
    else
        ptu=$(echo "$prev" | cut -d' ' -f1); pts=$(echo "$prev" | cut -d' ' -f2)
        dt=$(echo "$t0 $prev_t" | awk '{printf "%.4f", $1-$2}')
        ca=$(echo "$((tu+ts)) $((ptu+pts)) $dt $HZ" | awk '{if($3>0) printf "%.3f",($1-$2)/$4/$3; else print "NA"}')
        cu=$(echo "$tu $ptu $dt $HZ" | awk '{if($3>0) printf "%.3f",($1-$2)/$4/$3; else print "NA"}')
        cs=$(echo "$ts $pts $dt $HZ" | awk '{if($3>0) printf "%.3f",($1-$2)/$4/$3; else print "NA"}')
    fi
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
        "$t0" "$dt" "$tu" "$ts" "$ca" "$cu" "$cs" "$mu" "$ms" "$nthr" >> "$out"
    prev="$tu $ts"; prev_t=$t0
    sleep "$period"
done
printf '# stopped %s at %s\n' "$pid" "$(date +%s.%N)" >> "$out"
