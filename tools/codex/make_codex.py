"""Realmlings Codex: a PDF inventory of everything a future in-game codex would hold.

Reads the game's own tables (data/web/*.json, data/quests.json) and a dump of the race-adjusted tables from the
running game (written by tools/codex/codex_dump.gd), so names, costs and stats are what each race sees.
"""
import glob, json, os, sys
from reportlab.lib.pagesizes import letter
from reportlab.lib.units import inch
from reportlab.lib import colors
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.enums import TA_CENTER
from reportlab.platypus import (BaseDocTemplate, PageTemplate, Frame, Paragraph, Spacer, Table, TableStyle,
                                Image, PageBreak, KeepTogether, NextPageTemplate, Flowable)
from reportlab.platypus.tableofcontents import TableOfContents
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont

# Run: python3 tools/codex/make_codex.py <repo> <out.pdf> [dump.json]  (needs reportlab; the dump comes from
# tools/codex/codex_dump.gd, run first)
REPO = sys.argv[1]
OUT = sys.argv[2]
DUMP = sys.argv[3] if len(sys.argv) > 3 else "/tmp/codex_dump.json"
ICONS = os.path.join(REPO, "assets/art/icons")
FONTS = os.path.join(REPO, "assets/fonts")

# --- data -------------------------------------------------------------------------------------------------------
C = {}
for f in sorted(glob.glob(os.path.join(REPO, "data/web/*.json"))):
    d = json.load(open(f))
    if isinstance(d, dict):
        C.update(d)
Q = json.load(open(os.path.join(REPO, "data/quests.json")))
D = json.load(open(DUMP))
RACES = ["realm", "swamp", "wood"]
RN = {"realm": "Realmlings", "swamp": "Swamplings", "wood": "Woodlings"}
RN1 = {"realm": "Realmling", "swamp": "Swampling", "wood": "Woodling"}
HOME = {"realm": "grassland", "swamp": "swamp", "wood": "forest"}
VERSION = "0.19.7"

# --- fonts and styles -------------------------------------------------------------------------------------------
pdfmetrics.registerFont(TTFont("Body", os.path.join(FONTS, "Alegreya-Regular.ttf")))
pdfmetrics.registerFont(TTFont("Body-Bold", os.path.join(FONTS, "Alegreya-Bold.ttf")))
pdfmetrics.registerFont(TTFont("Body-Italic", os.path.join(FONTS, "Alegreya-Italic.ttf")))
pdfmetrics.registerFont(TTFont("Body-Semi", os.path.join(FONTS, "Alegreya-SemiBold.ttf")))
pdfmetrics.registerFont(TTFont("Title", os.path.join(FONTS, "CinzelDecorative-Bold.ttf")))
pdfmetrics.registerFont(TTFont("Title-Reg", os.path.join(FONTS, "CinzelDecorative-Regular.ttf")))
pdfmetrics.registerFont(TTFont("Sym", os.path.join(FONTS, "DejaVuSans.ttf")))
from reportlab.lib.fonts import addMapping
addMapping("Body", 0, 0, "Body"); addMapping("Body", 1, 0, "Body-Bold"); addMapping("Body", 0, 1, "Body-Italic"); addMapping("Body", 1, 1, "Body-Bold")

INK = colors.HexColor("#2b2118")
MUTED = colors.HexColor("#6f6152")
PAPER = colors.HexColor("#faf3e3")
LINE = colors.HexColor("#c9b896")
HEAD_BG = colors.HexColor("#efe2c4")
RACE_COL = {"realm": colors.HexColor("#3f72d9"), "swamp": colors.HexColor("#4f8a2e"), "wood": colors.HexColor("#2e7d5b")}
TREE_COL = {"gov": colors.HexColor("#3f72d9"), "mil": colors.HexColor("#c8473d"), "mag": colors.HexColor("#7a55c9")}

S = {
    "body": ParagraphStyle("body", fontName="Body", fontSize=10.5, leading=13.6, textColor=INK, spaceAfter=5),
    "small": ParagraphStyle("small", fontName="Body", fontSize=8.6, leading=10.4, textColor=INK),
    "smallb": ParagraphStyle("smallb", fontName="Body-Bold", fontSize=8.8, leading=10.4, textColor=INK),
    "cell": ParagraphStyle("cell", fontName="Body", fontSize=8.8, leading=10.6, textColor=INK),
    "cellb": ParagraphStyle("cellb", fontName="Body-Bold", fontSize=9.2, leading=10.8, textColor=INK),
    "head": ParagraphStyle("head", fontName="Body-Bold", fontSize=8.6, leading=10, textColor=INK),
    "note": ParagraphStyle("note", fontName="Body-Italic", fontSize=9.4, leading=12, textColor=MUTED, spaceAfter=6),
    "h1": ParagraphStyle("h1", fontName="Title", fontSize=22, leading=27, textColor=INK, spaceAfter=10, spaceBefore=0),
    "h2": ParagraphStyle("h2", fontName="Title", fontSize=14, leading=18, textColor=INK, spaceBefore=12, spaceAfter=6),
    "h3": ParagraphStyle("h3", fontName="Body-Bold", fontSize=12, leading=15, textColor=INK, spaceBefore=8, spaceAfter=3),
    "toc1": ParagraphStyle("toc1", fontName="Body-Bold", fontSize=11.5, leading=16, textColor=INK, leftIndent=0),
    "toc2": ParagraphStyle("toc2", fontName="Body", fontSize=10, leading=13, textColor=INK, leftIndent=18),
}

# --- helpers ----------------------------------------------------------------------------------------------------
def esc(s):
    return str(s).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def num(v):
    if v is None:
        return "—"
    if isinstance(v, float) and v.is_integer():
        return str(int(v))
    if isinstance(v, float):
        return ("%.2f" % v).rstrip("0").rstrip(".")
    return str(v)


def cost(c):
    if not c:
        return "free"
    return ", ".join("%s %s" % (num(v), k) for k, v in c.items() if v)


def icon(path, size=0.36 * inch):
    for p in ([path] if isinstance(path, str) else path):
        full = os.path.join(ICONS, p)
        if os.path.exists(full):
            return Image(full, width=size, height=size, mask="auto")
    return ""


def uid(k):
    return k.replace("-", "_").replace(":", "_").lower()


def P(t, st="cell"):
    return Paragraph(t, S[st])


