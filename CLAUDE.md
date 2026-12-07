# Realmlings (Godot)

The Godot 4.7.2 port of Realmlings, a browser grand strategy game. GDScript only. Target: Windows.

- **Source of truth for rules:** this Godot game. The web game (`reference/web-v106/`, v106) was retired on 2026-12-06 and is kept for reference only: its `HANDOFF.md` explains every system, and `docs/RULES_SPEC.md` maps each system to the files and functions that were ported. New rules need not match it.
- **First milestone:** Realmlings only, on the 10-province Practice island (`RealmGen.generatePractice`), the player alone. Computer nations, war and diplomacy come later.
- **Layout and naming:** `docs/NAMING.md`. Rules in `scripts/sim/` never draw; views in `scripts/view/` never change state. Art is reached through `assets/art/**/manifest.json` so it can be swapped (pixel art later).
- **Data:** `data/*.json` is edited directly (Dan's decision, 2026-12-07: the web game is retired). It first came from the web game through `tools/export_data.py`; don't re-export, that would undo the edits since.
- **Art:** `assets/art/` is rendered from the web game's drawing code by `tools/export_art.py`.
- **Tests:** `godot --headless --path . --script res://tests/run_tests.gd`. The map generator test compares islands against the web generator's output for the same seeds (`tests/fixtures/`). The trace tests (play, economy, setup, war, ai, siege, dipl) compare against fixtures recorded from this game: after an intended rule change, re-record them with `RECORD=1` (see `tests/test_record.gd`) and look over the diff.
- Comment each ported function with its origin: `# web: <file> <function>`.
