extends RefCounted
## 0.46.0: the mission briefing: its file read back as written, the player's leader on the left all through, the
## one speaking now on the right (empty for the player's own lines and a narrator), the words typed a letter every
## 0.025 s, the next line after the pause, a click finishing a line, Replay from the start, Start ending it, and
## the map intro finishing on its own and on a click.

func run() -> Array:
	var errs := []
	var B := {"id": "zz_brief_test", "title": "", "bg": "", "intro": "", "objectives": "",
		"lines": [{"speaker": "ensign_martin", "text": "Hold."}, {"speaker": "captain_anders", "text": "We hold the ford."}, {"speaker": "", "text": "Night."}]}
	if not Briefing.write(B):
		errs.append("file: not written")
	var back := Briefing.read("zz_brief_test")
	if back.get("lines", []).size() != 3 or str(back.lines[1].speaker) != "captain_anders":
		errs.append("file: read back %s" % back)
	DirAccess.remove_absolute(Briefing.DIR + "zz_brief_test.json")
	if not Briefing.read("zz_brief_test").is_empty() or not Briefing.read("").is_empty():
		errs.append("file: a briefing that isn't there read as something")
	if Briefing.has_any({}) or not Briefing.has_any(B):
		errs.append("has_any is wrong")
	var sc := {"title": "The Ford", "player": {"leaders": ["ensign_martin", "captain_martin"]}, "quests": [{"kind": "main", "title": "Hold the Ford"}, {"kind": "side", "title": "Wood"}]}
	var br := Briefing.new(B, sc, null, false)
	var root: Window = Engine.get_main_loop().root
	root.add_child(br)
	br.end_opening()   # (0.47.22: the picture and the level's name come first)
	if br.title_l.text != "The Ford":
		errs.append("title: %s" % br.title_l.text)
	if br.obj_text.text != "• Hold the Ford":
		errs.append("objectives (from the main quests): %s" % br.obj_text.text)
	if br.left_pic.texture != Hud.leader_icon("ensign_martin") or br.left_name.text != "Ensign Martin":
		errs.append("left: not the player's leader (%s)" % br.left_name.text)
	# (0.47.21, Daniel: it is a dialog: the one he talks with stands on the right, dimmed)
	if br.right_name.text != "Captain Anders" or br.left_pic.get_parent().modulate != Color.WHITE or br.right_pic.get_parent().modulate == Color.WHITE:
		errs.append("line 1 (the player's own): Anders should stand dimmed on the right, the left lit")
	br._process(0.025 * 2.5)
	if br.shown != 3:
		errs.append("typing: %d letters after 0.0625 s, want 3" % br.shown)
	br._process(1.0)
	br._process(5.0)
	if br.line_i != 0:
		errs.append("line 1 should wait for a key, not move on by itself")
	br.skip_ahead()
	if br.line_i != 1 or br.right_name.text != "Captain Anders" or br.left_pic.get_parent().modulate == Color.WHITE or br.right_pic.get_parent().modulate != Color.WHITE:
		errs.append("line 2: Anders should be on the right, the player dimmed (line %d, %s)" % [br.line_i, br.right_name.text])
	br.skip_ahead()
	if br.shown != br.talk.get_total_character_count():
		errs.append("a click should show the rest of the line")
	br.skip_ahead()
	if br.line_i != 2 or br.right_pic.texture != null:
		errs.append("line 3 (a narrator): no portrait on the right")
	br.skip_ahead()
	br.skip_ahead()
	if not br.done or not br.talk.get_parsed_text().contains("End of Briefing"):   # (0.47.22: the end card)
		errs.append("after the last line it should be done")
	br.replay()
	if br.line_i != 0 or br.done:
		errs.append("Replay should start again from the first line")
	var gone := [false]
	var br2 := Briefing.new(B, sc, null, false)
	root.add_child(br2)
	br2.exited.connect(func(): gone[0] = true)
	br2._exit()
	if not gone[0]:
		errs.append("Exit: no exited signal")
	var started := [false]
	br.started.connect(func(): started[0] = true)
	br._start()
	if not started[0]:
		errs.append("Start: no started signal")
	var it := BriefingIntro.new({"intro": "nothing_here.png", "mark": [0.3, 0.6]})
	var fin := [0]
	it.finished.connect(func(): fin[0] += 1)
	root.add_child(it)
	it._process(0.1)
	if fin[0] != 1:
		errs.append("intro: with no picture it should go straight on")
	var it2 := BriefingIntro.new({"intro": "", "mark": [0.3, 0.6]})
	it2.pic.texture = PlaceholderTexture2D.new()
	it2.finished.connect(func(): fin[0] += 10)
	root.add_child(it2)
	it2._process(1.0)
	it2._skip()
	if it2.t < BriefingIntro.REVEAL_S or fin[0] != 1:
		errs.append("intro: the first click should show the whole map, not end it")
	it2._skip()
	if fin[0] != 11:
		errs.append("intro: the second click should go on")
	errs += links()
	return errs


## 0.46.2: [[links]] to the Codex in what people say.
static func links() -> Array:
	var errs := []
	var s := "This map would be best kept in a [[Reliquary]], or [[Mage Tower|a tower]] [not this]."
	var bb := CodexWindow.link_bbcode(s)
	if not bb.contains("[url=codex:Reliquary]") or not bb.contains("[url=codex:Mage Tower]") or not bb.contains("[u]a tower[/u]") or not bb.contains("[lb]not this]"):
		errs.append("links: bbcode %s" % bb)
	if CodexWindow.link_plain(s) != "This map would be best kept in a Reliquary, or a tower [not this].":
		errs.append("links: plain %s" % CodexWindow.link_plain(s))
	if CodexWindow.link_targets(s) != ["Reliquary", "Mage Tower"]:
		errs.append("links: targets %s" % [CodexWindow.link_targets(s)])
	var got := [""]
	CodexWindow.opener = func(n): got[0] = n
	CodexWindow.follow("codex:Reliquary")
	if got[0] != "Reliquary":
		errs.append("links: a click didn't open the Codex at Reliquary")
	var d := DialogBox.new()
	Engine.get_main_loop().root.add_child(d)
	d.ask("T", "", [{"id": "ok", "label": "Go", "why": null}], func(_i): pass, [], {"name": "Ensign Martin", "words": s, "color": Color("#5aa0ff"), "rest": ""})
	if d.type_to != "Ensign Martin".length() + 2 + CodexWindow.link_plain(s).length():
		errs.append("links: the dialog types to %d, not to the end of what shows" % d.type_to)
	d.queue_free()
	return errs