def table(rows, widths, head=True, zebra=True, valign="MIDDLE"):
    data = [[(P(c, "head") if (head and i == 0 and isinstance(c, str)) else (P(c) if isinstance(c, str) else c))
             for c in r] for i, r in enumerate(rows)]
    t = Table(data, colWidths=widths, repeatRows=1 if head else 0)
    st = [("VALIGN", (0, 0), (-1, -1), valign), ("LINEBELOW", (0, 0), (-1, -1), 0.4, LINE),
          ("LEFTPADDING", (0, 0), (-1, -1), 4), ("RIGHTPADDING", (0, 0), (-1, -1), 4),
          ("TOPPADDING", (0, 0), (-1, -1), 3), ("BOTTOMPADDING", (0, 0), (-1, -1), 3)]
    if head:
        st += [("BACKGROUND", (0, 0), (-1, 0), HEAD_BG), ("LINEBELOW", (0, 0), (-1, 0), 0.9, INK)]
    if zebra:
        for i in range(1 if head else 0, len(rows)):
            if i % 2 == 0:
                st.append(("BACKGROUND", (0, i), (-1, i), colors.HexColor("#f4ead3")))
    t.setStyle(TableStyle(st))
    return t


class H(Paragraph):
    """A heading that also goes into the table of contents."""
    def __init__(self, text, level):
        super().__init__(text, S["h1" if level == 0 else "h2"])
        self.level = level
        self.toc_text = text


class Rule(Flowable):
    def __init__(self, w, col=LINE, th=0.8):
        super().__init__(); self.w = w; self.col = col; self.th = th
    def wrap(self, *a):
        return self.w, 4
    def draw(self):
        self.canv.setStrokeColor(self.col); self.canv.setLineWidth(self.th); self.canv.line(0, 2, self.w, 2)


class Doc(BaseDocTemplate):
    def afterFlowable(self, f):
        if isinstance(f, H):
            key = "h%d" % id(f)
            self.canv.bookmarkPage(key)
            self.canv.addOutlineEntry(f.toc_text, key, level=f.level, closed=f.level > 0)
            self.notify("TOCEntry", (f.level, f.toc_text, self.page, key))


W, Hh = letter
M = 0.7 * inch
FW = W - 2 * M


def page_bg(c, d):
    c.saveState()
    c.setFillColor(PAPER); c.rect(0, 0, W, Hh, stroke=0, fill=1)
    c.setStrokeColor(LINE); c.setLineWidth(0.8); c.rect(M * 0.55, M * 0.55, W - M * 1.1, Hh - M * 1.1, stroke=1, fill=0)
    c.setFont("Body-Italic", 8.5); c.setFillColor(MUTED)
    c.drawString(M, M * 0.62 + 4, "Realmlings Codex — content inventory · game version %s" % VERSION)
    c.drawRightString(W - M, M * 0.62 + 4, str(d.page))
    c.restoreState()


def cover_bg(c, d):
    c.saveState()
    c.setFillColor(PAPER); c.rect(0, 0, W, Hh, stroke=0, fill=1)
    c.setStrokeColor(INK); c.setLineWidth(2); c.rect(M * 0.55, M * 0.55, W - M * 1.1, Hh - M * 1.1, stroke=1, fill=0)
    c.setLineWidth(0.6); c.rect(M * 0.55 + 6, M * 0.55 + 6, W - M * 1.1 - 12, Hh - M * 1.1 - 12, stroke=1, fill=0)
    c.restoreState()


def tech_name(tid):
    for r in RACES:
        for t in D[r]["techs"]:
            if t["id"] == tid:
                return t["name"]
    return tid


def start_text(code, r):
    u = U[r]; b = B[r]
    sc, mg, tw = u["pioneer:B"]["name"], u["mage:A"]["name"], b["magetower"]["name"]
    d = {"mage": "a %s and a %s, +200 of each resource" % (tw, mg),
         "stable": "a Stable (no upkeep), its research and 4 Riders; capital +%d food" % C["LEADER_CAP_FOOD"],
         "shield": "a Barracks, Round Shields and 6 Shield Footmen",
         "forge": "a Forge and its research",
         "lumber": "two Lumber Mills (tree borders made for them)",
         "scouts": "2 more %ss, %s and %s" % (sc, tech_name("stealth"), tech_name("farsight")),
         "ogres": "an Ogre Cave (no upkeep), its research and 4 Ogres; capital +%d food" % C["LEADER_CAP_FOOD"],
         "twin": "a Barracks, Dual Wielding and 6 Twin-Axe Berserkers",
         "navigator": "3 more %ss and 3 Slingers" % sc,
         "champion": "the %s research and a Champion" % b["stable"]["name"],
         "twohand": "a Barracks, Two-Handed Grip and 6 Two-Handed Protectors",
         "farms": "two more Farms",
         "ranger": "2 more %ss and 6 Archers" % sc}
    return d.get(code, code)


def race_list(r):
    if r is None:
        return "All"
    if isinstance(r, list):
        return ", ".join(RN[x] for x in r)
    return RN[r] + " only"


story = []
add = story.append

# --- cover ------------------------------------------------------------------------------------------------------
add(Spacer(1, 1.6 * inch))
add(Paragraph("Realmlings", ParagraphStyle("c0", fontName="Title", fontSize=46, leading=54, alignment=TA_CENTER, textColor=INK)))
add(Paragraph("The Codex", ParagraphStyle("c1", fontName="Title-Reg", fontSize=26, leading=32, alignment=TA_CENTER, textColor=INK)))
add(Spacer(1, 0.25 * inch))
row = [icon("realm/leader_cormac.png", 1.1 * inch), icon("swamp/leader_aarg.png", 1.1 * inch), icon("wood/leader_sariel.png", 1.1 * inch)]
t = Table([row], colWidths=[1.6 * inch] * 3); t.setStyle(TableStyle([("ALIGN", (0, 0), (-1, -1), "CENTER")])); add(t)
add(Spacer(1, 0.3 * inch))
add(Paragraph("A draft inventory of everything an in-game codex could hold: the three races and their leaders, units, "
              "equipment, buildings and technologies; terrain, resources and magic; and how the game's systems work.",
              ParagraphStyle("c2", fontName="Body-Italic", fontSize=12, leading=16, alignment=TA_CENTER, textColor=MUTED)))
add(Spacer(1, 0.25 * inch))
add(Paragraph("Compiled from the game's own data, game version %s, November 2026" % VERSION,
              ParagraphStyle("c3", fontName="Body", fontSize=10.5, leading=14, alignment=TA_CENTER, textColor=MUTED)))
add(NextPageTemplate("page"))
add(PageBreak())

# --- contents ---------------------------------------------------------------------------------------------------
add(Paragraph("Contents", S["h1"]))
toc = TableOfContents()
toc.levelStyles = [S["toc1"], S["toc2"]]
add(toc)
add(Spacer(1, 10))
add(Paragraph("How to read this draft: every table is generated from the game's data files, so names, costs and stats "
              "are the ones each race sees in version %s. Where the three races share a thing under different names, "
              "the names are given side by side. Notes in italics are suggestions for the codex itself." % VERSION, S["note"]))
add(PageBreak())

# =================================================================================================================
# 1. The world: resources and terrain
# =================================================================================================================
add(H("1. Resources and the Economy", 0))
add(Paragraph("Three resources run a nation; research points and mana are earned separately. Every 10 seconds of game time "
              "is a <b>payout</b>: owned provinces pay their yields, buildings add their output, and upkeep is taken.", S["body"]))
