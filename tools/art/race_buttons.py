"""0.47.0: the race-colored buttons (ui_btn_realm / _swamp / _wood _normal, _hover, _pressed, _disabled .png) from the
gold pixel-art button (ui_btn_main_*): each pixel keeps its brightness, the gold turns into the race's color.
Run from the repo's root: python3 tools/art/race_buttons.py  (then import in Godot)"""
import json
import numpy as np
from PIL import Image

UI = "assets/art/ui/"
RACES = {"realm": (38, 88, 190), "swamp": (122, 186, 92), "wood": (104, 60, 172)}
LUM = np.array([0.299, 0.587, 0.114])
BASE = float(np.dot((220, 169, 65), LUM))   # the gold button's flat middle


def tint(im, col, f):
    a = np.asarray(im.convert("RGBA")).astype(float)
    k = (a[..., :3] @ LUM / BASE)[..., None]
    c = np.array(col, float) * f
    out = np.where(k <= 1, c * k, c + (255 - c) * np.clip((k - 1) * 1.6, 0, 1))
    a[..., :3] = np.clip(out, 0, 255)
    return Image.fromarray(a.astype("uint8"))


man = json.load(open(UI + "manifest.json"))
for race, col in RACES.items():
    for st, f in {"normal": 1.0, "hover": 1.18, "pressed": 0.85, "disabled": 0.72}.items():
        # (one picture for every state, so the button keeps its size)
        if race == "swamp" and st == "disabled":
            f = 0.86   # (its brown letters need the green light)
        im = tint(Image.open(UI + "ui_btn_main_normal.png"), col, f)
        name = "ui_btn_%s_%s.png" % (race, st)
        im.save(UI + name)
        man["images"][name] = dict(man["images"]["ui_btn_main_normal.png"])
man["images"] = dict(sorted(man["images"].items()))
json.dump(man, open(UI + "manifest.json", "w"), indent=1, ensure_ascii=False)
