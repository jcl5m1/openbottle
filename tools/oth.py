#!/usr/bin/env python3
"""over the hill: read and change graphics settings from the open GRAPHICS page (full screen, 16:10).

  oth.py show basic|advanced
  oth.py set basic Resolution "1280 X 800" left     press the left arrow until the value matches (or right)
"""
import difflib, os, re, subprocess, sys, tempfile, time
import ui

T = "over the hill"
BASIC = dict(zip(["Display", "Resolution", "VSync", "VSync Rate", "Framerate Cap", "Quality", "Anti-Aliasing", "Upscaling Quality"],
                 [.169, .202, .237, .270, .302, .337, .370, .404]))
ADVANCED = dict(zip(["Ambient Occlusion", "Bloom", "Film Grain", "Lens Dirt", "Motion Blur", "Lighting Quality", "Volumetric Light",
                     "Shadow Distance", "Headlight Shadows", "Vegetation Distance", "Vegetation Density", "Post Processing Quality",
                     "Texture Quality", "Terrain LOD Quality", "Tire Tracks Quality", "Soft Shadow Quality"],
                    [.169 + .0335 * i for i in range(16)]))
PAGES = dict(basic=BASIC, advanced=ADVANCED)


def cells(ys):
    """Read the value column at each height, all from one picture."""
    win = ui.find_window(T)
    with tempfile.TemporaryDirectory() as d:
        full = os.path.join(d, "f.png")
        ui.shot(win, full)
        out = []
        for n, y in enumerate(ys):
            c = os.path.join(d, f"{n}.png")
            ui.helper("crop", full, c, .29, y - .013, .134, .026, 1)
            out.append(subprocess.run(["tesseract", c, "-", "--psm", "7"], capture_output=True, text=True).stdout.strip())
    return out


def align(rows):
    """Move the row heights to match the labels on screen: the layout shifts with the resolution's shape."""
    seen = [i for i in ui.read(ui.find_window(T)) if i["x"] < .07]
    diffs = []
    for k, y in rows.items():
        for i in seen:
            if i["text"].strip().lower().startswith(k.lower()) and (k != "VSync" or "rate" not in i["text"].lower()):
                diffs.append(i["y"] + i["h"] / 2 - y)
    if len(diffs) < 3:
        sys.exit("this settings page is not open")
    d = sorted(diffs)[len(diffs) // 2]
    return {k: y + d for k, y in rows.items()}


def same(a, b):
    a, b = (re.sub(r"[^a-z0-9]", "", s.lower()) for s in (a, b))
    if re.search(r"\d{3}", b):
        return a == b
    return a == b or difflib.SequenceMatcher(None, a, b).ratio() >= 0.8


def press(y, right):
    win = ui.find_window(T)
    ui.focus(win)
    for x in (0.09, 0.437 if right else 0.275):   # the first click only selects the row
        ui.helper("click", win["x"] + x * win["w"], win["y"] + y * win["h"])
        time.sleep(0.15)
    time.sleep(0.5)


def main():
    c, page, *a = sys.argv[1:]
    rows = align(PAGES[page])
    if c == "show":
        for k, v in zip(rows, cells(rows.values())):
            print(f"{k}: {v}")
        return
    name, want, side = a
    seen = []
    for _ in range(18):
        seen.append(cells([rows[name]])[0])
        if same(seen[-1], want):
            print(f"{name}: {seen[-1]}")
            return
        press(rows[name], side == "right")
        if name in ("Display", "Resolution"):
            time.sleep(1.5)
            rows = align(PAGES[page])   # a new shape moves the rows
    sys.exit(f"{name}: did not reach {want!r}; saw {seen}")


if __name__ == "__main__":
    main()