res_rows = [["", "Resource", "What it does"],
            [icon("common/res_gold.png", 0.3 * inch), "<b>Gold</b>", "Training units, buildings, outposts, gear, diplomacy. Nothing costs gold upkeep."],
            [icon("common/res_wood.png", 0.3 * inch), "<b>Wood</b>", "Buildings, roads and walls. Buildings use wood as upkeep."],
            [icon("common/res_food.png", 0.3 * inch), "<b>Food</b>", "Feeds units (every unit eats food as upkeep). Running out raises Army Exhaustion."],
            ["", "<b>Research</b>", "Three trees (Government, Military, Magic), each with its own points per payout."],
            ["", "<b>Mana</b>", "Carried by each Mage, Warlock or Druid; spent on spells, regained from Magic towers."]]
add(table(res_rows, [0.45 * inch, 1.0 * inch, FW - 1.45 * inch]))
add(Spacer(1, 8))
add(Paragraph("Economy rules worth a codex entry", S["h3"]))
for t in [
    "<b>Storage.</b> A nation holds at most 2,000 of each resource; Granaries, Storehouses and Banks raise it (Swamplings: the Supply Cache).",
    "<b>Capital.</b> The capital adds +5 gold, wood and food every payout and trains the nation's scouts and builders.",
    "<b>Upkeep.</b> Units eat food, buildings use wood. Units cost no food to train.",
    "<b>Army Exhaustion.</b> Rises every payout you can't feed your army; at 10 the whole army deserts. It falls by 1 every payout you have food to spare.",
    "<b>Province count.</b> Past 10 provinces every technology costs 5% more per province, and past 20 another 15% per province.",
    "<b>Crops.</b> Each Farm grows one crop: a Staple crop (+5 food), a Cash crop (+3 food, +1 gold) or a Fiber crop (+2 wood, no upkeep, one per province). A new crop takes 10 seconds to plant.",
]:
    add(Paragraph(t, S["body"]))
crop_rows = [["Crop", RN["realm"], RN["swamp"], RN["wood"]]]
for k in ["staple", "cash", "fiber"]:
    crop_rows.append(["<b>%s</b>" % k.title()] + [C["CROP_NAMES"][k][r] for r in RACES])
add(table(crop_rows, [1.2 * inch] + [(FW - 1.2 * inch) / 3] * 3))

add(H("2. Terrain and Provinces", 0))
add(Paragraph("The island is cut into provinces. Each has a terrain that sets its yields, how armies fight there and which "
              "race calls it home. A tenth of each terrain is a rarer <b>variant</b> with its own rules.", S["body"]))
ter_base = {"grassland": "1 gold, 2 wood, 3 food (often +1 food)", "forest": "1 gold, 3 wood, 2 food (often +1 wood)",
            "desert": "1 gold (sometimes +1); 25% hide a gold deposit", "swamp": "2 wood, 1 food (sometimes +1)"}
home = {v: RN[k] for k, v in HOME.items()}
ter_rows = [["Terrain", "Base yield per payout", "In battle", "Home of"]]
for k in ["grassland", "forest", "swamp", "desert"]:
    ter_rows.append(["<b>%s</b>" % k.title(), ter_base[k], C["TERRAIN_MOD"][k]["note"].split(": ", 1)[-1], home.get(k, "—")])
add(table(ter_rows, [1.0 * inch, 2.4 * inch, 2.1 * inch, FW - 5.5 * inch]))
add(Spacer(1, 8))
var = [("Drylands", "desert", "1 gold, 1 food, 1 wood", "Golden grass over dry ground: a little of everything. Never borders a forest or mountains."),
       ("Meadow", "grassland", "2 gold, 3 food, 3 wood (25%: +1 more)", "Flowering meadow: Farms here give +3 food each."),
       ("Fae Forest", "forest", "1 gold, 3 food, 5 wood (25%: +1 more)", "An old, enchanted wood: Lumber Mills here harvest +3 wood each."),
       ("Bog", "swamp", "2 gold, 2 food, 2 wood", "Everyone but Swamplings moves at half speed; defenders +30%. Buildings cost double (Swamplings: half).")]
add(KeepTogether([Paragraph("Terrain variants", S["h3"]), table([["Variant", "Of", "Yield", "Rules"]] + [["<b>%s</b>" % a, b.title(), c, d] for a, b, c, d in var],
          [1.0 * inch, 0.85 * inch, 1.75 * inch, FW - 3.6 * inch])]))
add(Spacer(1, 8))
add(Paragraph("Borders", S["h3"]))
for t in ["<b>Open borders</b> can be crossed by anyone allowed in the land beyond.",
          "<b>Mountains</b> block movement. Necromancers can open tunnels; Ogre Caves need a mountain border.",
          "<b>Tree lines</b> block movement except for Woodling Scouts; Herbomancers can open forest paths, and Lumber Mills need a tree border (one per tree border).",
          "<b>Rivers</b> can be bridged with Bridge Building. <b>Palm rings</b> close off the Desert Oasis.",
          "<b>Roads</b> (dirt, gravel, cobblestone) speed units along them; <b>walls</b> (wooden palisade, then stone) close a border except to their owner's gate."]:
    add(Paragraph(t, S["body"]))
add(Paragraph("Unique provinces", S["h3"]))
add(table([["Province", "What it is"],
           ["<b>Death Mountain</b>", "A black mountain the size of a province, walled in by mountains: nobody enters it. Every province around it makes +5 gold, and a dragon circles one of them."],
           ["<b>Desert Oasis</b>", "+10 gold, wood and food. Ringed by palms with one way in, held by a boss; settle it once the boss is beaten."],
           ["<b>Heart of the Forest</b>", "+6 gold, +20 wood, +6 food. Ringed by trees with one way in, held by a boss."]],
          [1.5 * inch, FW - 1.5 * inch]))
add(Paragraph("Set pieces and finds", S["h3"]))
sp = [["Find", "Where", "Gives"]]
for k, v in C["SETPIECES"].items():
    sp.append(["<b>%s</b>" % v["name"], ", ".join(x.title() for x in v["terrain"]),
               "+%d %s research while held%s. <i>%s</i>" % (v["pts"], {"gov": "Government", "mil": "Military", "mag": "Magic"}[v["tree"]],
                                                            (", needs " + v["need"]) if v.get("need") else "", esc(v["blurb"]))])
sp += [["<b>Forgotten Treasure</b>", "Desert", "1 in 8 desert surveys: +200 gold."],
       ["<b>Intact Ruins</b>", "One swamp per map", "Surveying it grants a Tier I Government technology (or 3 minutes of Government research)."],
       ["<b>Hidden Gold Deposit</b>", "25% of deserts, 5% elsewhere", "Found by surveying; the only place a Gold Mine can stand."]]
add(table(sp, [1.7 * inch, 1.3 * inch, FW - 3.0 * inch]))
add(PageBreak())

