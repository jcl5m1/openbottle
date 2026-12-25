#!/usr/bin/env python3
"""Measure a game's frame rate by reading Apple's Metal overlay.

  bench.py [--title T] [--seconds 45] [--label NAME] [--hold w]
Start the game with MTL_HUD_ENABLED=1. --hold keeps a key pressed (to drive, for example).
Results are printed and added to build/bench.csv.
"""
import argparse, csv, os, re, statistics, subprocess, sys, time
import ui


def value(items, label):
    """Number to the right of a label on the same line of the overlay."""
    for i in items:
        if i["text"].strip().lower().startswith(label):
            row = [j for j in items if j["x"] > i["x"] and abs(j["y"] + j["h"] / 2 - i["y"] - i["h"] / 2) < i["h"] * 0.6]
            for j in sorted(row, key=lambda j: j["x"]):
                m = re.search(r"\d+(?:[.,]\d+)?", j["text"])
                if m:
                    return float(m.group().replace(",", "."))
    return None


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--title", default="over the hill")
    p.add_argument("--seconds", type=float, default=45)
    p.add_argument("--label", default="")
    p.add_argument("--hold")
    p.add_argument("--drive", action="store_true", help="hold w and s in turn, to keep moving in one area")
    o = p.parse_args()
    win = ui.find_window(o.title)
    ui.focus(win)
    held = None
    if o.hold:
        held = subprocess.Popen([ui.HELPER, "key", str(ui.KEYS[o.hold]), str(o.seconds)])
    if o.drive:
        held = subprocess.Popen(["/bin/bash", "-c", 'for i in $(seq 1 "$2"); do "$1" key 13 2.8; "$1" key 1 2.8; done', "-", ui.HELPER, str(max(1, round(o.seconds / 5.6)))])
    fps, gpu, res = [], [], ""
    end = time.time() + o.seconds
    try:
        while time.time() < end:
            items = ui.read(win, (0.78, 0, 0.22, 0.31))  # only the overlay, to keep the reading cheap
            f, g = value(items, "fps"), value(items, "gpu")
            ms = value(items, "frame")
            if f is None and ms:  # the scenery can hide the label
                f = round(1000 / ms, 2)
            if f is not None and 1 < f < 500:
                fps.append(f)
            if g is not None:
                gpu.append(g)
            for i in items:
                m = re.fullmatch(r"(\d{3,4})\s*[x×х]\s*(\d{3,4})", i["text"].strip())
                if m:
                    res = "x".join(m.groups())
            time.sleep(1)
    finally:
        if held:
            held.wait()
    if len(fps) < 5:
        sys.exit(f"only {len(fps)} readings: is the overlay on?")
    fps.sort()
    m = re.search(r"Footprint: (\S+ \S+)", subprocess.run(["footprint", str(win["pid"])], capture_output=True, text=True).stdout)
    swap = re.search(r"used = (\S+)", subprocess.run(["sysctl", "vm.swapusage"], capture_output=True, text=True).stdout).group(1)
    row = dict(time=time.strftime("%F %T"), label=o.label, resolution=res, readings=len(fps), avg=round(statistics.mean(fps), 1),
               low5=round(fps[len(fps) // 20], 1), min=fps[0], max=fps[-1], gpu_ms=round(statistics.mean(gpu), 1) if gpu else "", memory=m.group(1) if m else "", swap=swap)
    print(row)
    path = os.path.join(ui.ROOT, "build", "bench.csv")
    new = not os.path.exists(path)
    with open(path, "a", newline="") as f:
        w = csv.DictWriter(f, row)
        if new:
            w.writeheader()
        w.writerow(row)


if __name__ == "__main__":
    main()
