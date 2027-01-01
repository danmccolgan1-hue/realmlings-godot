#!/usr/bin/env python3
"""0.47.21: Daniel's Retro Diffusion batch of 2027-01-01 into the game. Sources: tools/art/campaign_src/<name>.png (his pictures,
named; nothing repainted there). Writes the portraits, artifacts, crops, map signs, bars, banners, briefing pictures and manifests.
Run from the repo's root: python3 tools/art/campaign_art.py, then Godot --import."""
import json, os, sys
from PIL import Image, ImageDraw, ImageEnhance, ImageOps

SRC, ART = "tools/art/campaign_src/", "assets/art/"
src = lambda n: Image.open(SRC + n + ".png").convert("RGBA")
manifests = {}


def save(im, rel, **m):
    im.save(ART + rel, optimize=True)
    d, f = os.path.split(rel)
    if m:
        p = ART + d + "/manifest.json"
        if p not in manifests:
            manifests[p] = json.load(open(p))
        manifests[p]["images"][f] = m


def icon(name, rel):
    save(src(name), rel, ax=0, ay=0, scale=1)


def sign(name, scale, out=None, anchor="middle", im=None):
    """A picture on the map (marks/common): cut to its outline; scale = its pixels per map unit; anchored at its middle or foot."""
    im = im or src(name)
    im = im.crop(im.getbbox())
    save(im, "marks/common/%s.png" % (out or name), w=im.width, h=im.height, ax=im.width / 2, ay=im.height / 2 if anchor == "middle" else im.height, scale=scale, pixel=True)


# portraits. Daniel: no flat backgrounds: a gradient radiates from behind each figure (light at his head, dark in the corners)
GLOW = {"ensign_martin": ("#7fe0ff", "#0f1a52"), "captain_martin": ("#d8f1ff", "#2358b8"), "king_martin": ("#b58be0", "#2a1842"),
        "captain_anders": ("#ef4a3c", "#3c0a10"), "admiral_acosta": ("#8fd6cc", "#12363f"), "seraphinous": ("#ffe9a0", "#7a4f1c"),
        "necromancer_captive": ("#b48cf0", "#2c1656"), "swampling_envoy": ("#ffd9a0", "#6e3a1c")}
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


HALO = {"ensign_martin": [(22, 37), (18, 37), (74, 25), (76, 40), (16, 38), (80, 40)], "captain_anders": [(22, 30), (11, 35), (72, 15), (82, 35)], "swampling_envoy": [(26, 19), (70, 18), (80, 40), (14, 40), (9, 44), (87, 44)]}   # (points in the old flat halos)


def backdrop(im, tol=30, halo=(), shut=True):
    """The background's pixels: what joins the picture's edge above the shoulders through its own few colors, and the same
    colors shut in between the figure's parts."""
    w, h = im.size
    px = im.load()
    near = lambda a, b: sum((a[i] - b[i]) ** 2 for i in range(3)) < tol * tol
    edge = [(x, y) for y in range(3) for x in range(w)] + [(x, y) for x in (0, 1, w - 2, w - 1) for y in range(50)]
    n = {}
    for q in edge:
        n[px[q]] = n.get(px[q], 0) + 1
    cols = [c for c, k in n.items() if k >= 8]
    cols += [px[q] for q in halo]
    seen, todo = set(), [q for q in edge if any(near(px[q], c) for c in cols)] + list(halo)
    while todo:   # (a step of color in the background, ring by ring, is small; the figure's outline is dark: never crossed)
        q = todo.pop()
        if q in seen:
            continue
        seen.add(q)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            r = (q[0] + dx, q[1] + dy)
            if 0 <= r[0] < w and 0 <= r[1] < h and r not in seen and (near(px[r], px[q]) or px[r] in cols) and max(px[r][:3]) > 60:
                todo.append(r)
    used = {}
    for q in seen:
        used[px[q]] = used.get(px[q], 0) + 1
    main = {c for c, k in used.items() if k >= 40} if shut else set()
    left = {(x, y) for x in range(w) for y in range(h) if px[x, y] in main and (x, y) not in seen}
    while left:   # (bits shut in between the arm and the staff, say)
        bit, todo = set(), [next(iter(left))]
        while todo:
            q = todo.pop()
            if q in left:
                left.discard(q)
                bit.add(q)
                todo += [(q[0] + 1, q[1]), (q[0] - 1, q[1]), (q[0], q[1] + 1), (q[0], q[1] - 1)]
        if len(bit) >= 5:
            seen |= bit
    return seen