# =================================================================================================================
# 3. Races and leaders
# =================================================================================================================
add(H("3. The Races", 0))
add(Paragraph("Three races share the island. They play by the same rules with their own names, gear lines, buildings and "
              "schools of magic. A nation may only ally with its own race.", S["body"]))
U = {r: D[r]["units"] for r in RACES}
B = {r: D[r]["builds"] for r in RACES}
rows = [["", RN["realm"], RN["swamp"], RN["wood"]],
        ["Home terrain"] + [HOME[r].title() for r in RACES],
        ["Scout"] + [U[r]["pioneer:B"]["name"] for r in RACES],
        ["Builder"] + [U[r]["mason:A"]["name"] for r in RACES],
        ["Magic user"] + [U[r]["mage:A"]["name"] for r in RACES],
        ["Infantry"] + [D[r]["unit_base"]["inf"]["name"] for r in RACES],
        ["Cavalry"] + [D[r]["unit_base"]["cav"]["name"] for r in RACES],
        ["Ranged"] + [C["RANGED"][r]["name"] for r in RACES],
        ["Signature weapons"] + [C["FAMILY"][f]["name"] + ": " + C["FAMILY"][f]["note"].split(":")[0] for f in ["sword", "axe", "thrust"]],
        ["Armor lines"] + [", ".join(v["name"] for v in C["ARMOR_TYPES"].values() if v["race"] == r) for r in RACES],
        ["Schools of magic"] + [", ".join(v["name"] for v in C["SCHOOLS"].values() if v.get("race") is None or r in (v["race"] if isinstance(v["race"], list) else [v["race"]])) for r in RACES],
        ["Own buildings"] + ["Granary, Storehouse, Bank", "Thug Den, Supply Cache, Sacred Pyre, Ogre Cave, Hot Springs", "Bazaar, Grove, Shrine, Hall of Champions"],
        ["Mounts"] + ["Horses", "Ogres (the Ogre is the mount)", "Champions on foot (no mounts)"]]
add(table([[("<b>%s</b>" % c if j == 0 and i > 0 else c) for j, c in enumerate(r)] for i, r in enumerate(rows)],
          [1.25 * inch] + [(FW - 1.25 * inch) / 3] * 3, valign="TOP"))
add(Spacer(1, 6))
add(Paragraph("Race traits from the rules: Swamplings move at full speed in Bogs, farm swamps from the start (Mushroom Farming) and "
              "build Bog buildings at half price; Woodling Scouts slip through tree borders; another race starts at −100 opinion.", S["note"]))

add(H("4. Leaders", 0))
add(Paragraph("Every nation is led by one of eight leaders of its race. The leader sets the starting kit and a lasting bonus; "
              "a school-of-magic leader locks the nation to that school.", S["body"]))
for r in RACES:
    add(Paragraph(RN[r], S["h2"]))
    rows = [["", "Leader", "School", "Starts with", "Bonus"]]
    for k, v in C["LEADERS"].items():
        if v["race"] != r:
            continue
        sch = C["SCHOOLS"].get(v.get("school"), {}).get("name", "—") if v.get("school") else "—"
        rows.append([icon("%s/leader_%s.png" % (r, k), 0.45 * inch), "<b>%s</b>" % esc(v["full"]), sch,
                     P(esc(start_text(v.get("start"), r)), "small"), P(esc(v["bonus"]), "small")])
    add(table(rows, [0.55 * inch, 1.3 * inch, 0.8 * inch, 1.6 * inch, FW - 4.25 * inch]))
add(PageBreak())

# =================================================================================================================
# 5. Units
# =================================================================================================================
add(H("5. Units", 0))
add(Paragraph("Soldiers are Armory designs: a weapon, armor and (for cavalry) a mount. The tables give each race's starting designs; "
              "every other design is built from the gear in chapter 6. Speed 1.0 is a plain infantryman's pace before armor.", S["body"]))


def unit_row(r, k, role):
    u = U[r].get(k, {}); st = D[r]["dstats"].get(k, {})
    pics = ["%s/unit_%s.png" % (r, uid(k)), "realm/unit_%s.png" % uid(k)] + ["../units/%s/monster_%s_d2.png" % (x, uid(k)) for x in ("realm", "swamp", "wood", "common")]
    return [icon(pics, 0.42 * inch), "<b>%s</b>" % esc(u.get("name", k)), role,
            cost(st.get("cost", u.get("cost"))), cost(st.get("upkeep", u.get("upkeep"))),
            num(st.get("hp")) if st else "—", num(st.get("atk")) if st else "—", num(st.get("armor")) if st else "—",
            num(st.get("speed")) if st else "—", P(esc(u.get("blurb", "")), "small")]


UW = [0.5 * inch, 1.05 * inch, 0.62 * inch, 0.7 * inch, 0.55 * inch, 0.35 * inch, 0.35 * inch, 0.5 * inch, 0.45 * inch]
UW.append(FW - sum(UW))
UH = ["", "Unit", "Role", "Cost", "Upkeep", "HP", "Atk", "Armor", "Speed", "Notes"]
for r in RACES:
    add(Paragraph(RN[r], S["h2"]))
    rows = [UH, unit_row(r, "pioneer:B", "Scout"), unit_row(r, "mason:A", "Builder"), unit_row(r, "mage:A", "Magic user")]
    for d in [x for x in D[r]["designs"] if x.get("builtin")]:
        rows.append(unit_row(r, d["id"], "Cavalry" if d["type"] == "cav" else "Infantry"))
    rows.append(unit_row(r, "rng-" + r, "Ranged"))
    if r == "swamp":
        rows.append(unit_row(r, "thug:A", "Earner"))
    if r == "wood":
        rows.append(unit_row(r, "wd-elem", "Summon"))
    add(table(rows, UW))
add(Paragraph("Neutral creatures", S["h2"]))
rows = [UH]
for k in ["m-ent", "m-zombie", "m-jackal", "m-knuckledragger", "m-ursacub", "m-dunestalker", "m-bogwalker"]:
    rows.append(unit_row("realm", k, "Monster"))
add(table(rows, UW))
add(Spacer(1, 6))
mons = [["Monster pack", "Terrain", "Sizes", "Loot"]]
for k, v in C["MONSTERS"].items():
    if not v.get("terrain") or not v.get("sizes"):
        continue
    mons.append(["<b>%s</b>" % esc(v.get("found", k)).capitalize(), str(v.get("terrain", "—")).title(), "/".join(str(x) for x in v.get("sizes", [])), cost(v.get("loot")) if v.get("loot") else "—"])
