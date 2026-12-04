# Handoff for a new Claude conversation (2026-12-03, version 0.19.8)

Attach or paste this whole file at the start of a new conversation, or tell Claude: "Read docs/HANDOFF_CLAUDE.md
in my Realmlings folder and continue from there." Also read the repo's `CLAUDE.md`.

**Last conversation (2026-12-02/03) did:** the pixel-art conversion of almost the whole game: icons, the interface,
map art, units and monsters, ground, fog, villagers, effects, walls, roads, Death Mountain, markers, spells, unit
portraits, plus a first round of fixes after I played it (see "Pixel art"). Still waiting on art: walking poses,
the mason's hammering, building sites (the **Animations** tab of the art tracker). Still 0.19.7 (no release yet).

**Latest (2026-12-03, 0.19.8, commit `fb8d27e` on `server`):** Units v2 is in the game. All unit sheets (my zip
`selected-images` → `/home/claude/ua`, files named `A_building_site_on_a...-N.png`, N = number) installed by
`tools/art/install_units_v2.py install` (uses `tools/art/unitlib.py`; `preview [bodies]` makes check pictures;
before re-running: `git checkout -- assets/art/units && git clean -fd assets/art/units`). Each kind gets
`units/<race>/<name>_anim.png` (rows: dr, ur, then hammer or cast; 8 frames; manifest `anim: true, fw, fh, pad, rows`)
plus regenerated d0-d7 stills (battles and portraits use them). Code: `Art.unit_anim / anim_dir / draw_unit`;
map_view draws single units and army figures from sheets (Masons hammer while building, Mages cast, the Grand
Elemental glides with `glide: true`). Building sites (zip 0 wood, 1 realm, 2 swamp) are
`buildings/<race>/site.png`, drawn while a level-1 building is under construction. Fixes made while installing:
Woodling soldier and mason up-right walks turned mid-walk (first 4 frames used twice; redo for smoothness), Mage
up-right staff missing in frames 7-8 (copied in), Woodling mason hammer purple splash removed, mirrored sheets
(Rider up-right, Woodling mason walk + hammer, Realmling mason hammer, Realmling soldier up-right), Swampling
teeth flicker, Woodling Ranger tunic lightened in green (white shirt), Champion's fist hidden by the cape (left
hand used), Ogre/Champion big weapons held at -140°. Unused: rider sheet 27 (rearing, maybe a charge later).
Delivered as `Realmlings-godot\pixel_units_v2_update.zip` (extract into `realmlings-godot` itself).
Next: attack swings with the weapons, the sling (no unit uses it yet), optional redraws listed above.
**Armor colours (2026-12-04, commit `67ac1f9`, `armor_colors_update.zip`):** soldiers' vests take their armor's colour
(Realm blue chain / grey plate, Swamp green wyvernscale / white dragonbone, Wood pale green mithril / pale pink ornate).
`unitlib.armor()` paints only the vest (torso band per body, colour tests in `ARMOR_BAND/ARMOR_COL`); the installer
writes copies `<file>_a1.png` / `_a2.png` for the Armory soldiers and Rangers (`install_units_v2.py armor` makes only
those); `Art.armored` picks the copy, else leaves the picture as it is (Riders, Ogres, Champions have no armor colours).
Screenshot flag `--armorlooks` (the race's first design in its 3 armors at the capital).
**2026-12-04 later (commit `5fff69f`):** Realmling Mason walk = sheet 112 (114 barely moved). **Ground 3x finer**: new
192 px textures from `Realmlings pixel art\Tilesets` (forest/swamp only greens and blues), `land.gdshader` px 0.667
world units per texel, `tsize` 192; grass/desert made seamless with `tools/art/seamless_tile.py`; the shader reads the
baked terrain smoothly and picks terrains by hue (fixed a checkerboard of forest squares). Water layers
(`tiled.gdshader`, sea/shallows/river/beach) are still the old coarse 2-unit pixels. **Fonts back to Alegreya /
Cinzel Decorative** (the pixel-font block in `fonts.gd` is removed; the pixel font files on my PC are now unused).
**2026-12-04 (commit `629e9c8`):** units are now **full size** (`install_units_v2.py` RES = 2: the RD frames are real
detail; fists found on the half-size copy, weapons placed at 2x), unit .import files have mipmaps on and MapView draws
with `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`. Building selection ring drawn before buildings; selected army = thin gold
ring. Armory Training Order window fixed (autowrap labels without width grew it). Notification banners restored to
the painted originals. `tools/art/building_icons.py` remakes icons/<race>/build_*.png from the map buildings.
**2026-12-04 (commit `744afbc`): weapons are drawn by the game.** `assets/art/weapons/` is Daniel's to edit: one
upright PNG per weapon id (Armory weapons from the gear icons turned upright, bow/crossbow/sling, shield_kite/round/
tower) + `weapons.json` (grip fractions, pose family, scale, and the `poses` table per row dr/ur). Made once by
`tools/art/weapons_seed.py` (won't overwrite without --force). Unit sheets now hold the bare body; manifest `hold`
gives each frame's fist (main + off, sheet px), `k`, `wscale`, `dr_angle`, default `weapons`; `<name>_hands.png`
redraws the fingers over the handle. `Art.unit_gear` (design weapon/off/shield) + `Art._held/_draw_held` in
`draw_unit`. Stills d0-d7 still have the old baked weapon (battles, portraits). Other changes that round: Ogre colour
kinds `d_sw_ogre_friesian/percheron`, sling Slingers, pioneers sized to the Mason, no bobbing, idle look-round
(`MapView._view_th`, view only), `_sel_ring` one smooth ring, townsfolk detours (`MapTown._obstacles/_detour`),
plot buildings drawn before settlements, Death Mountain ash (`DEATH_GROUND` + shader `cdeath`), stone walls all
diagonal pieces, `Hud.building_icon`, race `cmd_*` icons removed (old 0.17 art), auto switches E/R
(`tools/art/auto_icons.py`), `tools/art/unit_cmd_icons.py`, `Hud.frame_portrait`, Strider/Wright (`Races._short_sw`),
Fireshock, RULES19: Mason walks to the plot, towers train or upgrade.
Calm swamp (teal, `ground_src/swamp_raw.png`) and forest (`forest_raw.png`, shifted from its bright #07400c onto the old forest green #386234, marks doubled) installed 2026-12-04. Water layers still coarse.

## Where things are

- **Repo:** https://github.com/danmccolgan1-hue/realmlings-godot (public). Work branch: **`server`**, not merged
  into `main`. **GitHub `server` = `1752dda` + this handoff commit** (everything in this file is pushed).
- **Claude can push now:** the conversation's clone at `/home/claude/realmlings-godot` pushes to `server`
  (`git -c push.negotiate=true push origin server`). Commit author: the one of commit `d742489`. Never force-push.
- **My PC (Windows):** `C:\Users\Woods\Documents\Realmlings\Realmlings-godot\realmlings-godot` is a git clone
  that Claude does not commit in; Claude reaches `C:\Users\Woods\Documents\Realmlings` through the desktop app's
  device bridge (list, stage, write files; no shell, no deleting).
  - Small changes: Claude writes the files straight in (CRLF for text; stage first and pass the file's mtime as a
    guard).
  - Big changes: Claude writes a zip next to the folder (`Realmlings-godot\pixel_*_update.zip`); I extract it with
    Extract All **into `realmlings-godot` itself** (delete the zip's own name from the end of the path), replacing
    files. Extracting into a subfolder gives "Failed to load script res://pixel_..." errors: delete that subfolder.
  - Zips so far, in order: map, units, ground_fx, final, fixes (all extracted except, at the time of writing,
    `pixel_fixes_update.zip`). Old art files that were deleted in git are still on my PC (harmless: the manifests
    no longer list them).
- **Pixel art folder (mine):** `C:\Users\Woods\Documents\Realmlings\Realmlings pixel art\` (Icons, UI, Flags,
  Loading Screens, Scenery, Units, `effects, clouds, tiny guys`, `walls, gates, death mountain`). The art model
  returns zips named `selected-images-<date>.zip`, pictures numbered newest first.
- **Godot:** 4.7.2, GDScript only. In Claude's workspace: `/home/claude/godot/godot` (download
  `https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip` if
  missing), then `--headless --path . --import`. GDScript warnings are errors (e.g. a `:=` from a Variant).
- **Rules reference:** `reference/web-v106/` (the web game). `docs/RULES_SPEC.md` maps systems to files.
- **Close Godot before any git operation on my PC** (it rewrites `project.godot` / `export_presets.cfg`).

## Pixel art (2026-12-02/03)

**The art tracker** is a Sheets artifact, "Realmlings Map Art Tracker" (https://claude.ai/artifact/7HEZhuumTGq5qBnCb6BWwx),
tabs: Map Art, Next batches (units, batches 1-8), Units guide, Next steps (9-12), Last batches (13-16), Fixes
(17-21, replaced by Animations), **Animations (open)**, Progress, Style guide. The Animations tab (2026-12-03) is for the art
model's **animate feature** (its plain prompts kept redrawing the character). **Decision: units move in 4 diagonal
directions only** (down-right, up-right; mirrored for the left ones; straight moves use the nearest diagonal; standing =
the walk's first frame). Rows: per unit `Walk down-right` (ref `views/<race>_<unit>_threequarter.png`) and `Walk up-right`
(ref `views/<race>_<unit>_back.png`, prompt turns him right), 3 mason hammering loops (down-right), no batch numbers,
a Priority column. Expected files: `units/<race>/<unit>_walk_downright.png`, `_walk_upright.png`, `mason_build.png`.
The reference pictures, numbered by tab row, are in `Realmlings pixel art\Animation pictures` on my PC (and in
`docs/art_refs/units/views/`). Done: Realmling Swordsman both (frames only sent in chat 2026-12-03, not saved yet);
~18 older Realmling side/front/back walks exist on my PC, unused. Code still to do: 4-direction sprite choice.
Building sites are still batch 21.
Walk previews: `/home/claude/scripts/walk_preview.py`-style GIFs (stand/walk alternation) to check art before installing. Each row: batch, done box, file, prompt with exact pixel size, attach, notes.
The art model does 8 pictures at a time; I had used ~60% of its usage before the units. The earlier UI tracker
and icon sheets are separate artifacts.

**Units v2 (decided 2026-12-03, replaces the Animations plan):** Retro Diffusion can't turn an existing picture
reliably (references are only loose guides), so all units are being redone as one sheet per body made in one prompt:
row 1 facing down-right, row 2 up-right, each 1 standing + 8 walk frames (8 frames: 4 was too choppy), frames 48×64
(Mage 48×80, Rider 80×96, Ogre 96×96, Champion 64×112, Elemental 64×96); masons have a 3rd row (hammering). **4 diagonal
directions only**, left ones mirrored. Nation colour stays on flags only. **Soldiers have empty closed fists**: one
soldier body per race (Swamp = the Berserker) + weapon stills (sword, spear, club, axe, bow, crossbow, sling; batch 22,
shared by all races) placed in the fist in code, flipped, swung for attacks; two-weapon Berserkers hold one in each
fist (the left fist swings). Archers/crossbowmen/slingers = soldier + lighter tunic; Thug = Berserker, no weapon,
darker tunic (both recoloured in code). Own sheets: Mage x3, Mason x3, Pioneer x3, Rider, Ogre, Champion, Grand
Elemental. Prompts: tracker tab **Units v2** (74 rows, `tools/art/units_v2b.py`), using Retro Diffusion's "Animate this image"
(uses the picture as frame one): per unit 1) still facing down-right (normal generator), 2) Rotate 8 frames (take the
up-right frame), 3) Walking 8 frames on the still, 4) Walking 8 frames on the up-right frame (masons: 5) Custom Action
hammering). RD fills ~82% of the height on diagonals, so canvases are asked taller (48×73 → ~60 tall); downloads are
often saved at 2× (halve losslessly); a 96×128 native still halves fine too. Any height works: the game sizes each unit
from its own picture. **Stills are asked at double size** (e.g. 96×146 → ~120 tall, halved to ~60): RD draws
clean edges big but rough ones small (`tools/art/units_v2c.py` is the current tab builder; `clean_edges.py` adds a
solid outline and drops stray pixels). Looks: Realmling soldier/rider wear a **pointed Norman nasal helmet** ("round
steel helmet" kept giving WWII helmets; the soldier uses `realm_soldier_palette` with no greens); **Woodling soldiers
wear a green hood**. Test: Realmling soldier (still chosen 2026-12-03: 96×128, 119 tall, brass-rimmed helmet with
cheek guards; halve to ~59) + weapons batch 22. Palettes per race
(`tools/art/units_v2/*_palette.png|hex`, made by `tools/art/make_palettes.py` from the current art) are attached to
every prompt; palettes and look references are in `Realmlings pixel art\Units v2` on my PC. Old units stay until each
sheet replaces them. Still to write in code: the 4-direction sheet animator, fist tracking + weapon layering, tunic
recolours. Helpers: `save_anims.py` (strips, palette snap, baseline), `clear_bg.py` (white backgrounds),
`palette_match.py`. The earlier Animations tab and the 5 walks in `tools/art/anim_src/` are superseded.

**Units v2 test passed (2026-12-03):** Realmling soldier files in `Realmlings pixel art\Test` (weapons 0 sling, 1 crossbow,
2 club, 3 bow, 4 sword, 5 spear, 6 axe; 9 still + 10 walk down-right; 11/12 rotation; 7 + 8 walk "up-right", which came out
facing up-left and is mirrored). RD rotation sheets go clockwise from top-left (frame one); **up-right = bottom-left
cell**. Weapon placement: `tools/art/weapon_walks.py` (halve frames, find the right fist = pink skin r-g>=55 on the outer
side of the lower body, hidden hand interpolated, weapon rotated around its grip, fingers redrawn over the handle).
Approved poses in its `POSE` table (down-right: sword/club/axe turned to point forward at the waist, spear -30°; up-right:
outward lean with a small swing-back, axe not mirrored, crossbow behind the body). I'm now making the other units.
Swampling soldier (Berserker) done 2026-12-03: `Test\Keep_the_starting_fr...-N.png` (2 still + 3 walk down-right, 0 still +
1 walk up-right, already facing up-right; 4/5 rotation). `weapon_walks.py swamp`: goblin hands found as the lowest end
of the bare green arm (`goblin_skin`, `ARM_END`), hand finds far from the usual spot count as hidden, flickering white
teeth removed, two-weapon Berserkers = mirrored pose in the left fist drawn behind the body.

**Rules for the art:** 16-bit pixel art, 3/4 top-down (2:1), 1-px outline #1d1a22, light from the top-left, no
anti-aliasing, transparent background, exact pixel sizes in every prompt. Units: one strip of 5 views (front,
3/4 right, right profile, 3/4 away, back); monsters one side view facing right. Anything to be tinted is drawn in
white/greys.

**How it is installed** (scripts in `tools/art/`, kept so it can be redone):
- `install_map_pixel.py`: scenery, landmarks, buildings, towns, houses. Each picture keeps the world size and
  anchor of the art it replaces (drawn area matched, anchor carried over), enlarged by a whole number (nearest) so
  the game's smooth filtering stays crisp; manifest entries get `"pixel": true`. Buildings get `_rise25/50/75`
  (cut from the bottom up); towns are one `<stage>.png` per race (map_view falls back to the old per-terrain
  names); house roofs/thatch/leaves recoloured per nation colour.
- `install_units_pixel.py`: strips split at empty columns; d0 front, d7/d6 3/4-right/profile, **d3/d5 = the back
  view** (the model drew most "3/4 away" views facing front), d1/d2 mirrored; a flat shadow added; Mage cast
  variants = a coloured glow; monsters d6 as drawn, d2 mirrored; blue/gold dragons recoloured from the red one;
  Woodling Mason skin recoloured; Ogre and Swamp Pioneer run frames dropped.
- `unit_portraits.py` (outliner/queue/button pictures from the pixel units), `folk_sheets.py` (villagers: walk
  frames x skin/clothes variants, `MapTown._draw_px_folk`), `ground_tiles.py` (seamless textures),
  `fx_strips.py` (effects), `last_batch_prep.py` (walls, roads, river/beach/lava, marks, spells, Death Mountain),
  `pixelate_banners.py` (notification banners), `make_pixel_flags.py` (emblem highlights capped).
- UI: `scripts/ui/ui_skin.gd` (UiSkin: theme, 9-slice panels, buttons, cursors, glyphs), `UiKit.skin()`.

**Where the game draws them:**
- Ground: `scripts/view/land.gdshader` (land layer: nearest terrain from the baked blend, dithered borders,
  texture patches from random offsets + slow light/dark patches) and `tiled.gdshader` (sea, shore, lakes, rivers,
  beach). Borders and beach have their own layers (`landedge`, `beach`). Textures in `assets/art/ground/common/`.
- Fog: `fog.gdshader` with pixel clouds (`assets/art/fog/common/`) and a dithered edge.
- Effects: `Art.fx(ci, name, at, frame, size, col, flip, rot)` / `Art.fx_frame`; strips in `assets/art/fx/common/`
  (hit, slash, dust, smoke, fire, explosion, magic, projectiles, cast_circle, shockwave, quake_crack, stasis, mend,
  flame_wall, falling_star, time_warp, ripple, glint, firefly). Every call falls back to the old shapes.
- Walls: `MapView._px_wall` / `_px_gate` (pieces stepped along the border; straight-on for level borders, slanted
  and mirrored for sloping ones; towers, cracked stone, rubble; gate pennants tinted). Roads: cobble texture on the
  `roads` kept layer (its `texture_repeat` is on). Death Mountain: `MapLandmarks._death_px` (massif + 4 peaks).
  Markers in `assets/art/marks/common/` (battle swords, rings, lair skull, hatching tiled via `_hatch_tiles`).
- Fonts (`scripts/ui/fonts.gd`): Alagard for titles; for text **Pixel Operator** (`PixelOperator.ttf` +
  `-Bold.ttf`) if present, else m6x11plus/m6x11; drawn at fixed size 16 and scaled. The font files are only on my
  PC (`assets/fonts`), not in the repo; credits still to add (Alagard CC-BY: Hewett Tsoi/Pix3M; m6x11: Daniel
  Linssen; Pixel Operator CC0).

**Picture flags** (`xvfb-run -a godot --path . --rendering-driver opengl3 -- <flags> --shot=x.png`): `--race=realm|
swamp|wood`, `--houses`, `--capital`, `--zoom=N`, `--play=N`, `--fx` (a battle), `--siege` (walls, needs nations),
`--reveal`, `--death` (Death Mountain), `--research`, `--armory`, `--settings`, `--newgame --menu`.

**Open (my 2026-12-03 list):**
- Waiting on art (Animations tab): walking poses (alternate with standing, less bobbing), mason hammering (show
  while building), building sites with rope fences (replace the half-built `_rise` pictures).
- Not done in code yet: province/roster cards, minimap frame, race toggles on New Game, town ground per terrain,
  army banner and name plaque (art exists, unused), shore foam (art failed; coast line stays code).
- Not checked on screen: stone walls with gates, spell effects in play, the fonts at every size.

## The server (DigitalOcean)

- Droplet: Ubuntu 24.04, 1 GiB, NYC, IP **157.245.250.30**, SSH as `root` with my key. Firewall TCP 22 and UDP
  **24565-24569**. Service `realmlings` (24565) + template `realmlings@.service` (`systemctl enable --now
  realmlings@24566`), saves in `saves-<port>`; about 3 fit. Logs: `journalctl -u realmlings -n 50 --no-pager`.
  Full guide: `docs/SERVER.md`.
- Update: export **Windows Desktop** and **Linux Server** (no debug), then `powershell -ExecutionPolicy Bypass -File
  tools\server\update_server.ps1 -Ip 157.245.250.30`; send friends the new `Realmlings.exe` (other versions are
  refused). My Linux export path is `./Realmlings.x86_64`; delete any stale `build\server\Realmlings.x86_64`.

## How multiplayer works (decisions I made)

- One server process = one game; the first player to join leads the lobby; fresh random seed per lobby; a player
  may start alone. "Host locally" / "Host online" (`OnlinePorts` probes 24565-24569, joins a random empty lobby of
  the same version). Observers ("Watch"): seat 0, `Game.spectator`, `Game.spy_view()` between steps.
- A game with no player left ends after 30 s (at once if the last player left from the menu); a last save is kept
  and `MpServer.fresh_lobby()` reopens a lobby. Multiplayer games start paused; anyone may start them.

## Game rules changed in 0.19.3-0.19.7 (short)

- Starting positions (`spawn_first/spawn_block/spawn_pick`, `SPAWN_GAP` 40, Spawn near players); Map Settings with
  Min/Max for Peninsulas, Coves, Trees, Lakes (`Game.roll_map`); Random race; Dungeon in any multiplayer game;
  quests start on picking up a relic; automatic Wayfinders (Auto Explore/Survey/Dig); 0.19.6 desync fix (views
  wrote `shownF`); 0.19.7 occupation bars/hatching and war panels, `set_terrain` fix, dig sites need your own
  survey, `dig_at`, Develop/Dismantle/Destroy through `game.do`, rally points, tutorial panel fix, late-game speed
  (`MapTown.danger_provs`), the river freeze, the draw-once map (kept layers). Details: `git log` and
  `scripts/ui/patch_notes.gd`.

## Architecture rules Claude must keep

- Lockstep: STEP 0.05 s, DELAY 3 steps, checksum every 100 steps; a mismatch resyncs by sending the save.
- Every rule deterministic (`DMath`, the game's own random streams, never `randf()` in rules).
- **Views never change state.** Player actions go through `game.do()` → `apply()`; host-only in
  `Lockstep.HOST_ONLY`. Rules never branch on whether `on_dialog` is connected.
- Per CLAUDE.md: sim never draws; comment ports with `# web: <file> <function>`; `data/*.json` only via
  `tools/export_data.py`; art through `assets/art/**/manifest.json`.
- Each release: bump `project.godot` + `export_presets.cfg` and add patch notes (`tests/test_build.gd` checks).
  Pixel-art patch notes are under 0.19.7; animated units and building sites under 0.19.8.

## Tests

- Full suite: `godot --headless --path . --script res://tests/run_tests.gd` (~12-17 min; run in the background).
  28 files. On 9b8cd34 all pass except `test_lockstep`, which is flaky ("nation N's order never arrived"): it
  also fails about 1 in 7 on the commit before the pixel art, so it is not from the art work.
- One file: copy `run_tests.gd` with `TESTS` set to that file. A script with a parse error never quits: use
  `timeout`. Compile check: a SceneTree script that `load()`s the changed scripts.
- `test_ui` prints "Drawing is only allowed inside _draw" errors from kept-layer items drawn outside a draw (harmless).

## Open items / ideas (older)

- Performance: at war, computer route planning (`path_avoid`) costs ~2 ms a step; ideas: units by province once
  per step, cache `stats_of` per step. Whole-map zoom: settlements, houses and units are separate textures.
- "Orders react late": DELAY 3 steps + ping; could lower DELAY or predict locally.
- The in-game codex: inventory PDF made (`tools/codex/`); decisions open.
- Merge `server` → `main` when happy. Try on the Droplet: Host online, Watch, lobby reopening, the 0.19.7 changes.
