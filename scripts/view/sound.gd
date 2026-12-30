class_name Sound
extends Node
## Music and sound effects. web: sound.js (SFX_FILES, sfx, sndNear, sndBattleLoop, sndWatch, sndSelection, sndMove),
## menu.js (the tavern music: fades, half volume while paused, M to mute), v102.js (a track per race),
## tutorial.js (TUT_AUDIO: a voice line per tutorial step, when one exists).
## The rules only name the sounds (Game.sfx); this node plays them. Switches and volumes live in Settings.

# web: sound.js SFX_FILES (name -> its own volume). 0.44.10: evened out from each file's loudness (LUFS): stingers
# -21 in play, spells -22, unit sounds and building -24, the battle loop -24, clashes / falls / hammering -28
const SFX_FILES := {
	"sel_wayfinder": 0.56, "sel_mason": 0.62, "sel_soldier": 0.72, "sel_mage": 0.50,
	"mv_wayfinder": 1.00, "mv_mason": 0.53, "mv_army": 1.00, "mv_cavalry": 1.00, "mv_mage": 0.63,
	# 0.45.10: a speaker's words: soft muffled mumbled syllables, one picked at random every third letter
	"talk_1": 0.18, "talk_2": 0.18, "talk_3": 0.18, "talk_4": 0.18, "talk_5": 0.18, "talk_6": 0.18, "talk_7": 0.18, "talk_8": 0.18,
	# 0.47.5: the Victory card, by race: "Banners High" in brass, drums or harps (all three as loud in play)
	"victory_realm": 0.60, "victory_swamp": 0.85, "victory_wood": 0.85,
	"storm_howl": 0.75, "storm_shriek": 0.75, "storm_front": 0.75,   # 0.47.15: high winds for the missions (tools/audio/synth_storms.py)
	"ui_click": 0.35, "ui_panel": 0.68, "ui_error": 0.37,
	"bld_work": 0.46, "bld_done": 1.00, "bld_outpost": 1.00,
	"bat_loop": 0.56, "bat_blades": 0.40, "bat_wall": 0.35, "bat_fall": 0.42, "bat_win": 0.69, "bat_lose": 0.52,
	"war_declare": 0.60, "war_alarm": 0.56, "war_peace": 0.67, "war_fort_win": 0.78, "war_fort_lose": 0.68,
	"pr_research": 0.50, "pr_research_magic": 0.60, "pr_trained": 0.51, "pr_survey": 0.84,
	"mg_life": 0.48, "mg_death": 0.56, "mg_arcane": 0.41, "mg_rift": 0.62, "mg_risen": 1.00, "mg_school": 0.58,
	"wn_exhaust": 0.66, "wn_unrest": 0.82, "wn_enemy": 0.54, "wn_ally": 0.48,
	"wn_meet": 0.6, "ui_confirm": 0.55, "ui_deny": 0.5}   # (0.19: these three are made by synth(), not files)
# the smallest gap between two plays of the same sound (seconds); web: SFX_GAP
const SFX_GAP := {"ui_click": 0.05, "ui_error": 0.4, "bat_fall": 0.35, "mg_risen": 0.6, "bld_work": 1.5, "wn_enemy": 30.0,
	"sel_wayfinder": 0.25, "sel_mason": 0.25, "sel_soldier": 0.25, "sel_mage": 0.25}
# stingers keep their pitch; everything else varies a little (web: SFX_STEADY)
const SFX_STEADY := ["storm_howl", "storm_shriek", "storm_front", "victory_realm", "victory_swamp", "victory_wood", "war_declare", "war_alarm", "war_peace", "war_fort_win", "war_fort_lose", "bat_win", "bat_lose", "pr_research", "pr_research_magic",
	"mg_school", "wn_exhaust", "wn_enemy", "wn_ally", "bat_loop"]