add(table(mons, [2.6 * inch, 1.1 * inch, 0.9 * inch, FW - 4.6 * inch]))
add(PageBreak())
add(Paragraph("Bosses", S["h2"]))
rows = [["", "Boss", "Lair", "Power", "HP", "Leaves behind"]]
art_of = {v.get("art"): k for k, v in C["BOSSES"].items()}
for k, v in C["BOSSES"].items():
    a = C["ARTIFACTS"].get(v.get("art"), {})
    rows.append([icon(["../units/%s/monster_b_%s_d2.png" % (x, k) for x in ("realm", "swamp", "wood", "common")] + ["common/art_%s.png" % v.get("art")], 0.4 * inch), "<b>%s</b>" % esc(v["short"]),
                 C["UQ_NAME"].get(v["site"], v["site"]), num(v["power"]), num(D["realm"]["dstats"].get("b-" + k, {}).get("hp")),
                 "<b>%s</b>: %s" % (esc(a.get("name", "")), esc(a.get("desc", ""))) if a else "—"])
add(table(rows, [0.5 * inch, 1.25 * inch, 1.3 * inch, 0.6 * inch, 0.5 * inch, FW - 4.15 * inch]))
add(Paragraph("Also roaming the island: <b>Bandit Gangs</b> (hostile to all; from 30 minutes a new gang appears in unclaimed land every 3 minutes, "
              "power 1,000 and +300 each time) and <b>Lost Travelers</b> (feed them and they join as Footmen, or rob them).", S["body"]))
add(PageBreak())

# =================================================================================================================
# 6. Equipment
# =================================================================================================================
add(H("6. Equipment and the Armory", 0))
add(Paragraph("Every family of weapons has a trait. Polearms and blunt weapons belong to everyone; each race has its own signature family. "
              "Higher tiers need Military research.", S["body"]))
for fam, fv in C["FAMILY"].items():
    who = RN[fv["race"]] + " only" if fv.get("race") else "All races"
    add(Paragraph("%s <font size=9 color='#6f6152'>— %s · %s</font>" % (fv["name"], esc(fv["note"]), who), S["h3"]))
    rows = [["", "Weapon", "Tier", "Attack", "Hands", "Cost", "Research"]]
    for wk in fv["order"]:
        w = C["WEAPONS"][wk]
        rows.append([icon("common/gear_weapon_%s.png" % wk, 0.32 * inch), "<b>%s</b>" % w["name"], num(w["tier"]), num(w["atk"]),
                     "two" if w.get("twoH") else "one", cost(w.get("cost")), tech_name(w["tech"]) if w.get("tech") else "—"])
    add(table(rows, [0.45 * inch, 1.5 * inch, 0.45 * inch, 0.55 * inch, 0.55 * inch, 1.3 * inch, FW - 4.8 * inch]))
add(Paragraph("Champion weapons <font size=9 color='#6f6152'>— Woodlings' Champions only</font>", S["h3"]))
rows = [["", "Weapon", "Family", "Attack", "Cost", "Research"]]
for wk in C["CHAMP_WEAPONS"]:
    w = C["WEAPONS"][wk]
    rows.append([icon("common/gear_weapon_%s.png" % wk, 0.32 * inch), "<b>%s</b>" % w["name"], C["FAMILY"][w["fam"]]["name"], num(w["atk"]), cost(w.get("cost")), tech_name(w["tech"]) if w.get("tech") else "—"])
add(table(rows, [0.45 * inch, 1.6 * inch, 1.3 * inch, 0.6 * inch, 1.2 * inch, FW - 5.15 * inch]))

add(Paragraph("Armor", S["h2"]))
add(Paragraph("Four levels per line; each race has a light, a medium and a heavy line. Prices are 10% below the old web values since 0.19.", S["body"]))
rows = [["", "Armor line", "Race", "Speed", "Armor by level (I–IV)", "Gold by level (I–IV)"]]
for k, v in C["ARMOR_TYPES"].items():
    rows.append([icon("common/gear_armor_%s1.png" % k, 0.32 * inch), "<b>%s</b>" % v["name"], RN[v["race"]], esc(v["note"]),
                 " / ".join(num(x) for x in v["armor"]), " / ".join(num(round(x * 0.9 + 1e-9)) for x in v["gold"])])
add(table(rows, [0.45 * inch, 1.15 * inch, 0.9 * inch, 1.1 * inch, 1.6 * inch, FW - 5.2 * inch]))
add(Paragraph("Shields", S["h3"]))
rows = [["", "Shield", "Armor", "Speed", "Cost", "Research"]]
for k, v in C["SHIELD_DEFS"].items():
    rows.append([icon("common/gear_shield_%s.png" % k, 0.32 * inch), "<b>%s</b>" % v["name"], num(v["armor"]), num(v["speed"]), cost(v["cost"]), tech_name(v["tech"])])
add(table(rows, [0.45 * inch, 1.4 * inch, 0.6 * inch, 0.6 * inch, 1.4 * inch, FW - 4.45 * inch]))
add(Paragraph("<i>Shields need a one-handed weapon. Check for the codex which races may carry them.</i>", S["note"]))

add(Paragraph("Mounts", S["h2"]))
for title, table_k, race in [("Horses (Realmlings)", "HORSES", "realm"), ("Ogres (Swamplings)", "OGRES", "swamp")]:
    add(Paragraph(title, S["h3"]))
    rows = [["", "Mount", "Speed", "+HP", "+Atk", "+Arm.", "Food", "Cost", "Note"]]
    for k, v in C[table_k].items():
        rows.append([icon("common/gear_%s_%s.png" % ("horse" if race == "realm" else "ogre", k), 0.32 * inch), "<b>%s</b>" % v["name"], num(v["speed"]), num(v["hp"]),
                     num(v["atk"]), num(v["armor"]), ("%+d" % v["upFood"]) if v["upFood"] else "0", cost(v["cost"]), P(esc(v["note"]), "small")])
    add(table(rows, [0.45 * inch, 1.2 * inch, 0.45 * inch, 0.4 * inch, 0.4 * inch, 0.5 * inch, 0.4 * inch, 1.05 * inch, FW - 4.85 * inch]))
ch = C["CHAMP"]
add(Paragraph("<b>Champions (Woodlings)</b> fight on foot as the Woodlings' cavalry: %s health, speed %s, armor %s, cost %s, upkeep %s. "
              "They wield the Champion weapons above and wear Ornate armor." % (ch["hp"], ch["speed"], ch["armor"], cost(ch["cost"]), cost(ch["upkeep"])), S["body"]))
add(Paragraph("Magic users' weapons", S["h3"]))
rows = [["", "Weapon", "Line", "Attack", "Hands", "Research"]]
for k, v in C["MAGE_WEAPONS"].items():
    rows.append([icon("common/gear_weapon_%s.png" % k, 0.32 * inch), "<b>%s</b>" % v["name"], v["line"].title(), num(v["atk"]), "two" if v["twoH"] else "one", tech_name(v["tech"]) if v.get("tech") else "—"])
add(table(rows, [0.45 * inch, 1.5 * inch, 0.8 * inch, 0.6 * inch, 0.6 * inch, FW - 3.95 * inch]))
add(PageBreak())

