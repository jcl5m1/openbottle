#!/usr/bin/env python3
"""Read and operate a Windows program's menus with text recognition.

  ui.py windows                      list Wine windows
  ui.py --title T text               print the text on screen
  ui.py --title T click "Settings"   click matching text (waits up to --timeout)
  ui.py --title T wait "Play"        wait for text
  ui.py --title T key esc|enter|w... [seconds]
  ui.py --title T drag -- -200 0     hold the right button and move from the middle (turns the camera)
  ui.py --title T scroll 5           turn the scroll wheel (negative is down)
  ui.py --title T shot out.png       save a picture of that window only
Input is only sent while the chosen window is in front.
"""
import argparse, difflib, json, os, struct, subprocess, sys, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HELPER = os.path.join(ROOT, "build", "uihelper")
KEYS = dict(esc=53, enter=36, space=49, tab=48, up=126, down=125, left=123, right=124, w=13, a=0, s=1, d=2,
            e=14, q=12, f=3, r=15, m=46, h=4, c=8, x=7, z=6, v=9, i=34, shift=56)


def helper(*args):
    r = subprocess.run([HELPER, *map(str, args)], capture_output=True, text=True)
    if r.returncode:
        sys.exit(r.stderr.strip())
    return r.stdout.strip()


def windows():
    return json.loads(helper("windows"))


def find_window(title):
    hits = [w for w in windows() if title.lower() in w["title"].lower() and w["w"] > 200]
    if not hits:
        sys.exit(f"no window titled {title!r}")
    return max(hits, key=lambda w: w["w"] * w["h"])


def shot(win, path):
    subprocess.run(["screencapture", "-x", "-o", "-l", str(win["id"]), path], check=True)


def read(win, crop=None):
    """Text in the window, as boxes in fractions of the window. crop = (x, y, w, h), also fractions."""
    # Tesseract runs on the CPU only: Apple's recogniser competes with the game for the GPU and Neural Engine.
    with tempfile.TemporaryDirectory() as d:
        path = os.path.join(d, "s.png")
        shot(win, path)
        with open(path, "rb") as f:
            W, H = struct.unpack(">II", f.read(24)[16:24])
        ox = oy = 0
        if crop:
            ox, oy = round(crop[0] * W), round(crop[1] * H)
            helper("crop", path, path, *crop, 1)
        paths = [path]
        if not crop:  # a second reading that keeps only near-white text
            paths.append(os.path.join(d, "mask.png"))
            helper("mask", path, paths[1])
        jobs = [subprocess.Popen(["tesseract", p, "-", "--psm", "11", "tsv"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True,
                                 env={**os.environ, "OMP_THREAD_LIMIT": "1"}) for p in paths]
        tables = [j.communicate(timeout=30)[0] for j in jobs]
    return merge([phrases(t, ox, oy, W, H) for t in reversed(tables)])


def merge(readings):
    """All of the first reading, plus phrases from the second where the first saw nothing."""
    out = list(readings[0])
    for r in readings[1:]:
        for i in r:
            if not any(i["x"] < o["x"] + o["w"] and o["x"] < i["x"] + i["w"] and abs(i["y"] + i["h"] / 2 - o["y"] - o["h"] / 2) < 0.01 for o in readings[0]):
                out.append(i)
    return out


def phrases(tsv, ox, oy, W, H):
    words = []
    for line in tsv.splitlines()[1:]:
        c = line.split("\t")
        if len(c) == 12 and float(c[10]) > 30 and c[11].strip():
            words.append([int(c[6]) + ox, int(c[7]) + oy, int(c[8]), int(c[9]), c[11].strip()])
    lines = []
    for x, y, w, h, t in sorted(words):  # join neighbouring words into phrases
        for l in lines:
            if abs(y + h / 2 - l[1] - l[3] / 2) < 0.6 * max(h, l[3]) and -5 < x - l[0] - l[2] < 1.1 * max(h, l[3]):
                top = min(y, l[1])
                l[3] = max(y + h, l[1] + l[3]) - top
                l[1], l[2], l[4] = top, x + w - l[0], l[4] + " " + t
                break
        else:
            lines.append([x, y, w, h, t])
    return [dict(text=t, x=x / W, y=y / H, w=w / W, h=h / H) for x, y, w, h, t in lines]


def match(items, want):
    want = want.lower().strip()
    def score(i):
        t = i["text"].lower().strip()
        return 1.0 if t == want else 0.95 if want in t.split("  ") else 0.9 if want in t else difflib.SequenceMatcher(None, t, want).ratio()
    best = max(items, key=score, default=None)
    return best if best and score(best) >= 0.8 else None


def focus(win):
    for _ in range(8):
        if helper("active") == str(win["pid"]):
            return
        helper("front", win["pid"])
        time.sleep(0.4)
    sys.exit("window is not in front, so no input was sent")


def wait(title, want, timeout):
    end = time.time() + timeout
    while True:
        win = find_window(title)
        hit = match(read(win), want)
        if hit or time.time() > end:
            return win, hit
        time.sleep(0.5)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--title", default="over the hill")
    p.add_argument("--timeout", type=float, default=10)
    p.add_argument("cmd", choices=["windows", "text", "click", "wait", "key", "shot", "clickat", "moveto", "drag", "scroll"])
    p.add_argument("args", nargs="*")
    o = p.parse_args()
    if o.cmd == "windows":
        for w in windows():
            print(w)
        return
    if o.cmd in ("click", "wait"):
        win, hit = wait(o.title, o.args[0], o.timeout)
        if not hit:
            sys.exit(f"text not found: {o.args[0]!r}")
        if o.cmd == "click":
            focus(win)
            helper("click", win["x"] + (hit["x"] + hit["w"] / 2) * win["w"], win["y"] + (hit["y"] + hit["h"] / 2) * win["h"])
        print(o.cmd, repr(hit["text"]))
        return
    win = find_window(o.title)
    if o.cmd == "text":
        for i in sorted(read(win), key=lambda i: (round(i["y"], 2), i["x"])):
            print(f'{i["x"] + i["w"] / 2:.3f} {i["y"] + i["h"] / 2:.3f}  {i["text"]}')
    elif o.cmd == "shot":
        shot(win, o.args[0])
    elif o.cmd in ("clickat", "moveto"):
        focus(win)
        helper("click" if o.cmd == "clickat" else "move", win["x"] + float(o.args[0]) * win["w"], win["y"] + float(o.args[1]) * win["h"])
    elif o.cmd in ("drag", "scroll"):
        focus(win)
        mid = (win["x"] + win["w"] / 2, win["y"] + win["h"] / 2)
        if o.cmd == "drag":
            helper("drag", *mid, *o.args[:2])
        else:
            helper("move", *mid)
            helper("scroll", o.args[0])
    elif o.cmd == "key":
        focus(win)
        helper("key", KEYS[o.args[0]], *(o.args[1:2] or [0.08]))


if __name__ == "__main__":
    main()
