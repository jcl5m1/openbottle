#!/usr/bin/env python3
"""Record a program's memory without touching it: memwatch.py PID SECONDS OUT.csv"""
import csv, re, subprocess, sys, time
pid, secs, out = sys.argv[1], float(sys.argv[2]), sys.argv[3]
run = lambda *a: subprocess.run(a, capture_output=True, text=True).stdout
mb = lambda v, u: round(float(v) * {"B": 1 / 1048576, "KB": 1 / 1024, "MB": 1, "GB": 1024}[u])
end = time.time() + secs
with open(out, "w", newline="") as f:
    w = csv.writer(f)
    w.writerow("time total_mb program_mb graphics_mb swap_mb free_pct swapouts swapins".split())
    while time.time() < end:
        t = run("footprint", pid)
        m = re.search(r"Footprint: (\S+) (\S+)", t)
        if not m:
            break
        cat = {n.strip(): mb(v, u) for v, u, n in re.findall(r"^\s*(\S+) (B|KB|MB|GB)\s+\S+ \S+\s+\S+ \S+\s+\d+\s+(.+)$", t, re.M)}
        vm = run("vm_stat")
        pages = lambda k: int(re.search(k + r":\s+(\d+)", vm).group(1))
        w.writerow([time.strftime("%T"), mb(*m.groups()), cat.get("Untagged", 0), sum(v for k, v in cat.items() if "(graphics)" in k),
                    round(float(re.search(r"used = ([\d.]+)", run("sysctl", "vm.swapusage")).group(1))),
                    re.search(r"percentage: (\d+)", run("memory_pressure")).group(1), pages("Swapouts"), pages("Swapins")])
        f.flush()
        time.sleep(15)