# web: v102.js MUSIC_TRACKS (the Realmlings, the menus and the tutorial play the tavern piece)
const MUSIC_TRACKS := {"briefing": "res://assets/audio/music/briefing.ogg", "tavern": "res://assets/audio/music/tavern.mp3", "swamp": "res://assets/audio/music/tavern_percussion.mp3", "wood": "res://assets/audio/music/tavern_harp.mp3"}
const VOICES := 12
# 0.44.12 (Daniel): the sounds as they were before the new ones (0.44.4) are kept in assets/audio/sfx_original. Set
# CLASSIC to true to play those again, with their old volumes and no voice lines.
const CLASSIC := false
const CLASSIC_DIR := "res://assets/audio/sfx_original/"
const CLASSIC_FILES := {   # their volumes then
	"sel_wayfinder": 0.7, "sel_mason": 0.7, "sel_soldier": 0.7, "sel_mage": 0.7,
	"mv_wayfinder": 0.5, "mv_mason": 0.55, "mv_army": 0.6, "mv_cavalry": 0.6, "mv_mage": 0.5,
	"ui_click": 0.35, "ui_panel": 0.5, "ui_error": 0.45,
	"bld_work": 0.4, "bld_done": 0.7, "bld_outpost": 0.65,
	"bat_loop": 0.75, "bat_blades": 0.3, "bat_fall": 0.4, "bat_win": 0.8, "bat_lose": 0.8,
	"war_declare": 0.9, "war_peace": 0.8, "war_fort_win": 0.8, "war_fort_lose": 0.8,
	"pr_research": 0.55, "pr_research_magic": 0.6, "pr_trained": 0.55, "pr_survey": 0.5,
	"mg_life": 0.65, "mg_death": 0.65, "mg_arcane": 0.65, "mg_rift": 0.7, "mg_risen": 0.55, "mg_school": 0.8,
	"wn_exhaust": 0.85, "wn_unrest": 0.8, "wn_enemy": 0.8, "wn_ally": 0.8,
	"wn_meet": 0.6, "ui_confirm": 0.55, "ui_deny": 0.5}   # (0.19: these three are made by synth(), not files)

# 0.44.8: Daniel's voice lines (assets/audio/voice_lines/<set>_<sel|mv>_<n>.mp3, one file per take): which set speaks
# for a kind of unit of each race. A kind or race with none keeps the old sound.
const VOICE_SETS := {
	"wayfinder": {"realm": "wayfinder", "swamp": "strider", "wood": "scout"},
	"mason": {"realm": "mason", "swamp": "wright", "wood": "architect"},
	"mage": {"realm": "mage", "swamp": "warlock", "wood": "druid"},
	"soldier": {"realm": "infantry", "swamp": "berserker", "wood": "protector"},
	"cavalry": {"realm": "rider", "wood": "champion"},
	"ogre": {"swamp": "ogre"}}
const VOICE_DIR := "res://assets/audio/voice_lines/"
const VOICE_ALIAS := {"rider_sel": "infantry_sel"}   # (0.44.11: a Rider answers like a Footman; its horse sets off)
# 0.44.14 (Daniel): Champions and Protectors answer "Milord" or "Milady": takes 1-3 say "Milord", 4-6 "Milady"
# (heard by speech recognition); only those for the leader's sex play (leaders' "sex" in data/web/v105.json).
const TAKE_SEX := {"champion_sel": ["m", "m", "m", "f", "f", "f"], "protector_sel": ["m", "m", "m", "f", "f", "f"]}
const VOICE_LEVEL := 0.71   # (0.44.10: all sounds evened out; the voices about -22 LUFS in play)

static var inst: Sound

var main            # the scene's entry node (its game, camera and HUD)
var buf := {}
var last := {}
var last_big := -9.0
var players := []
var loop: AudioStreamPlayer
var loop_vol := 0.0
var music: AudioStreamPlayer
var music_vol := 0.0      # the music's current level (0..1), faded toward music_target()
var track := ""
var swap_t := -1.0         # fading out to change track
var voice: AudioStreamPlayer
var takes := {}            # "<set>_<sel|mv>" -> its takes (0.44.8)
var last_take := {}        # the take played last for each, so the next one is another
var unit_voice: AudioStreamPlayer   # a new line cuts off the one before
var campfire: AudioStreamPlayer
var mission_player: AudioStreamPlayer = null
var campfire_vol := 0.0
const CAMPFIRE := "res://assets/audio/menu_campfire.ogg"   # (a 30-second loop)
const CAMPFIRE_LEVEL := 0.8
var enemy_seen := {}
var check_t := 0.0
var sel_key := ""
var last_input := -9.0     # a red message soon after your click or key press thunks (web: ui_error on refused commands)