def glow(im, light, dark, halo=(), steps=9):
    rgb = lambda c: [int(c[i:i + 2], 16) for i in (1, 3, 5)]
    a, b = rgb(light), rgb(dark)
    for x, y in backdrop(im, halo=halo, shut=not halo):   # (the three with halos share colors with their clothes)
        f = min(1.0, (((x - 47.5) / 62.0) ** 2 + ((y - 36.0) / 62.0) ** 2) ** 0.5)
        f = min(steps, int(f * steps + (BAYER[y % 4][x % 4] + 0.5) / 16)) / steps   # (a few shades, dithered into each other)
        im.putpixel((x, y), tuple(round(a[i] + (b[i] - a[i]) * f) for i in range(3)) + (255,))
    return im


for n, c in GLOW.items():
    im = src("leader_" + n)
    im.putalpha(255)
    save(glow(im, *c, HALO.get(n, ())), "icons/%s/leader_%s.png" % ("swamp" if n == "swampling_envoy" else "realm", n), ax=0, ay=0, scale=1, leader=n)

# artifacts, quest items, crops, the page buttons, defeat
for n in ["art_locket", "art_darkorb", "art_council", "item_bmap", "item_lmap"]:
    icon(n, "icons/common/%s.png" % n)
for rc in ["swamp", "wood"]:
    for c in ["staple", "cash", "fiber"]:
        icon("crop_%s_%s" % (rc, c), "icons/%s/ui_crop_%s.png" % (rc, c))
icon("page_next", "icons/common/cmd_page_next.png")
save(ImageOps.mirror(src("page_next")), "icons/common/cmd_page_prev.png", ax=0, ay=0, scale=1)
src("defeat").save(ART + "ui/defeat.png", optimize=True)

# the map: signs, ways, bars
sign("bridge_side", 1.4)
sign("bridge_up", 1.75)
sign("bridge_diag", 1.3, im=src("bridge_views").crop((0, 0, 128, 64)))
sign("bridge_steep", 1.12, im=src("bridge_views").crop((0, 64, 128, 128)))
# the forest path and the passage: of his 8 directions the 4 whose mouth you can see (front, turned right, turned left,
# from the side). The path's leaves and grass take the greens of the trees it stands among (Daniel: it has to match them)
def ramp_of(files, want):
    """The colors of these tree pictures that `want` picks, dark to light: [(brightness 0..1, color)]."""
    n = {}
    for f in files:
        im = Image.open(ART + "map/common/%s.png" % f).convert("RGBA")
        for c in im.get_flattened_data():
            if c[3] > 200 and want(c):
                n[c[:3]] = n.get(c[:3], 0) + 1
    top = sorted((lum(c), c) for c, k in n.items() if k >= 8)
    lo, hi = top[0][0], top[-1][0]
    return [((l - lo) / max(1.0, hi - lo), c) for l, c in top]


lum = lambda c: 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]
leaf = lambda c: c[1] > c[0] + 6 and c[1] >= c[2] - 4 and max(c[:3]) - min(c[:3]) > 0.22 * max(c[:3])
bark = lambda c: c[0] >= c[1] and c[0] >= c[2] - 4 and lum(c) > 24
SAND = [(i / 4.0, tuple(int(h[j:j + 2], 16) for j in (1, 3, 5))) for i, h in enumerate(["#8a5a34", "#a97540", "#c8924f", "#dcaa5e", "#eabb6c"])]


# where each view's opening is (middle, half width, half height), in the 120 x 96 picture
HOLE = {"front": (62, 54, 17, 27), "right": (70, 57, 19, 23), "left": (55, 57, 19, 23), "side": (76, 57, 9, 17)}