# =================================================================================================================
# 7. Buildings
# =================================================================================================================
add(H("7. Buildings", 0))
add(Paragraph("Settlements grow from Outpost (2 building plots) to Fort (4) to Capital (6). One of each building per province, "
              "except Farms (up to 4) and Lumber Mills (one per tree border). Building takes 30 seconds (Forges and Magic towers 60).", S["body"]))
settle = [["", "Settlement", "Plots", "Notes"],
          [icon("realm/settle_0.png", 0.42 * inch), "<b>Outpost</b>", "2", "25 wood, 30 s, 1 wood upkeep. Needs a surveyed province bordering your land. 4 outposts per fort."],
          [icon("realm/settle_1.png", 0.42 * inch), "<b>Fort</b>", "4", "Upgraded from an outpost: %s, %s s. Fort Charters raise how many you may hold; forts raise walls on their open borders once walls are researched." % (cost(C["FORT_UPGRADE"]["cost"]), C["FORT_UPGRADE"]["time"])],
          [icon("realm/settle_2.png", 0.42 * inch), "<b>Capital</b>", "6", "+5 gold, wood and food every payout; +3 Government research; trains scouts and builders."]]
add(table(settle, [0.55 * inch, 1.1 * inch, 0.5 * inch, FW - 2.15 * inch]))
add(Spacer(1, 8))
order = ["farm", "lumber", "goldmine", "barracks", "stable", "market", "granary", "storehouse", "bank", "forge", "magetower", "temple", "reliquary", "pyre"]
rows = [["", "Building", "Cost", "Upkeep", "Gives", "Needs", "What it does"]]
for k in order:
    names = {r: B[r][k]["name"] for r in RACES if k in B[r] and (k in D[r]["build_order"] or k in ("pyre", "reliquary"))}
    if k == "pyre":
        names = {"swamp": B["swamp"]["pyre"]["name"]}
    nm = "<b>%s</b>" % esc(names.get("realm") or names.get("swamp"))
    alt = ["%s: %s" % (RN[r], esc(n)) for r, n in names.items() if r != "realm" and n != names.get("realm")]
    if alt and "realm" in names:
        nm += "<br/><font size=7.5 color='#6f6152'>%s</font>" % "<br/>".join(alt)
    miss = [RN[r] for r in RACES if r not in names]
    if miss:
        nm += "<br/><font size=7.5 color='#b3261e'>not for %s</font>" % ", ".join(miss)
    b = B["realm"].get(k) or B["swamp"][k]
    src = "swamp" if k == "pyre" else "realm"
    gives = cost(b.get("gives")) if b.get("gives") else (cost(b.get("store")) + " storage" if b.get("store") else ("+%s research" % cost(b["research"]) if b.get("research") else "—"))
    blurbs = {r: B[r][k].get("blurb") or B[r][k].get("note") or "" for r in names}
    blurb = blurbs.get("realm") or blurbs.get("swamp") or ""
    extra = [("<b>%s:</b> %s" % (RN[r], esc(t))) for r, t in blurbs.items() if r != "realm" and t and t != blurbs.get("realm") and B[r][k]["name"] != B["realm"].get(k, {}).get("name")]
    rows.append([icon(["%s/build_%s.png" % (src, k), "realm/build_%s.png" % k], 0.42 * inch), nm, cost(b.get("cost")), cost(b.get("upkeep")) if b.get("upkeep") else "none",
                 gives, tech_name(b["tech"]) if b.get("tech") else "—", P(esc(blurb) + ("<br/>" + "<br/>".join(extra) if extra else ""), "small")])
add(table(rows, [0.5 * inch, 1.2 * inch, 0.8 * inch, 0.55 * inch, 0.75 * inch, 0.8 * inch, FW - 4.6 * inch], valign="TOP"))
add(Spacer(1, 6))
add(Paragraph("Building levels", S["h3"]))
for k in ["forge", "magetower"]:
    for r in RACES:
        b = B[r][k]
        ups = b.get("ups", [])
        steps = " → ".join("%s%s" % (esc(n), (" (%s, %s s)" % (cost(ups[i]["cost"]), num(ups[i]["time"]))) if i < len(ups) and ups[i] else "") for i, n in enumerate(b.get("levels", [])))
        if r == "realm" or b["levels"] != B["realm"][k]["levels"]:
            add(Paragraph("<b>%s</b>: %s" % (RN[r] if r != "realm" else "All races" if k == "forge" else RN[r], steps), S["body"]))
b = B["swamp"]["pyre"]
add(Paragraph("<b>Swamplings</b>: %s" % " → ".join(esc(x) for x in b["levels"]) + " (%s, %s s)" % (cost(b["ups"][1]["cost"]), num(b["ups"][1]["time"])), S["body"]))
add(Paragraph("<i>Also in the game: the <b>Dungeon</b> (multiplayer games) and building upkeep-free extras like the Reliquary. "
              "Province <b>development</b> (chapter 10) adds houses and raises yields.</i>", S["note"]))
add(PageBreak())

# =================================================================================================================
# 8. Technologies
# =================================================================================================================
add(H("8. Technologies", 0))
TR = D["realm"]["trees"]
for tk in ["gov", "mil", "mag"]:
    pass
add(Paragraph("Research runs in three trees. Each offers a few technologies at a time from its unlocked tiers; finishing a tree's "
              "techs brings repeatable ones (marked ↻, each 30% dearer than the last).", S["body"]))
rows = [["Tree", "Points per payout", "Tiers unlock with", "Opens when"]]
for tk in ["gov", "mil", "mag"]:
    t = TR[tk]
    rows.append(["<font color='%s'><b>%s</b></font>" % (TREE_COL[tk].hexval().replace("0x", "#"), t["name"]), esc(t["rate"]), " · ".join(t["tiers"]), esc(t["locked"]) or "From the start"])
add(table(rows, [1.0 * inch, 2.1 * inch, 1.8 * inch, FW - 4.9 * inch], valign="TOP"))


def all_techs(tree):
    by = {}
    for r in RACES:
        for t in D[r]["techs"]:
            if t["tree"] != tree:
                continue
            e = by.setdefault(t["id"], {"t": t, "names": {}, "blurbs": {}})
            e["names"][r] = t["name"]; e["blurbs"][r] = t["blurb"]
    return by


def tech_rows(items):
    rows = [["", "Technology", "Tier", "Cost", "Races", "Effect"]]
    for tid, e in items:
        t = e["t"]; rs = [r for r in RACES if r in e["names"]]
        base = e["names"].get("realm") or e["names"][rs[0]]
        nm = "<b>%s</b>%s" % (esc(base), " ↻" if t["rep"] else "")
        alt = ["%s: %s" % (RN[r], esc(e["names"][r])) for r in rs if e["names"][r] != base]
        if alt:
            nm += "<br/><font size=7.5 color='#6f6152'>%s</font>" % "<br/>".join(alt)
        who = "All" if len(rs) == 3 else ", ".join(RN[r] for r in rs)
        bl = e["blurbs"].get("realm") or e["blurbs"][rs[0]]
        src = rs[0] if "realm" not in rs else "realm"
        rows.append([icon(["%s/tech_%s.png" % (src, uid(tid)), "realm/tech_%s.png" % uid(tid), "swamp/tech_%s.png" % uid(tid), "wood/tech_%s.png" % uid(tid)], 0.3 * inch),
                     P(nm.replace("↻", "<font name='Sym'>↻</font>"), "cell"), num(t["tier"]), num(t["cost"]), who, P(esc(bl), "small")])
    return rows


