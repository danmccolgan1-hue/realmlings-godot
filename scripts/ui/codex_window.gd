class_name CodexWindow
extends Control
## 0.32.0: the Codex (the in-game menu's Codex button): every technology, building, unit, monster, boss, relic,
## artifact, school of magic, leader, terrain, unique place, resource and race, and the provinces you have
## explored, each with its picture and one sentence. Type to search (names first, then what they say); the chips
## pick a kind. Built from the game's own tables when it opens. Views only.

const SHOW_MAX := 80
const KINDS := ["Technology", "Building", "Unit", "Monster", "Boss", "Relic", "Artifact", "Magic", "Leader", "Terrain", "Place", "Province", "Resource", "Race", "Feature"]

var game: Game
var hud
var win: Dictionary
var entries := []      # [{name, kind, text, tex, low}]
var kind_pick := ""    # "" = every kind
var search: LineEdit
var chips: HFlowContainer
var list: VBoxContainer
var count_label: Label


func setup(g: Game, h) -> void:
	game = g
	hud = h
	entries = []
	if not win.is_empty():
		hide()
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	win = UiKit.window("Codex", 720, func(): hide())
	add_child(win.panel)
	var body: VBoxContainer = win.body
	search = LineEdit.new()
	search.placeholder_text = "Search: a technology, building, unit, province, boss…"
	search.clear_button_enabled = true
	search.add_theme_font_size_override("font_size", 18)
	search.text_changed.connect(func(_t): _fill())
	body.add_child(search)
	chips = HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 4)
	chips.add_theme_constant_override("v_separation", 4)
	body.add_child(chips)
	count_label = UiKit.ink(13)
	count_label.add_theme_color_override("font_color", Color("#6b6257"))
	body.add_child(count_label)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(680, 460)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	hide()


## 0.46.2: links to the Codex in what people say. In a message or a briefing, [[Reliquary]] shows "Reliquary" in
## gold and, clicked, opens the Codex at the entry of that name; [[Reliquary|a Reliquary]] shows "a Reliquary".
## 0.47.6: letters right after the brackets belong to the link: [[Wayfinder]]s is all gold.
const LINK_GOLD := "#ffd34a"
static var opener: Callable   # (who opens the Codex at a name: the game's HUD, or the briefing's own Codex)
static var _re: RegEx = null

static func _link_re() -> RegEx:
	if _re == null:
		_re = RegEx.new()
		_re.compile("\\[\\[([^\\]|]+)(?:\\|([^\\]]+))?\\]\\](\\p{L}+|['’]s(?!\\p{L}))?")
	return _re


## Plain text with its [[links]] as BBCode (gold, underlined, clickable); the rest escaped so a stray [ shows as itself.
static func link_bbcode(s: String) -> String:
	var out := ""
	var at := 0
	for m in _link_re().search_all(s):
		out += s.substr(at, m.get_start() - at).replace("[", "[lb]")
		var target := m.get_string(1).strip_edges()
		var label := (m.get_string(2) if m.get_string(2) != "" else m.get_string(1)) + m.get_string(3)
		out += "[url=codex:%s][color=%s][u]%s[/u][/color][/url]" % [target.replace("]", ""), LINK_GOLD, label.replace("[", "[lb]")]
		at = m.get_end()
	return out + s.substr(at).replace("[", "[lb]")


## What a reader sees of it: each link's label alone.
static func link_plain(s: String) -> String:
	var out := ""
	var at := 0
	for m in _link_re().search_all(s):
		out += s.substr(at, m.get_start() - at)
		out += (m.get_string(2) if m.get_string(2) != "" else m.get_string(1)) + m.get_string(3)
		at = m.get_end()
	return out + s.substr(at)


## The names linked in a text (for the editors to check).
static func link_targets(s: String) -> Array:
	return _link_re().search_all(s).map(func(m): return m.get_string(1).strip_edges())


## A RichTextLabel's link was clicked.
static func follow(meta) -> void:
	var m := str(meta)
	if m.begins_with("codex:") and opener.is_valid():
		opener.call(m.substr(6))


## Opens on the entry of that name (searched for, the exact name first), in front of everything else.
func open_to(entry_name: String) -> void:
	kind_pick = ""
	open()
	search.text = singular(entry_name)
	_fill()
	move_to_front()


## 0.47.6: a plural that has no entry of its own finds its singular's: "Wayfinders" opens Wayfinder.
func singular(nm: String) -> String:
	var q := nm.strip_edges().to_lower()
	var has := func(x: String) -> bool: return entries.any(func(e): return e.low == x)
	if has.call(q):
		return nm
	for cut in [["ies", "y"], ["es", ""], ["s", ""]]:
		if q.ends_with(cut[0]) and has.call(q.trim_suffix(cut[0]) + cut[1]):
			return nm.strip_edges().left(-cut[0].length()) + cut[1]
	return nm