def deepen(im, d):
    """Daniel: the opening has to read as a way in: dark in its depth, and no light showing between the trunks beside it."""
    cx, cy, rx, ry = HOLE[d]
    out = im.copy()
    for y in range(im.height):
        for x in range(im.width):
            c = im.getpixel((x, y))
            e = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
            if e < 1.0:
                k = 1.0 - min(1.0, (1.0 - e) * 2.2)   # (0 in the depth, 1 at its rim)
                if y > cy + ry * 0.45:   # (the path's own end comes out of the dark)
                    k = max(k, (y - cy - ry * 0.45) / (ry * 0.45))
                if not c[3]:
                    c = (16, 26, 22, 255)
                out.putpixel((x, y), tuple(round(a * (1 - k) + b * k) for a, b in zip((7, 11, 10), c)) + (255,))
            elif c[3] and 44 < y < 72 and leaf(c) and lum(c) > 48:
                out.putpixel((x, y), tuple(round(v * 0.45) for v in c[:3]) + (255,))
    return out


def restone(im):
    """The passage in the greys of the mountains it goes through (its timber, its dark and its glow as they are)."""
    grey = lambda c: max(c[:3]) - min(c[:3]) < 40 and 30 < lum(c) < 215
    rock = ramp_of(["mtn0_L", "mtn1_L", "mtn2_L"], grey)
    own = sorted(lum(c) for c in im.get_flattened_data() if c[3] and stone(c))
    lo, hi = own[len(own) // 50], own[-len(own) // 50]
    for y in range(im.height):
        for x in range(im.width):
            c = im.getpixel((x, y))
            if c[3] and stone(c):
                t = max(0.0, min(1.0, (lum(c) - lo) / (hi - lo)))
                im.putpixel((x, y), min(rock, key=lambda r: abs(r[0] - t))[1] + (255,))
    return im


stone = lambda c: lum(c) > 40 and c[0] - c[2] < 14 and not (c[2] > c[1] + 14 and c[0] > c[1])   # (not the timber, not the purple glow)


def retree(im, files, sand, d):
    """A view of the path in the colors of these trees: leaves, trunks, and under palms sand for grass."""
    foot = im.getbbox()[3]
    green = ramp_of(files, lambda c: leaf(c) and c[1] < 200)
    brown = ramp_of(files, bark)
    own = sorted(lum(c) for c in im.get_flattened_data() if c[3] and leaf(c))
    lo, hi = own[len(own) // 50], own[-len(own) // 100]
    pick = lambda ramp, t: min(ramp, key=lambda r: abs(r[0] - max(0.0, min(1.0, t))))[1] + (255,)
    for y in range(im.height):
        for x in range(im.width):
            c = im.getpixel((x, y))
            if not c[3]:
                continue
            if leaf(c):
                t = (lum(c) - lo) / (hi - lo)
                if sand and y > foot - 24 + 4 * ((x * 7) % 3 == 0):
                    im.putpixel((x, y), pick(SAND, 0.25 + t))
                else:
                    im.putpixel((x, y), pick(green, t))
            elif 22 < lum(c) < 62:   # (the trunks; his outline stays black, the path and the stones as they are)
                im.putpixel((x, y), pick(brown, (lum(c) - 22) / 60.0))
    return deepen(im, d)


SEEN = {"front": (1, 0), "right": (0, 0), "left": (2, 0), "side": (0, 1)}
TREES = {"wood": ["tree0_L", "tree1_L", "pine0_L", "pine1_L"], "swamp": ["cypress0_L", "cypress1_L"], "mangrove": ["mangrove_L"], "palms": ["palm0_L", "palm1_L"]}
for d, (cx, cy) in SEEN.items():
    sign("passage_" + d, 1.25, anchor="foot", im=restone(src("passage_views").crop((cx * 112, cy * 112, cx * 112 + 112, cy * 112 + 112))))
    for t, files in TREES.items():
        im = src("forest_views").crop((cx * 120, cy * 96, cx * 120 + 120, cy * 96 + 96))
        sign("forest_%s_%s" % (t, d), 1.15, anchor="foot", im=retree(im, files, t == "palms", d))
sign("survey_stake", 1.7, anchor="foot")
sign("order_flag", 1.05, anchor="foot")
sign("move_mark", 1.0)
sign("spotted", 1.15)
sign("bubble_ask", 1.6)
sign("bubble_flee", 1.6)
sign("badge_siege", 1.1)
for n in ["pop_block", "pop_parry", "pop_riposte", "pop_crit", "stun"]:
    sign(n, 1.4)
sign("ui_wounded", 1.1)
sign("ui_healing", 1.1)
sign("plate_power", 1.0)
for n in ["bar_cast", "bar_small", "bar_large", "bar_battle"]:   # (PixBars knows where each one's channel lies: not cut)
    im = src(n)
    save(im, "marks/common/%s.png" % n, w=im.width, h=im.height, ax=im.width / 2, ay=im.height / 2, scale=1, pixel=True)

# the notification banners: the grey cloth in its color, the emblem on it
CLOTH = {"government": "#3f78e0", "military": "#c93a3a", "magic": "#a98be0", "dxwar": "#c93a3a", "dxpeace": "#4aa857", "dxreq": "#7d4cb8",
         "truce": "#c93a3a", "peace": "#4aa857", "wptimer": "#9aa0ae", "army_exhaustion": "#6a4a86", "empty_plots": "#5c9a4e",
         "upgrade": "#3f78e0", "earthquake": "#a8743f", "overlimit": "#dd8a2c", "denroom": "#8f9a48"}
blank = src("banner_blank")
for n, c in CLOTH.items():
    col = tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))
    im = blank.copy()
    for y in range(12, im.height):
        for x in range(im.width):
            r, g, b, a = im.getpixel((x, y))
            if a and max(r, g, b) - min(r, g, b) < 22 and r > 90:   # (the grey cloth, not its gold, outline or stitching)
                k = r / 190.0
                im.putpixel((x, y), tuple(min(255, int(v * k)) for v in col) + (a,))
    e = src("emblem_" + n)
    e = e.crop(e.getbbox())
    im.alpha_composite(e, (32 - e.width // 2, 38 - e.height // 2))
    save(im, "flags/common/flag_%s.png" % n, ax=0, ay=0, scale=1)

# briefings
# the backgrounds are Daniel's larger pictures (Campaign Art/Campaign_<n>_background.png, 2000 x 2000 from Grok), a 1920 x 1080
# window of each at full size: python3 tools/art/campaign_art.py <that folder> cuts them again
if len(sys.argv) > 1:
    for n, f, y in [("realm_1", "Campaign_1_background", 700), ("realm_2", "Campaign_2_Background", 545), ("realm_3a", "Campaign_3A_background", 800), ("realm_3b", "Campaign_3B_background", 520)]:
        Image.open("%s/%s.png" % (sys.argv[1], f)).convert("RGB").crop((40, y, 1960, y + 1080)).save(ART + "briefings/%s.png" % n, optimize=True)
fr = src("briefing_frame")
fr = fr.crop(fr.getbbox())
fr.save(ART + "ui/briefing_frame.png", optimize=True)
st = src("briefing_start")
st = st.crop(st.getbbox())
sm = src("briefing_button")
sm = sm.crop(sm.getbbox())
wide = Image.new("RGBA", (75, sm.height))   # (the small button, its middle drawn out to the Exit and Replay boxes' shape)
wide.paste(sm.crop((0, 0, 26, sm.height)), (0, 0))
wide.paste(sm.crop((14, 0, 37, sm.height)), (26, 0))
wide.paste(sm.crop((26, 0, sm.width, sm.height)), (49, 0))
for n, im in [("briefing_start", st), ("briefing_exit", wide), ("briefing_replay", wide)]:
    im.save(ART + "ui/%s.png" % n, optimize=True)
    for suf, k in [("_hover", 1.22), ("_pressed", 0.78)]:
        a = im.getchannel("A")
        o = ImageEnhance.Brightness(im.convert("RGB")).enhance(k).convert("RGBA")
        o.putalpha(a)
        o.save(ART + "ui/%s%s.png" % (n, suf), optimize=True)

for p, m in manifests.items():
    raw = open(p).read()
    open(p, "w").write(json.dumps(m, indent=2 if "marks" in p else 1, ensure_ascii=False) + ("\n" if raw.endswith("\n") else ""))
