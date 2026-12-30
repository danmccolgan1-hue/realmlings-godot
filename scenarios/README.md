# Scenarios

The campaign's missions and the challenges, one JSON file each (`<id>.json`), made with the scenario editor
(developers only). The file format is described at the top of `scripts/sim/scenario.gd`.

- The settings are plain JSON; the map is SaveCodec-encoded so every number stays exact. Don't edit the map by hand.
- These files are packed into the game (`export_presets.cfg`: `include_filter`); this README isn't.
- Play one while developing: `godot --path . -- --scenario=res://scenarios/<id>.json`
- `tests/test_scenarios.gd` reads, checks, plays and reloads every file here.
- The Campaign and Challenges menus list these files by `kind`, in `order` (then title). A campaign mission opens when
  the one before it is won; `needs` lists other scenarios that must be won first. Wins are kept per profile
  (`scripts/core/progress.gd`).
- `sounds/`: your own mp3, ogg or wav files for the "Play a sound" trigger effect.