func toggle() -> void:
	if visible:
		hide()
	else:
		open()


func open() -> void:
	if game == null:
		return
	entries = build(game, hud)   # (fresh each time: provinces explored since, a new race's tables)
	show()
	_chips()
	_fill()
	UiKit.center(win.panel)
	search.grab_focus.call_deferred()


func _chips() -> void:
	UiKit.clear(chips)
	var have := {}
	for e in entries:
		have[e.kind] = true
	for k in [""] + KINDS:
		if k != "" and not have.has(k):
			continue
		var on: bool = kind_pick == k
		var b := UiKit.button(("All" if k == "" else k) , 14)
		UiKit.style_button(b, on)
		var kk: String = k
		b.pressed.connect(func():
			kind_pick = kk
			_chips()
			_fill())
		chips.add_child(b)


## The entries that match the search (names that start with it, then names that hold it, then texts that do).
func matches(q: String) -> Array:
	q = q.strip_edges().to_lower()
	var a := []
	var b := []
	var c := []
	var exact := []
	for e in entries:
		if kind_pick != "" and e.kind != kind_pick:
			continue
		if q != "" and e.low == q:
			exact.append(e)
		elif q == "" or e.low.begins_with(q):
			a.append(e)
		elif e.low.contains(q) or e.kind.to_lower() == q:
			b.append(e)
		elif str(e.text).to_lower().contains(q):
			c.append(e)
	return exact + a + b + c


func _fill() -> void:
	UiKit.clear(list)
	var found := matches(search.text)
	count_label.text = ("%d found" % found.size()) + (" (the first %d shown)" % SHOW_MAX if found.size() > SHOW_MAX else "")
	if found.is_empty():
		var l := UiKit.ink(16)
		l.text = "Nothing in the Codex goes by that name."
		list.add_child(l)
		return
	for i in mini(found.size(), SHOW_MAX):
		list.add_child(_row(found[i]))


func _row(e: Dictionary) -> PanelContainer:
	var pc := PanelContainer.new()
	var st := UiKit.box(Color("#fbf6e8"), 6, 1, Color("#cbbf9f"))
	st.set_content_margin_all(6)
	pc.add_theme_stylebox_override("panel", st)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	pc.add_child(h)
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(56, 56)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture = e.tex
	Hud.pixel_rect(t)
	h.add_child(t)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	var top := HBoxContainer.new()
	var nm := UiKit.ink(18)
	nm.text = str(e.name)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nm)
	var kd := UiKit.ink(13)
	kd.text = str(e.kind)
	kd.add_theme_color_override("font_color", Color("#7a6a50"))
	top.add_child(kd)
	v.add_child(top)
	var tx := UiKit.ink(14)
	tx.text = str(e.text)
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.custom_minimum_size = Vector2(560, 0)
	v.add_child(tx)
	h.add_child(v)
	return pc


# --- the entries ---------------------------------------------------------------------------------------------------

## A text cut to its first sentence (the Codex says one thing about each entry).
static func one_sentence(s: String) -> String:
	s = s.strip_edges().replace("\n", " ")
	var cut := -1
	for i in s.length() - 1:
		if s[i] in [".", "!", "?"] and s[i + 1] == " " and i > 2:
			cut = i
			break
	if cut >= 0:
		s = s.substr(0, cut + 1)
	if s != "" and not s[s.length() - 1] in [".", "!", "?"]:
		s += "."
	return s[0].to_upper() + s.substr(1) if s != "" else s


static func _sheet_frame(cat: String, race: String, file: String):
	var sp = Art.get_sprite(cat, race, file)
	if sp == null:
		return null
	if not sp.get("anim", false):
		return sp.tex
	var at := AtlasTexture.new()
	at.atlas = sp.tex
	at.region = Rect2(0, 0, sp.fw, sp.fh)
	return at


## One frame of an effect strip (Art.fx_info) as a picture, or null.
static func _fx_frame(name: String, frame: int):
	var e = Art.fx_info(name)
	if e == null:
		return null
	var at := AtlasTexture.new()
	at.atlas = e.tex
	at.region = Rect2(frame * float(e.fw), 0, float(e.fw), float(e.fh))
	return at


static func _sprite_tex(cat: String, race: String, file: String):
	var sp = Art.race_sprite(cat, race, file)
	return sp.tex if sp != null else null


