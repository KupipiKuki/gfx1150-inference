#!/usr/bin/env python3
"""Usage checkpoint for the agent seats.

Prints today's token/cost totals, the delta from a saved baseline, and the
per-model breakdown. The CLI cannot see the providers' weekly allotments; this
is the cost/token proxy. Check the provider dashboard for the quota itself.

Usage:
  python3 workflow/tools/usage_checkpoint.py --set   # save the baseline
  python3 workflow/tools/usage_checkpoint.py         # print totals + delta
"""
import json
import os
import subprocess
import sys

BASELINE = "/tmp/opencode/usage-baseline.json"


def stats():
    out = subprocess.check_output(
        ["opencode", "stats", "--days", "0", "--cost", "--models", "--json"],
        text=True,
    )
    return json.loads(out)


def main() -> int:
    d = stats()
    if "--set" in sys.argv:
        os.makedirs(os.path.dirname(BASELINE), exist_ok=True)
        with open(BASELINE, "w", encoding="utf-8") as fh:
            json.dump(d, fh)
        print("baseline saved")
        return 0

    t = d["tokens"]
    print(
        f"today: sessions={d['sessions']} prompts={d['prompts']} "
        f"steps={d['steps']} in={t['input']} out={t['output']} "
        f"reasoning={t['reasoning']} cache_r={t['cache']['read']} "
        f"cache_w={t['cache']['write']} cost=${d['cost']:.6f}"
    )

    if os.path.exists(BASELINE):
        with open(BASELINE, encoding="utf-8") as fh:
            b = json.load(fh)
        bt = b["tokens"]
        print(
            f"delta: in={t['input'] - bt['input']} "
            f"out={t['output'] - bt['output']} "
            f"reasoning={t['reasoning'] - bt['reasoning']} "
            f"cost=${d['cost'] - b['cost']:.6f}"
        )
    else:
        print("delta: no baseline (run with --set before the iteration)")

    for r in d.get("models", []):
        m = r["model"]
        print(
            f"  {m['providerID']}/{m['id']}: steps={r['steps']} "
            f"cost=${r['cost']:.6f}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