## 0.47.17: stones falling from a wall under attack (Daniel's picks, made by tools/audio/synth_rubble.py): one of these at
## random, never the same twice running, every 5 to 10 seconds however many walls are being torn down.
const WALL_TAKES := 18
const WALL_GAP := [5.0, 10.0]
var wall_buf := []
var wall_next := -1.0   # when the next may be heard
var wall_last := -1     # the take heard last


## The take to play for a wall attacked at time t; null: too soon.
func wall_take(t: float) -> AudioStream:
	if t < wall_next or wall_buf.is_empty():
		return null
	wall_next = t + randf_range(WALL_GAP[0], WALL_GAP[1])
	var i := randi() % wall_buf.size()
	if i == wall_last:
		i = (i + 1 + randi() % maxi(1, wall_buf.size() - 1)) % wall_buf.size()
	wall_last = i
	return wall_buf[i]


func _ready() -> void:
	inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	for k in SFX_FILES:
		var path := "res://assets/audio/sfx/%s.mp3" % k
		if CLASSIC and ResourceLoader.exists(CLASSIC_DIR + k + ".mp3"):
			path = CLASSIC_DIR + k + ".mp3"
		if ResourceLoader.exists(path):
			buf[k] = load(path)
	for i in WALL_TAKES:
		var wp := "res://assets/audio/sfx/bat_wall_%d.mp3" % (i + 1)
		if ResourceLoader.exists(wp):
			wall_buf.append(load(wp))
	if CLASSIC and buf.has("war_declare"):
		buf["war_alarm"] = buf["war_declare"]   # (one war sound then)
	# 0.19: a fanfare for meeting a nation, a confirming knock for orders that start a building or an upgrade, and
	# a low buzz for a refused road; made here (no files to import)
	buf["wn_meet"] = synth([[523.25, 0.0, 0.32], [659.25, 0.16, 0.32], [783.99, 0.32, 0.6], [1046.5, 0.32, 0.6]], 0.42)
	buf["ui_confirm"] = synth([[392.0, 0.0, 0.09], [587.33, 0.07, 0.16]], 0.5, 4)
	buf["ui_deny"] = synth([[196.0, 0.0, 0.14], [155.56, 0.12, 0.24]], 0.45, 6)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	loop = AudioStreamPlayer.new()
	add_child(loop)
	music = AudioStreamPlayer.new()
	add_child(music)
	campfire = AudioStreamPlayer.new()   # 0.33.0: the main menu's campfire, in place of the music there
	add_child(campfire)
	if ResourceLoader.exists(CAMPFIRE):
		var cf: AudioStream = load(CAMPFIRE)
		if cf is AudioStreamOggVorbis:
			cf.loop = true
		campfire.stream = cf
	voice = AudioStreamPlayer.new()
	add_child(voice)
	unit_voice = AudioStreamPlayer.new()
	add_child(unit_voice)
	for kind in VOICE_SETS:
		for rc in VOICE_SETS[kind]:
			for act in ["sel", "mv"]:
				var key: String = VOICE_SETS[kind][rc] + "_" + act
				var list := []
				var n := 1
				while ResourceLoader.exists("%s%s_%d.mp3" % [VOICE_DIR, key, n]):
					list.append(load("%s%s_%d.mp3" % [VOICE_DIR, key, n]))
					n += 1
				if not list.is_empty():
					takes[key] = list
	# every button gives the paper tick (web: the document click listener)
	get_tree().node_added.connect(_on_node)
	_hook(get_tree().root)


## A short sound made of notes [frequency, start s, length s]: a plucked tone with a few overtones, falling away.
## harm: how many overtones (more is brassier).
static func synth(notes: Array, vol := 0.5, harm := 3) -> AudioStreamWAV:
	var rate := 22050
	var end := 0.0
	for n in notes:
		end = maxf(end, float(n[1]) + float(n[2]))
	var count := int((end + 0.05) * rate)
	var mix := PackedFloat32Array()
	mix.resize(count)
	for n in notes:
		var f: float = n[0]
		var at := int(float(n[1]) * rate)
		var n_len := int(float(n[2]) * rate)
		for i in n_len:
			var tt := float(i) / rate
			var env := minf(1.0, tt / 0.008) * exp(-tt * 5.0 / float(n[2]))
			var v := 0.0
			for h in harm:
				v += sin(TAU * f * (h + 1) * tt) / pow(float(h + 1), 1.6)
			if at + i < count:
				mix[at + i] += v * env
	var peak := 0.001
	for x in mix:
		peak = maxf(peak, absf(x))
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(mix[i] / peak * vol, -1.0, 1.0) * 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w