## Every entry, from game g's tables (h: the HUD, for the units' portraits).
static func build(g: Game, h) -> Array:
	var out := []
	var add := func(name: String, kind: String, text: String, tex):
		if name.strip_edges() == "":
			return
		out.append({"name": name, "kind": kind, "text": one_sentence(text), "tex": tex, "low": name.to_lower()})
	var race: String = Art.player_race
	for x in g.TECHS:   # (a technology with no icon of its own: its research tree's banner)
		var tt = _sprite_tex("icons", race, "tech_%s.png" % str(x.id).replace("-", "_").to_lower())
		if tt == null:
			tt = UiSkin.tex("glyph_rp_%s" % str(x.get("tree", "gov")))
		add.call(str(x.name), "Technology", str(x.get("blurb", "")), tt)
	for k in g.BUILD_DEFS:
		var d: Dictionary = g.BUILD_DEFS[k]
		var bt = _sprite_tex("icons", race, "build_%s.png" % k)
		var btx := str(d.get("blurb", d.get("note", "")))
		if btx.strip_edges() == "":   # 0.44.2: the plain buildings had no words: what they make, cost and eat
			btx = _build_text(k, d)
		add.call(str(d.get("name", k)), "Building", btx, bt if bt != null else Hud.building_icon(k))
	# 0.35.0: the settlements, in your race's pictures
	var st_what := {"outpost": "Claims a province for your nation and can later grow into a fort.",
		"fort": "A grown outpost; each fort lets your nation hold a few more provinces.", "capital": "Your nation's seat, where it began."}
	for st in ["outpost", "fort", "capital"]:
		add.call(st.capitalize(), "Building", st_what[st], _sprite_tex("settlements", race, st + ".png"))
	add.call("Armory", "Feature", "Where you design your soldiers: pick the weapon, shield, armor and mount of each, then train the design at a %s." % str(g.BUILD_DEFS.barracks.name), Hud.icon("icons/common/ui_armory.png"))   # 0.47.11
	var mon_troops := {}
	for m in GameData.c("MONSTERS"):
		mon_troops[str(GameData.c("MONSTERS")[m].troop)] = true
	for k in g.unit_defs:
		var u: Dictionary = g.unit_defs[k]
		var ks := str(k)
		if ks == "army" or ks.begins_with("ai") or ks.begins_with("rng-") or ks.begins_with("b-") or u.get("name") == null:
			continue
		if ks.begins_with("m-"):
			add.call(str(u.name), "Monster", str(u.get("blurb", "")), _sheet_frame("units", "common", "monster_%s_d2.png" % ks.replace("-", "_")))
		else:
			add.call(str(u.name), "Unit", str(u.get("blurb", "")), h.unit_icon(ks) if h != null and h.has_method("unit_icon") else null)
	var arts: Dictionary = GameData.c("ARTIFACTS")
	var sites: Dictionary = GameData.c("UQ_NAME")
	for b in GameData.c("BOSSES"):
		var B: Dictionary = GameData.c("BOSSES")[b]
		var A: Dictionary = arts.get(str(B.get("art", "")), {})
		add.call(str(B.get("short", B.name)), "Boss", "A boss of %s whose slayer wins the %s: %s" % [sites.get(str(B.site), "a unique place"), str(A.get("name", "a trophy")), str(A.get("desc", "a great reward"))],
			_sheet_frame("units", "common", "monster_b_%s_d2.png" % b))
	for a in arts:
		if arts[a].get("campaign", false):   # (0.47.20)
			continue
		add.call(str(arts[a].name), "Artifact", "A boss's trophy: %s" % str(arts[a].desc), Hud.icon("icons/common/art_%s.png" % a))
	var items: Dictionary = Quests.data().get("ITEMS", {})
	var quests: Dictionary = Quests.data().get("QUESTS", {})
	for id in items:
		var I: Dictionary = items[id]
		var q: Dictionary = quests.get(str(I.get("quest", "")), {})
		if str(q.get("group", "")) == "campaign" or I.get("campaign", false):   # (0.45.1: the campaign's own relics)
			continue
		add.call(str(I.get("name", id)), "Relic", ("A relic for the quest %s." % str(q.title)) if q.has("title") else "A relic from the old world.", Hud.icon("icons/common/item_%s.png" % Quests.icon_of(str(id))))
	for s in GameData.c("SCHOOLS"):
		var S: Dictionary = GameData.c("SCHOOLS")[s]
		var stx = _sprite_tex("icons", race, "tech_school_%s.png" % s)
		add.call(str(S.name), "Magic", "A school of magic: " + str(S.get("blurb", "")), stx if stx != null else UiSkin.tex("glyph_rp_mag"))
	for id in GameData.c("LEADERS"):
		var L: Dictionary = GameData.c("LEADERS")[id]
		if L.get("campaign", false):   # (0.45.0: the campaign's own leaders meet the player in the missions)
			continue
		add.call(str(L.get("full", L.name)), "Leader", "A %s leader: %s" % [str(GameData.c("RACE_NAME").get(str(L.race), "")).trim_suffix("s"), str(L.get("bonus", ""))], Hud.leader_icon(id))
	var tm: Dictionary = GameData.c("TERRAIN_MOD")
	for t in ["grassland", "forest", "swamp", "desert"]:
		add.call(t.capitalize(), "Terrain", str(tm.get(t, {}).get("note", "A kind of land")), _sprite_tex("ground", "common", "%s.png" % t))
	var looks := {"death": "death_mountain.png", "oasis": "oasis.png", "heart": "heart.png"}
	var what := {"death": "A volcano whose lair holds a dragon or a skeleton king.", "oasis": "A desert spring whose lair holds a great beast of the sands.",
		"heart": "The forest's heart, whose lair holds an old beast of the woods."}
	for u in sites:
		add.call(str(sites[u]), "Place", str(what.get(u, "A unique place on the island.")), _sprite_tex("landmarks", "common", looks.get(u, "")))
	for p in g.G.provs.size():   # (only those you have explored)
		if not g.explored.get(p, false):
			continue
		var tr := str(g.G.provs[p].terrain)
		var own := g.nation_of(p)
		add.call(g.prov_name(p), "Province", "%s, %s." % [str(tr).capitalize(), ("held by the %s" % g.player_info(own).name) if own > 0 else "held by no one"],
			_sprite_tex("ground", "common", "%s.png" % tr))
	var rw := {"gold": "Pays for most things: units, buildings and research.", "wood": "Builds buildings, roads and walls.", "food": "Feeds your units; without it they starve."}
	for r in Game.RES:
		add.call(r.capitalize(), "Resource", rw[r], Hud.icon("icons/common/res_%s.png" % r))
	# 0.35.0: mana and the hidden gold, and the Swamplings' Fireshock, with their pictures
	add.call("Mana", "Resource", "Every Magic User regains mana every 10 seconds, more for each Magic Barracks you hold.", UiSkin.tex("glyph_mana"))
	add.call("Hidden Gold Deposit", "Resource", "A seam of gold found by surveying a province, where a Gold Mine can be built.", _sprite_tex("icons", "common", "gold_deposit.png"))
	add.call("Fireshock", "Magic", "The Swamplings' Shockwave: a Warlock hurls a fireball that bursts on the enemy.", _fx_frame("fireshock", 5))
	var rd := {"realm": "Realmlings build with stone and steel and favour knights.", "swamp": "Swamplings live in the bogs, tame ogres and grow mushrooms.", "wood": "Woodlings live in the trees and call on elementals."}
	for rc in GameData.c("RACE_NAME"):
		add.call(str(GameData.c("RACE_NAME")[rc]), "Race", rd.get(rc, "A people of the island."), Hud.leader_icon(_first_leader(rc)))
	out.sort_custom(func(a, b): return a.low < b.low)
	return out