TW = [0.4 * inch, 1.45 * inch, 0.35 * inch, 0.45 * inch, 0.85 * inch]
TW.append(FW - sum(TW))
for tk in ["gov", "mil"]:
    add(Paragraph(TR[tk]["name"], S["h2"]))
    by = all_techs(tk)
    items = sorted(by.items(), key=lambda kv: (kv[1]["t"]["rep"], kv[1]["t"]["tier"] or 9, kv[1]["t"]["cost"] or 0))
    add(table(tech_rows(items), TW, valign="TOP"))
add(PageBreak())

# =================================================================================================================
# 9. Magic
# =================================================================================================================
add(H("9. Magic", 0))
add(Paragraph("Magic opens with the Magic tower (Mage Tower, Warlock Tower, Grove). The nation then chooses one school; its spells come "
              "as Magic research. Every Magic user carries mana: a new one starts with 25 and holds up to 100 (Magic Well 150, Magic "
              "Abundance 200), regaining 1 mana every payout for each Tier I tower you own, 2 for Tier II and 3 for Tier III, nothing while casting.", S["body"]))
rows = [["School", "Races", "Focus", "Spells"]]
for k, v in C["SCHOOLS"].items():
    rows.append(["<font color='%s'><b>%s</b></font>" % (v["color"], v["name"]), race_list(v.get("race")) if v.get("race") else "All",
                 P(esc(v["blurb"]), "small"), P(", ".join(esc(s) for s in v["spells"]), "small")])
add(table(rows, [1.0 * inch, 1.3 * inch, 2.4 * inch, FW - 4.7 * inch], valign="TOP"))
add(Paragraph("Spells every Magic user knows", S["h3"]))
add(Paragraph("<b>Shockwave</b> (50 mana, 15 s): destroys the wall on a border with a nation you are at war with. "
              "<b>Earthquake</b> (Magic Tier III, 200 mana, 30 s): cast in an enemy province your army occupies, it destroys every building there and every wall on its borders.", S["body"]))
by = all_techs("mag")
groups = [("Shared Magic research", "*"), ("Choosing a school", None)] + [(v["name"], k) for k, v in C["SCHOOLS"].items()]
for title, sk in groups:
    items = [(k, e) for k, e in by.items() if e["t"].get("school") == sk and not e["t"]["rep"]]
    if not items:
        continue
    items.sort(key=lambda kv: (kv[1]["t"]["tier"] or 9, kv[1]["t"]["cost"] or 0))
    add(Paragraph(title, S["h2"]))
    add(table(tech_rows(items), TW, valign="TOP"))
reps = [(k, e) for k, e in by.items() if e["t"]["rep"]]
if reps:
    add(Paragraph("Repeatable Magic research", S["h2"]))
    add(table(tech_rows(sorted(reps, key=lambda kv: kv[1]["t"]["cost"] or 0)), TW, valign="TOP"))
add(PageBreak())