func _hook(n: Node) -> void:
	_on_node(n)
	for c in n.get_children():
		_hook(c)


func _on_node(n: Node) -> void:
	if n is BaseButton and not n.has_meta("no_click"):
		var b: BaseButton = n
		if not b.pressed.is_connected(_click):
			b.pressed.connect(_click)


func _click() -> void:
	sfx("ui_click")


func now() -> float:
	return Time.get_ticks_msec() / 1000.0


# --- 0.47.15: the sounds a mission's "Play a sound" can name: the game's own, and files put in scenarios/sounds ---

const OWN_DIR := "res://scenarios/sounds/"
const SOUND_NAMES := {"storm_howl": "High wind: howling gale", "storm_shriek": "High wind: shrieking gusts", "storm_front": "High wind: a storm rolling in",
	"victory_realm": "Victory music (Realmlings)", "victory_swamp": "Victory music (Swamplings)", "victory_wood": "Victory music (Woodlings)",
	"bld_work": "Hammering", "bld_done": "Building finished", "bld_outpost": "Outpost settled", "bat_loop": "Battle (long)", "bat_blades": "Battle: blades", "bat_wall": "Battle: a wall battered",
	"bat_fall": "A soldier falls", "bat_win": "Battle won", "bat_lose": "Battle lost", "war_declare": "War horn", "war_alarm": "War alarm", "war_peace": "Peace",
	"war_fort_win": "A fort taken", "war_fort_lose": "A fort lost", "pr_research": "Research finished", "pr_research_magic": "Magic research finished", "pr_trained": "Soldiers trained",
	"pr_survey": "Province explored", "mg_life": "Spell: Herbomancy", "mg_death": "Spell: Necromancy", "mg_arcane": "Spell: Arcane", "mg_rift": "Spell: a rift", "mg_risen": "Spell: the dead rise",
	"mg_school": "A school of magic", "wn_exhaust": "Exhaustion", "wn_unrest": "Unrest", "wn_enemy": "Enemies near", "wn_ally": "Alliance", "mv_cavalry": "Galloping", "mv_army": "Marching"}

## [[id, name]]: every sound a mission can play ("own:<file>": one of the author's).
static func mission_sounds() -> Array:
	var out := SOUND_NAMES.keys().map(func(k): return [k, SOUND_NAMES[k]])
	if DirAccess.dir_exists_absolute(OWN_DIR):
		var seen := {}
		for f in DirAccess.get_files_at(OWN_DIR):
			var n := f.trim_suffix(".import").trim_suffix(".remap")
			if n.get_extension().to_lower() in ["mp3", "ogg", "wav"] and not seen.has(n):
				seen[n] = true
				out.append(["own:" + n, "Yours: " + n.get_basename()])
	return out


## The stream of mission sound id and its volume: [AudioStream or null, 0..1].
static func mission_stream(id: String) -> Array:
	if not id.begins_with("own:"):
		var path := "res://assets/audio/sfx/%s.mp3" % id
		return [load(path) if SFX_FILES.has(id) and ResourceLoader.exists(path) else null, SFX_FILES.get(id, 1.0)]
	var f := OWN_DIR + id.trim_prefix("own:").get_file()
	if ResourceLoader.exists(f):
		return [load(f), 0.7]
	if FileAccess.file_exists(f):   # (just put there: not imported yet)
		match f.get_extension().to_lower():
			"mp3":
				return [AudioStreamMP3.load_from_file(f), 0.7]
			"ogg":
				return [AudioStreamOggVorbis.load_from_file(f), 0.7]
			"wav":
				return [AudioStreamWAV.load_from_file(f), 0.7]
	return [null, 0.7]


## A mission's sound, on a player of its own: a new one ends the one before.
static func play_mission(id: String) -> void:
	if inst == null or not Settings.sfx_on:
		return
	var S := mission_stream(id)
	if S[0] == null:
		return
	if inst.mission_player == null:
		inst.mission_player = AudioStreamPlayer.new()
		inst.add_child(inst.mission_player)
	inst.mission_player.stream = S[0]
	inst.mission_player.volume_db = linear_to_db(maxf(0.0001, S[1] * Settings.sfx_vol))
	inst.mission_player.play()