## A building's line from its numbers, when it has no blurb of its own (0.44.2).
const BUILD_WHAT := {"farm": "Grows food on a province's plot", "lumber": "Cuts wood from a province's plot",
	"goldmine": "Digs gold from a Hidden Gold Deposit found by surveying"}

static func _resl(d) -> String:
	var parts := []
	if d is Dictionary:
		for r in ["gold", "wood", "food"]:
			if float(d.get(r, 0)) > 0:
				parts.append("%d %s" % [int(d[r]), r])
	return ", ".join(parts)


static func _build_text(k: String, d: Dictionary) -> String:
	var bits := [str(BUILD_WHAT.get(k, "A building for a province's plot"))]
	if _resl(d.get("gives")) != "":
		bits.append("makes %s every 10 s" % _resl(d.gives))
	if _resl(d.get("cost")) != "":
		bits.append("costs %s" % _resl(d.cost))
	if _resl(d.get("upkeep")) != "":
		bits.append("upkeep %s" % _resl(d.upkeep))
	return "; ".join(bits) + "."


static func _first_leader(rc: String) -> String:
	for id in GameData.c("LEADERS"):
		if str(GameData.c("LEADERS")[id].race) == rc and not GameData.c("LEADERS")[id].get("campaign", false):
			return id
	return ""
