class_name Fonts
extends RefCounted
## The game's typefaces (web: game_shell.html --font-display, --font-ui, the outliner's names). Bundled with their
## licenses in assets/fonts so every PC shows the same type:
##   display: Cinzel Decorative (titles, window heads)
##   ui:      Alegreya (everything else; the web game's Cinzel isn't bundled)
##   names:   Alegreya SemiBold (the outliner's unit and province names, in place of the web game's Grenze Gotisch)
## DejaVu Sans stands behind each for the symbols they lack (✓ ✗ ⚔ …).

static var ui: Font
static var bold: Font
static var italic: Font
static var names: Font
static var display: Font
static var display_bold: Font


static func load_all() -> void:
	if ui != null:
		return
	var sym = load("res://assets/fonts/DejaVuSans.ttf")
	var mk := func(path: String) -> Font:
		var f = load(path)
		if f == null:
			return ThemeDB.fallback_font
		if sym != null:
			f.fallbacks = [sym]
		return f
	ui = mk.call("res://assets/fonts/Alegreya-Regular.ttf")
	bold = mk.call("res://assets/fonts/Alegreya-Bold.ttf")
	italic = mk.call("res://assets/fonts/Alegreya-Italic.ttf")
	names = mk.call("res://assets/fonts/Alegreya-SemiBold.ttf")
	display = mk.call("res://assets/fonts/CinzelDecorative-Regular.ttf")
	display_bold = mk.call("res://assets/fonts/CinzelDecorative-Bold.ttf")
	# 0.19.7: the pixel fonts, once their files are in assets/fonts (see the UI tracker's Fonts tab):
	# Alagard for titles, m6x11 (or m6x11plus) for everything else. Drawn with hard pixels, no smoothing.
	var px := func(path: String) -> Font:
		if not ResourceLoader.exists(path):
			return null
		var f = mk.call(path)
		if f is FontFile:
			f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			f.hinting = TextServer.HINTING_NONE
			f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		return f
	var title_px = px.call("res://assets/fonts/alagard.ttf")
	if title_px != null:
		display = title_px
		display_bold = title_px
	var body_px = px.call("res://assets/fonts/m6x11plus.ttf")
	if body_px == null:
		body_px = px.call("res://assets/fonts/m6x11.ttf")
	if body_px != null:
		ui = body_px
		bold = body_px
		italic = body_px
		names = body_px


## Make Alegreya the default everywhere (controls, rich text and anything drawn with the fallback font).
static func apply() -> void:
	load_all()
	ThemeDB.fallback_font = ui
	var th: Theme = ThemeDB.get_project_theme()
	if th != null:
		th.default_font = ui
		th.set_font("bold_font", "RichTextLabel", bold)
		th.set_font("italics_font", "RichTextLabel", italic)
		th.set_font("bold_italics_font", "RichTextLabel", bold)


## A title in Cinzel Decorative.
static func title(c: Control, heavy := true) -> void:
	load_all()
	c.add_theme_font_override("font", display_bold if heavy else display)