## Play a sound effect. prov: where it comes from (quieter the further it is from the screen; -1 everywhere).
## web: sound.js sfx
static func play(name: String, prov := -1, vol := 1.0, pitch := 0.0) -> void:
	if inst:
		inst.sfx(name, prov, vol, pitch)


func sfx(name: String, prov := -1, vol := 1.0, pitch := 0.0) -> void:
	if not Settings.sfx_on or not SFX_FILES.has(name) or not buf.has(name):
		return
	var t := now()
	if last.has(name) and t - last[name] < SFX_GAP.get(name, 0.08):
		return
	var near := near_of(prov) if prov >= 0 else 1.0
	if near <= 0.02:
		return
	if name == "ui_error" and t - last_big < 0.8:   # error thunks stay quiet right after a big sound (web: sndQuietFor)
		return
	var stream: AudioStream = buf[name]
	if name == "bat_wall" and not CLASSIC:
		stream = wall_take(t)
		if stream == null:
			return
	last[name] = t
	if not (name.begins_with("ui_") or name.begins_with("sel_") or name.begins_with("mv_")) or name == "ui_deny":
		last_big = t   # (ui_deny: a refusal that already sounded, so the error thunk after it stays quiet)
	var p: AudioStreamPlayer = null
	for q in players:
		if not q.playing:
			p = q
			break
	if p == null:
		p = players[0]
		for q in players:
			if q.get_playback_position() > p.get_playback_position():
				p = q
	p.stream = stream
	p.pitch_scale = pitch if pitch > 0 else 1.0 if SFX_STEADY.has(name) else randf_range(0.95, 1.05)
	var lv: float = CLASSIC_FILES.get(name, SFX_FILES[name]) if CLASSIC else SFX_FILES[name]
	p.volume_db = linear_to_db(maxf(0.0001, lv * near * vol * Settings.sfx_vol))
	p.play()


## How loud something in province p should be, from where the camera looks: 1 on screen, fading to 0 two screens
## away. web: sound.js sndNear
func near_of(p: int) -> float:
	if main == null or main.game == null or main.cam == null or p < 0 or p >= main.game.G.provs.size():
		return 1.0
	var ic: Array = main.game.G.provs[p].ic
	var vs: Vector2 = main.get_viewport().get_visible_rect().size
	var s: Vector2 = (Vector2(ic[0], ic[1]) - main.cam.position) * main.cam.zoom.x + vs / 2
	var dx := maxf(0, absf(s.x - vs.x / 2) - vs.x / 2)
	var dy := maxf(0, absf(s.y - vs.y / 2) - vs.y / 2)
	var off := Vector2(dx, dy).length() / maxf(vs.x, vs.y)
	return maxf(0, 1 - off / 1.2)


## The footsteps or voice that fit a unit. web: sound.js sndKind
static func kind_of(u) -> String:
	if u == null:
		return ""
	if inst and inst.main and inst.main.game and u.kind == inst.main.game.WAYFINDER:
		return "wayfinder"
	if u.kind == Game.MASON:
		return "mason"
	if u.kind == "mage:A":
		return "mage"
	if u.kind == "army" and inst and inst.main and inst.main.game:
		var cav := 0
		var ogre := 0
		var n := 0
		for k in u.troops:
			n += u.troops[k]
			if inst.main.game.DSTATS.get(k, {}).get("cav", false):
				cav += u.troops[k]
			if inst.main.game.DSTATS.get(k, {}).get("ogre", false):   # (0.44.7: Ogres have their own voice)
				ogre += u.troops[k]
		if inst.main.game.mages_in(u) * 2 >= n:   # (0.44.17: a Mage / Druid / Warlock travelling as an army speaks as one)
			return "mage"
		if ogre * 2 > n:
			return "ogre"
		return "cavalry" if cav * 2 > n else "soldier"
	return ""


## Units set off: their footsteps. web: sound.js sndMove. 0.44.8: and one of their voice lines, the footsteps softer.
static func move(units: Array) -> void:
	if units.is_empty():
		return
	var k := kind_of(units[0])
	if k != "":
		var spoke := inst != null and inst.say(units[0], k, "mv")
		if spoke and k == "cavalry" and inst.main.game.race(units[0].owner) == "realm":
			return   # (0.44.11: a Rider's take was its horse; none since 0.47.5: mv_cavalry plays)
		var under := "army" if k in ["soldier", "ogre"] or (spoke and k == "cavalry") else k   # (0.44.16: Champions and Ogres march like infantry under their voice)
		play("mv_" + under, -1, 0.5 if spoke else 1.0)