# =================================================================================================================
# 10. Mechanics
# =================================================================================================================
add(H("10. How the World Works", 0))
add(Paragraph("The systems a player meets, one entry each. Numbers come from the rules in version %s." % VERSION, S["body"]))
MECH = [
    ("Exploring", "Scouts (Wayfinders, Swampstriders, Scouts) reveal the fog. They move 4× slower through unexplored land and reveal a province on arrival. "
     "With Wayfinder Stealth a scout can sneak: three times slower, unseen. An enemy army that finds a scout kills him."),
    ("Surveying", "A scout walks a lap of a province to survey it: this reveals its yields, Hidden Gold Deposits, set pieces, treasure and dig sites. "
     "Surveys can be queued with Shift. Only surveyed provinces can take an outpost."),
    ("Meeting nations", "You meet a nation when you explore its land or when one of your scouts stands next to one of its provinces; that scout also "
     "explores the nation's provinces beside him. The game pauses to introduce it."),
    ("Automatic scouts", "Automated Scouting unlocks Auto Explore, Auto Survey and Auto Dig for each scout, one at a time: he searches outward ring by ring "
     "for the nearest thing to do. Any other order switches it off."),
    ("Outposts, forts and capitals", "A builder raises an outpost (25 wood, 30 s) in a surveyed province bordering your land. You may hold 4 outposts per fort "
     "(the capital counts as one; Efficient Administration +2, Expand Administration +1 each). An outpost upgrades to a fort; a fort can be dismantled back."),
    ("Developing a province", "An owned province can be developed up to level %d (costs %s gold, wood and food per level, %d minutes each). Each level adds "
     "houses and yields; a level can strike a deep vein of gold." % (C["DEV"]["max"], " / ".join(str(x) for x in C["DEV"]["cost"]), C["DEV"]["time"] // 60)),
    ("Roads and walls", "With research a builder lays roads (dirt, gravel, cobblestone: faster each tier) between your provinces and walls on borders (wooden "
     "palisade, then stone). Every wall has a gate only its owner passes. Armies at war batter a wall down in 2 minutes (6 soldiers at least); a fort or capital "
     "rebuilds broken walls at peace for 50 wood each."),
    ("Research", "Government research runs from the start (forts +2, capital +3, temples +2 per payout). Build a Forge for Military and a Magic tower for Magic. "
     "Each tree offers a few choices; upgrading the Forge or tower opens its next tier. An Auto button always starts the cheapest offer."),
    ("Training and armies", "The capital trains scouts and builders, Barracks train infantry (with a Stable or Ogre Cave in the province, cavalry), the Magic "
     "tower trains Magic users. New soldiers join the army in that province, or walk to a rally point. Army Training Orders split a large order across Barracks. "
     "Armies can be split, combined, rested at a Barracks to heal, and retrofitted to another design (10 s per soldier)."),
    ("Battles", "Battles start when hostile armies share a province and are fought to the last soldier. Armies of 6 or more fight in a front and a back row; "
     "back-row soldiers deal half damage. Ranged soldiers fight best from the back. Terrain and defenders' bonuses apply. After the first 10 seconds an army "
     "may retreat to the capital, with losses."),
    ("War and warscore", "Declare war (50 gold) on a bordering nation. Each war keeps its own warscore: beating a big army is +1 (+5 if it was most of their army); "
     "occupying an outpost +2, a fort +10 and a capital +25, with forts and capitals adding more every payout. Occupying every province puts you at 100. "
     "Every war ends in white peace after 20 minutes unless a deal is made first."),
    ("Occupation and sieges", "An army standing in an enemy province occupies it over time (an Occupying bar fills; at home it is Liberating). Occupied provinces "
     "pay their owner nothing and are hatched in the occupier's color. Walls must be battered or shaken down first."),
    ("Peace deals", "From +50 warscore the winner may take 1 province, one more for every 5 points above (10 at +95); at +100 up to 2 per fort held, and the "
     "capital if that takes the whole country. A losing side can only surrender. A peace deal starts an 8-minute truce."),
    ("Diplomacy", "Flirt or growl, gifts, alliances (one ally, own race only), military access, Trade Networks, spies, bribes and requests. Opinion rises and "
     "falls with each act; another race starts at −100."),
    ("Bandits, monsters and lairs", "One province in seven hides a Bandit Gang or Roaming Monsters, never beside a starting capital. They patrol their province "
     "and never leave it. A province where your scout found them glows burgundy until they are beaten; beating them earns a 50 gold bounty."),
    ("Lost travelers", "Bands of travelers wander some provinces. Share food and they join you as soldiers, or rob them with an army for gold."),
    ("Bosses and artifacts", "Each unique province is held by a boss. Bosses fight by power: an army 10–20% stronger usually wins. Each boss leaves an artifact "
     "with a lasting bonus (chapter 5)."),
    ("Digging and relics", "Dig sites are found by surveying a province; Fallen Stars land later in the game. A scout stands on a site and digs: every payout he "
     "has a chance to unearth a relic, and the chance rises the longer he digs. Relics go into a Reliquary with room (9 slots each) or into the scout's bag."),
    ("Quests", "Picking up a relic starts its quest. Quests ask for sets of relics and reward the nation (research, buildings, bonuses); the Quest Log lists "
     "them and every dig site you have found (chapter 11)."),
    ("Storage, upkeep and exhaustion", "Base storage is 2,000 of each resource. Upkeep is food for units and wood for buildings. Army Exhaustion rises when "
     "food runs out; at 10 the army deserts."),
    ("Multiplayer", "Up to several players share one island over the network, each with their own nation; games start paused. Observers can watch. Every player "
     "sees the same game: orders travel to everyone and are carried out on the same step."),
]
for t, body in MECH:
    add(KeepTogether([Paragraph(t, S["h3"]), Paragraph(esc(body), S["body"])]))
add(PageBreak())

# =================================================================================================================
# 11. Quests and relics
# =================================================================================================================
add(H("11. Quests and Relics", 0))
add(Paragraph("Quests are chosen per map. A relic found by digging or carried home starts its quest; the Quest Log tracks it. "
              "Relic rarity sets how often a dig turns one up.", S["body"]))
IT = Q["ITEMS"]
by_group = {}
for qid, q in Q["QUESTS"].items():
    by_group.setdefault(q.get("group", "other"), []).append((qid, q))
for g, qs in by_group.items():
    gh = Paragraph(g.replace("_", " ").title(), S["h2"])
    for qi, (qid, q) in enumerate(qs):
        goals = "; ".join("%s × %s" % (x.get("n", 1), esc(IT.get(x.get("item"), {}).get("name") or x.get("label", x.get("item", "")))) for x in q.get("goals", []))
        rew = q.get("reward", {})
        rtxt = ", ".join("%s: %s" % (k, json.dumps(v) if isinstance(v, (dict, list)) else v) for k, v in rew.items()) if rew else "—"
        parts = [Paragraph("<b>%s</b>" % esc(q.get("title", qid)), S["cellb"]),
                 Paragraph(esc(q.get("text", "")), S["small"]),
                 Paragraph("<b>Needs:</b> %s" % goals, S["small"])]
        if q.get("part2"):
            parts.append(Paragraph("<b>Second part:</b> %s" % esc(q["part2"].get("text", "a dig site to uncover")), S["small"]))
        rt = q.get("reward_text", "")
        if rt.startswith("+") and "Research" in rt:
            rt += " every payout"
        parts.append(Paragraph("<b>Reward:</b> %s" % esc(rt or "—"), S["small"]))
        parts.append(Paragraph("<i>%s</i>" % esc(q.get("done_text", "")), S["small"]))
        t = Table([[parts]], colWidths=[FW])
        t.setStyle(TableStyle([("BOX", (0, 0), (-1, -1), 0.5, LINE), ("BACKGROUND", (0, 0), (-1, -1), colors.HexColor("#f7eedb")),
                               ("LEFTPADDING", (0, 0), (-1, -1), 7), ("RIGHTPADDING", (0, 0), (-1, -1), 7)]))
        add(KeepTogether(([gh] if qi == 0 else []) + [t, Spacer(1, 5)]))
add(Paragraph("Relics", S["h2"]))
rows = [["Relic", "Rarity", "Sites", "For quest"]]
for k, v in IT.items():
    rows.append(["<b>%s</b>" % esc(v["name"]), v.get("rarity", "—").title(), num(v.get("sites")), esc(Q["QUESTS"].get(v.get("quest"), {}).get("title", "—"))])
add(table(rows, [2.3 * inch, 0.8 * inch, 0.5 * inch, FW - 3.6 * inch]))
add(PageBreak())

# =================================================================================================================
# 12. Notes for building the codex
# =================================================================================================================
add(H("12. Notes for the Codex", 0))
add(Paragraph("Things this inventory turned up that are worth deciding before the codex is built:", S["body"]))
for t in [
    "<b>Race words.</b> The game already rewrites texts into each race's words (Races.words). The codex can show one entry per thing and swap names by the player's race, as the tables here do.",
    "<b>Woodlings' storage.</b> The Woodlings keep the Realmling names Granary, Storehouse and Bank while their other buildings are renamed. Intended?",
    "<b>Portraits.</b> Monsters and bosses have map sprites but no portrait icons (this codex uses their map sprites). Relics are drawn from shapes rather than icon files.",
    "<b>Unlock state.</b> A codex usually reveals entries as the player meets them (units seen, techs researched, relics found). The game already tracks met nations, explored provinces and researched techs, which could drive that.",
    "<b>Sources.</b> The texts here come from the unit, building and technology descriptions and the How to Play guide; keeping the codex generated from the same tables keeps it in step with balance changes.",
]:
    add(Paragraph(t, S["body"]))

# --- build -------------------------------------------------------------------------------------------------------
doc = Doc(OUT, pagesize=letter, leftMargin=M, rightMargin=M, topMargin=M, bottomMargin=M,
          title="Realmlings Codex — content inventory", author="Realmlings", subject="Codex draft, game version " + VERSION)
fr = Frame(M, M, FW, Hh - 2 * M, id="f")
doc.addPageTemplates([PageTemplate("cover", [fr], onPage=cover_bg), PageTemplate("page", [fr], onPage=page_bg)])
doc.multiBuild(story)
print("wrote", OUT)
