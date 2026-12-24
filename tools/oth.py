#!/usr/bin/env python3
"""over the hill: change graphics settings from the open GRAPHICS page.

  oth.py options "Resolution"        list what a setting offers
  oth.py set "Resolution=1280 X 720" "Quality=LOW" ...
  oth.py show
"""
import re, sys, time
import ui

T = "over the hill"


def rows():
    win = ui.find_window(T)
    items = [i for i in ui.read(win) if i["x"] < 0.47 and i["y"] > 0.1]
    out = {}
    for i in items:
        cy = i["y"] + i["h"] / 2
        if i["x"] < 0.1:
            v = [j for j in items if j["x"] > 0.27 and abs(j["y"] + j["h"] / 2 - cy) < 0.012]
            out[i["text"].strip()] = (re.sub(r"[^\w ()%.:/+-]", "", v[0]["text"]).strip() if v else "", cy)
    return win, out


def step(name, right=True):
    win, r = rows()
    key = next((k for k in r if k.lower().startswith(name.lower())), None)
    if not key:
        sys.exit(f"no setting {name!r}; found {list(r)}")
    ui.focus(win)
    y = win["y"] + r[key][1] * win["h"]
    ui.helper("click", win["x"] + 0.09 * win["w"], y)  # the first click only selects the row
    time.sleep(0.2)
    ui.helper("click", win["x"] + (0.437 if right else 0.275) * win["w"], y)
    time.sleep(0.8)
    return value(name)


def value(name):
    r = rows()[1]
    return next((v[0] for k, v in r.items() if k.lower().startswith(name.lower())), None)


def norm(s):
    return re.sub(r"[\s×х]", lambda m: "" if m.group().isspace() else "x", (s or "").lower())


def options(name):
    start = cur = value(name)
    seen = [cur]
    for right in (True, False):   # some lists wrap round, others stop at each end
        last = value(name)
        for _ in range(30):
            cur = step(name, right)
            if cur == last or (cur in seen and right):
                break
            if cur not in seen:
                seen.append(cur)
            last = cur
    set_(name, start)
    return seen


def set_(name, want):
    for right in (True, False):
        last = None
        for _ in range(30):
            cur = value(name)
            if norm(cur) == norm(want):
                return
            if cur == last:
                break
            last = cur
            step(name, right)
    sys.exit(f"{name}: could not reach {want!r}, now {value(name)!r}")


if __name__ == "__main__":
    c, *a = sys.argv[1:] or ["show"]
    if c == "options":
        for n in a:
            print(n, options(n))
    elif c == "set":
        for p in a:
            set_(*p.split("=", 1))
    for k, v in rows()[1].items():
        print(f"{k}: {v[0]}")