## 0.44.8: one of a unit's takes for an action ("sel" or "mv"), picked at random (never the same twice running).
## False when its race has no voice lines for that kind of unit.
func say(u, k: String, act: String) -> bool:
	if CLASSIC or not Settings.sfx_on or main == null or main.game == null:
		return false
	var set_name: String = VOICE_SETS.get(k, {}).get(main.game.race(u.owner), "")
	var key: String = VOICE_ALIAS.get(set_name + "_" + act, set_name + "_" + act)
	if set_name == "" or not takes.has(key):
		return false
	var list: Array = takes[key]
	var pick := range(list.size())
	if TAKE_SEX.has(key):   # (Milord for a lord, Milady for a lady)
		var sx = main.game.sex_of(u.owner)
		var fit := pick.filter(func(j): return j < TAKE_SEX[key].size() and TAKE_SEX[key][j] == sx)
		if not fit.is_empty():
			pick = fit
	var i: int = pick[randi() % pick.size()]
	if pick.size() > 1 and i == int(last_take.get(key, -1)):
		var others := pick.filter(func(j): return j != i)
		i = others[randi() % others.size()]
	last_take[key] = i
	unit_voice.stop()
	unit_voice.stream = list[i]
	unit_voice.volume_db = linear_to_db(maxf(0.0001, VOICE_LEVEL * Settings.sfx_vol))
	unit_voice.play()
	return true


## A warning shown soon after a click or key press: the error thunk (web: ui_error on a refused order).
func on_toast(warn: bool) -> void:
	if warn and now() - last_input < 0.35:
		sfx("ui_error")


func _input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton or ev is InputEventKey) and ev.pressed:
		last_input = now()
	# M turns the music on or off (web: menu.js), unless you are typing
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_M and not ev.ctrl_pressed and not ev.alt_pressed \
			and not (get_viewport().gui_get_focus_owner() is LineEdit) and not (get_viewport().gui_get_focus_owner() is TextEdit):
		Settings.music_on = not Settings.music_on
		Settings.save_all()


func _process(dt: float) -> void:
	_music(dt)
	var g = main.game if main else null
	if g == null:
		if loop.playing:
			loop.stop()
		return
	_selection()
	if now() >= check_t:
		check_t = now() + 1.0
		_battle_loop(g)
		_watch(g)
	# the clash of blades fades in and out
	var want := loop_vol if Settings.sfx_on and not g.paused else 0.0
	if loop.playing:
		var cur := db_to_linear(loop.volume_db)
		cur = move_toward(cur, want * Settings.sfx_vol, dt / 0.6)
		loop.volume_db = linear_to_db(maxf(0.0001, cur))
		if want <= 0.0 and cur <= 0.001:
			loop.stop()


# web: sound.js sndBattleLoop: the clash of blades loops while one of your battles is on screen
func _battle_loop(g) -> void:
	var near := 0.0
	for b in g.battles:
		if b.start.has(Game.LOCAL):
			near = maxf(near, near_of(b.prov))
	loop_vol = SFX_FILES.bat_blades * near if near > 0.02 else 0.0
	if loop_vol > 0 and not loop.playing and Settings.sfx_on and not g.paused and buf.has("bat_blades"):
		var s: AudioStream = buf.bat_blades.duplicate()
		if s is AudioStreamMP3:
			s.loop = true
		loop.stream = s
		loop.volume_db = linear_to_db(0.0001)
		loop.play(randf() * maxf(0.0, s.get_length() - 5.0))   # (0.44.13: Daniel's long battle; each fight starts somewhere new)


# web: sound.js sndWatch: a hostile army stepping into your land
func _watch(g) -> void:
	var now_seen := {}
	for v in g.units:
		if v.kind == "army" and v.owner != Game.LOCAL and g.hostile(v.owner, Game.LOCAL) and g.owned(v.prov):
			now_seen["%d:%d" % [v.id, v.prov]] = true
	for k in now_seen:
		if not enemy_seen.has(k):
			sfx("wn_enemy")
			break
	enemy_seen = now_seen


# web: sound.js sndSelection: a voice for what you just selected (adding to a selection stays quiet)
func _selection() -> void:
	var hud = main.hud if main else null
	if hud == null:
		return
	var key := ",".join(hud.selection.map(func(u): return str(u.id)))
	if key == sel_key:
		return
	var was := sel_key
	sel_key = key
	if key == "" or hud.selection.is_empty() or hud.selection[0].owner != Game.LOCAL:
		return
	if was != "" and key.begins_with(was) and key.length() > was.length():
		return
	var k := kind_of(hud.selection[0])
	if k != "" and not say(hud.selection[0], k, "sel"):   # (0.44.8: their voice lines, else the old sound)
		sfx("sel_" + ("soldier" if k in ["cavalry", "ogre"] else k))


# --- music (web: menu.js musicStart / musicFadeTo / musicTarget, v102.js musicCheckTrack) ---

static var music_override := ""   # 0.46.3: a track that plays over the game's own (the mission briefing's)

func _music_want() -> String:
	if music_override != "" and ResourceLoader.exists(str(MUSIC_TRACKS.get(music_override, ""))):
		return music_override
	var g = main.game if main else null
	if g == null or g.tutorial != null:
		return "tavern"
	var r: String = str(g.race_of.get(Game.LOCAL, "realm"))
	return "swamp" if r == "swamp" else "wood" if r == "wood" else "tavern"


## 0.33.0: the main menu (or a page of it) is up, with no game behind it: the campfire, and no music.
func on_menu() -> bool:
	return main != null and main.game == null and main.menu != null and main.menu.visible


func _music(dt: float) -> void:
	var g = main.game if main else null
	var target: float = Settings.music_vol * (0.5 if g != null and g.paused and music_override == "" else 1.0) if Settings.music_on and not on_menu() else 0.0
	_campfire(dt)
	var want := _music_want()
	if track == "":
		track = want
		_load_track(want)
	if want != track and swap_t < 0:
		swap_t = 1.2   # fade out, switch, fade back in
	if swap_t >= 0:
		swap_t -= dt
		music_vol = move_toward(music_vol, 0.0, dt / 1.2)
		if swap_t < 0 or music_vol <= 0.0:
			swap_t = -1.0
			track = want
			_load_track(want)
	else:
		# 3 s to come in the first time, 0.6 s for other changes (web: musicFadeTo)
		var rate := (maxf(target, 0.05) / 3.0) if music_vol < target else (1.0 / 0.6)
		music_vol = move_toward(music_vol, target, dt * rate)
	if music_vol > 0.0005 and not music.playing and music.stream != null:
		music.play()
	elif music_vol <= 0.0005 and music.playing and not Settings.music_on:
		music.stop()
	music.volume_db = linear_to_db(maxf(0.0001, music_vol))


## 0.33.0: the campfire fades in on the main menu (at the sound effects' volume) and out when a game starts.
func _campfire(dt: float) -> void:
	if campfire.stream == null:
		return
	var want: float = Settings.sfx_vol * CAMPFIRE_LEVEL if Settings.sfx_on and on_menu() else 0.0
	campfire_vol = move_toward(campfire_vol, want, dt / (1.5 if want > campfire_vol else 0.6))
	if campfire_vol > 0.0005 and not campfire.playing:
		campfire.play()
	elif campfire_vol <= 0.0005 and campfire.playing:
		campfire.stop()
	campfire.volume_db = linear_to_db(maxf(0.0001, campfire_vol))


func _load_track(k: String) -> void:
	var path: String = MUSIC_TRACKS[k]
	if not ResourceLoader.exists(path):
		return
	var s: AudioStream = load(path)
	if s is AudioStreamMP3 or s is AudioStreamOggVorbis:   # (the briefing's is an .ogg: it loops without a gap)
		s.loop = true
	music.stream = s
	if music_vol > 0.0005 or Settings.music_on:
		music.play()


## A tutorial step's voice line, when there is one: res://assets/audio/tutorial/t<id>.mp3 (web: tutorial.js
## TUT_AUDIO; the web game has none yet, so the folder is empty until they are recorded).
static func tutorial_voice(id) -> void:
	if inst == null:
		return
	inst.voice.stop()
	var path := "res://assets/audio/tutorial/t%s.mp3" % str(id)
	if not ResourceLoader.exists(path):
		return
	inst.voice.stream = load(path)
	inst.voice.volume_db = linear_to_db(maxf(0.0001, (Settings.sfx_vol if Settings.sfx_on else 0.0)))
	inst.voice.play()
