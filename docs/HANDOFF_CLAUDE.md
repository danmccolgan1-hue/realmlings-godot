# Handoff for a new Claude conversation (2026-11-30, version 0.19.7)

Attach or paste this whole file at the start of a new conversation, or tell Claude: "Read docs/HANDOFF_CLAUDE.md
in my Realmlings folder and continue from there." Also read the repo's `CLAUDE.md`. If the GitHub copy is behind
(see State), work from the files on my PC, not a fresh clone.

**Latest conversation (2026-11-30, afternoon) did** (still 0.19.7, all behind `Game.RULES19`, tested in
`tests/test_v197b.gd`): Pillage, War Exhaustion, forced demands at 100 warscore, player-to-player province demands
asked, Army Power as √(damage × survivability), develop 60/120/180 s, Lumber Mill 75 wood + 25 gold, food to train
(10 Mason, 20 infantry/ranged, 40 cavalry/Ogre/Champion), a dig-cycle bar over diggers, Dig always in the
Wayfinder's Ctrl-right-click menu. See "Late 0.19.7 rules" below. Claude can now push to GitHub from its workspace
(the repo was attached with push access), so `server` on GitHub has everything.

**The conversation before (2026-11-29/30) did:** rally points (they had no button), the tutorial (the messages box ate its
Next button), an art list PDF for pixel art (`Realmlings_Art_List.pdf`, not in the repo; its script
`make_art_list.py` was sent to me), pixel-art advice (Retro Diffusion didn't work out for me; I may hire an artist
or buy a pack later; nothing decided), and the draw-once map (below). Pixel art is on hold for now.

## Where things are

- **Repo:** https://github.com/danmccolgan1-hue/realmlings-godot (public). Work branch: **`server`** (built on
  `quests`), not merged into `main` yet.
- **My PC (Windows, PowerShell):** `C:\Users\Woods\Documents\Realmlings\Realmlings-godot\realmlings-godot`.
  Claude can reach this folder through the desktop app's device bridge (list, read, write files; no shell).
- **State on 2026-11-30 (evening):** GitHub `server` has everything: the 0.19.7 work that sat uncommitted on my PC
  (one commit, "0.19.7: late-game speed, river freeze, rally points, tutorial, draw-once map, codex tools") and the
  late 0.19.7 rules on top. Claude pushes from its own workspace now (attach the repo with push access), and also
  writes the changed files into my folder. To line my PC's git up with GitHub (Godot closed):
  `git fetch; git reset --hard origin/server` (untracked files such as `docs/HANDOFF_CLAUDE-1.md` stay).
  Still 0.19.7: more hotfixes are expected; keep the version until I say a release is out. As far as Claude
  knows, 0.19.7 has not been exported or put on the Droplet yet.
- `.gitignore` now also ignores `*.x86_64` (the 235 MB server build once got into a commit and hung the push) and
  `*.patch`.
- **Godot:** 4.7.2, GDScript only. In Claude's Linux workspace: download
  `https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip`
  to `/home/claude/godot/`, then `--headless --path . --import` once (registers new class_names too).
- **Rules reference:** `reference/web-v106/` (the web game). `docs/RULES_SPEC.md` maps systems to files.

## How Claude gets changes to me (learned the hard way)

- Claude can clone the public repo read-only but **cannot push** (permission denied). Two ways that worked:
  1. Claude writes the changed files straight into my folder through the device bridge (best for small changes;
     match the files' CRLF line endings, and for `project.godot` / `export_presets.cfg` change only the version
     lines in *my* copies, since Godot rewrites those files with its own settings). Then I commit and push.
  2. A `git format-patch` file in my folder; I run `git am <file>`, then `git push`.
- Through the bridge Claude can only reach the connected folder (`C:\Users\Woods\Documents\Realmlings`); my
  saves in `%APPDATA%\Godot\app_userdata\Realmlings\` are out of reach: I copy a save into the project folder
  when Claude needs it. Claude stages my copy first and writes back with the file's mtime as a guard.
- **Close Godot before any git operation.** With Godot open it rewrites `project.godot` / `export_presets.cfg`
  and `git am` stops with "does not match index"; a stopped `git am` leaves `.git/rebase-apply` and every later
  `git am` fails with "previous rebase directory ... still exists". Fix: `git am --abort`, then
  `git checkout -- project.godot export_presets.cfg`, then apply again.
- My Linux Server export path is `./Realmlings.x86_64` (Godot's preset on my PC), not `build/server/`.
  `update_server.ps1` looks in `build\server` first: delete any stale `build\server\Realmlings.x86_64`.

## The server (DigitalOcean)

- Droplet: Ubuntu 24.04, 1 GiB, NYC, public IP **157.245.250.30**. SSH as `root` with my key.
- Firewall: TCP 22 and UDP **24565-24569** (needed for Host online with several servers).
- Service `realmlings` (port 24565) plus template `realmlings@.service` (`systemctl enable --now realmlings@24566`
  etc., saves in `saves-<port>`). A 1 GiB Droplet runs about 3. Host online only finds ports with a server running;
  check with `ssh root@157.245.250.30 "systemctl list-units 'realmlings*' --no-pager"`.
- Logs: `ssh root@157.245.250.30 "journalctl -u realmlings -n 50 --no-pager"`; the start line names the version.
- Full guide: `docs/SERVER.md`.

### Updating after a change

1. Code on the PC (commit/pull/apply as above, Godot closed). Reopen Godot: Project Settings → Application →
   Config → Version shows the version.
2. Project → Export: **Windows Desktop** and **Linux Server**, "Export With Debug" unticked for both.
3. `powershell -ExecutionPolicy Bypass -File tools\server\update_server.ps1 -Ip 157.245.250.30`
   (uploads, restarts every realmlings unit).
4. Send friends the new `Realmlings.exe`: the server turns away other versions. Bump the version for every
   release that changes rules or networking (two builds with one version number can join and desync).

## How multiplayer works (decisions I made)

- One server process = one game. The first player to join leads the lobby (map settings, password, kicks,
  "Allows Debug", loading a save). Each lobby gets a fresh random seed. A player may start alone.
- **Menu:** "Host locally" (a PC hosts) and "Host online" (`OnlinePorts` probes 24565-24569 with
  `{"t":"probe"}` → `probe_ok`, picks a random empty lobby of the same version, joins it with `fresh`; refused
  `NetSession.TAKEN` if someone got there first → next port; none: "No ports available. Try hosting locally."
  plus how many servers answered). The lobby shows the server address with a Copy button. Join/Watch/Set are buttons.
- **Observers ("Watch"):** `NetSession.watch`, `players[id].watch`; never lead, always ready, no nation
  (`MpSetup.playing` filters them). Lockstep seat 0 = observer: `Game.spectator`, view_seat HOST,
  `Game.LOCAL = 0`; between steps `Game.spy_view()` swaps `cur` for a whole-map copy (`spy_end` before steps;
  `to_save` always saves the real seat). Hud/TopBar `observer` mode, draggable/foldable `ObserverPanel`.
- **Ending:** no "End the game" button. A game with no player left (observers don't count) ends after 30 s (a
  dropped connection may come back); at once if the last player left from the menu (`leave()` sends "bye" and waits
  ~120 ms so it arrives). A last save is kept, the autosave deleted, and `MpServer.fresh_lobby()` reopens an empty
  lobby in the same process. A crash is restarted by systemd (exit 75 / failure), and its lobby offers the save.
- Loading screen (`LoadingScreen`) while a game is built: `Game.build_pct` from new_world/from_save; the server
  sends "building" (flushed before it generates).
- Debug (only when the lobby allows it): reveal and +2000 resources go to all humans.

## Game rules changed in 0.19.3-0.19.7

- **Starting positions** (`Game.spawn_first/spawn_block/spawn_pick`, flag `SPAWN19`, off in tests that compare
  with the web game): first capital a random suitable province on or next to the coast; every capital blocks
  `SPAWN_GAP` = 40 provinces (itself + 39 nearest, ties random); next nations random outside the blocks, players
  first. **Spawn near players** (lobby, 3+ computer nations): each player takes the free province nearest the first
  player's capital; computers avoid shortest routes between players. The Start position option is gone.
- **Map Settings:** Peninsulas, Coves, Trees, Lakes each have Min/Max (−/+) with words None/Few/Some/Normal/More/
  Lots; `Game.roll_map` draws the value from the seed in new_world (`<key>_min/_max`). Lakes 0-5, 2-3 provinces each
  (`RealmGen` opts.lakes; -1 = the web game's 1-3). Trees only Normal/More/Lots: More turns 20% of ruin borders into
  tree lines, Lots 20% of ruin and 20% of mountain borders (`RealmGen.tree_lines`, after uniques, never Death
  Mountain's; opts.tl). Saved in the map mode `map:shape:pens:coves:trees[:lakes[:tl]]`.
- **Random race** on the Nation page (`opts.random_race`, `StartScreen.resolved_nation()`): race, leader, nation
  name and emblem drawn at start (in a lobby: at Done); color kept.
- **Dungeon** in any multiplayer game (`Game.mp_game`, saved), even with one player.
- **Quests:** picking up a relic (into a Reliquary or a scout's bag) starts its quest, no Mage Tower needed
  (`quests.json` trigger.tower ignored). The pop-up shows the relic's icon (`Game.dialog_items`); the Quest Log shows
  `Quests.icon_slots` (green check: in a Reliquary; bag badge: carried).
- **Automatic Wayfinders:** Automated Scouting unlocks Auto Explore / Survey / Dig (`u.amode`, one at a time, off by
  default, order `set_auto_mode`; any other player order naming the Wayfinder switches it off, in `Game.apply`).
  `Game._auto_ring` searches outward ring by ring through provinces it may enter, random pick in the first ring
  with something to do; nothing found → look again after `AUTO_IDLE` (10 s). Computer nations scout their own way.
- **0.19.6 bug fix:** the battle strength bar wrote `b.shownF` into the battle every frame on players' screens →
  every player who saw a battle desynced and got the whole save resent every 5 s (the stutter in fights). The value
  now lives in `MapEffects.shown_f`. I checked the other views: nothing else writes game state.
- **0.19.7 (views only, "wars are broken"):** occupation itself worked, but the port never drew it. Now
  `MapEffects._occ_bars` draws the web game's Occupying/Liberating bar from `occ_prog` (war.js drawWar) and
  `MapEffects._occupied` hatches `occ` provinces in the occupier's color (lines cached per map in `_hatch`).
  `TopBar._refresh_wars` adds a panel per war under the Diplomacy button (flag, name, warscore, `DiplomacyWindow.ws_bar`;
  Proxy War: `exh_bar`), click opens Diplomacy on that nation (web: v96.js/v105.js renderDipWars).
  Picture: `-- --seed=ember --world=easy,easy --siege --play=70 --shot=x.png` (bar), `--play=130` (hatching).
- **0.19.7, second batch (my 15-point list):**
  - Rules: `Game.set_terrain` changes both `G.provs` (drawn) and `world.provinces` (rules) when a capital moves onto
    its home terrain (before, only the drawn copy changed: Hot Springs refused in a "swamp" capital); `from_save`
    restores both. `spawn_first` prefers home terrain: coast∩home, else home anywhere, else coast.
  - Dig sites need the seat's own survey (`Quests.dig_seen` = `surveyed.has(p)`; stars too); `uncover` tells every
    surveying nation; `dig_why` checks it. New order `dig_at` (Ctrl-right-click Dig) + `u.digAt`, `step_dig_at`;
    any other order clears `digAt` in `apply`. `Quests._active_for`: a relic dug up for a quest already under way
    gets a notice with the count.
  - `update_met`: a Wayfinder meeting a nation marks that nation's provinces beside him `known`.
  - Gangs: `seenAt` (province where seen); `MapView` keeps drawing a gang there while it stands still.
  - Multiplayer: `MpSetup.new_game/load_game` start paused (`paused_by` 0: anyone may start). Develop Province,
    Dismantle Fort and Destroy building go through `game.do` (new COMMANDS `dismantle_fort`, `destroy_extra`);
    the province panel's Develop called the rule directly, which desynced and was undone by the resync.
  - Views: tooltips 1.5 s (`project.godot` + `Hud.TIP_DELAY`); Dig cell green + DIGGING badge + bar to the next
    payday roll, Auto switches green when on (`Hud.ACTIVE_BG`, CommandCard `badge`); `DiplomacyWindow._unknown_row`;
    province panel race + flag button (opens Diplomacy on that nation); `MapView._retro_bar`; `Hud.unit_icon` falls
    back from `-dw` art to the one-weapon portrait and to the player's own race's footman; battle figures use their
    owner's race (`MapEffects`, was `Art.player_race` for everyone); Quest Log "Dig sites" list with Go to.
  - Pictures: `-- --seed=ember --leader=aarg --world=easy,easy,easy --v197=dipl|prov|dig --shot=x.png`.
  - `tests/test_server.gd` now checks that the game starts paused and that a non-host player can start it.

## Late 0.19.7 rules (2026-11-30 afternoon)

- **Pillage** (`Game.pillage_why/start_pillage/stop_pillage/step_pillage`, orders `start_pillage`/`stop_pillage`,
  `PILLAGE_TIME` 60 s, `u.pillage = {prov, t0}`): an army in an enemy province it occupies (`occ[p] == owner`, at
  war), standing still, out of battle, with buildings there. After a minute one building (drawn with `battle_rand`,
  extras sorted by slot) is removed and its `BUILD_DEFS` cost goes to the pillager. Moving, battle, lost
  occupation, peace or any other order naming the army (in `apply`) stops it. Card cell 4 (`Hud`, icon
  `icons/common/cmd_pillage.png`, drawn by Claude with PIL), map: `MapView._pillage_fx` (embers, smoke, loot, bar).
  Computer nations don't pillage.
- **War Exhaustion** (`w.wex` = {"<seat>": n, "told<seat>": true}; `start_war_exh`, `war_exh`, `has_war_exh`,
  `step_war_exh` each payday per seat, `WEX_MAX` 30, `WEX_COST` 5): starts when a human refuses a demand for
  provinces (computer: `answer_demand(false)`; player: refusing or ignoring the new `h_demand` request). Refusing a
  gold demand costs nothing. Shown in `TopBar._refresh_wars`. Not the old food "Army Exhaustion" (`exhaust`) nor the
  Proxy War exhaustion.
- **Demands:** `check_ai_demands` now runs for every seat (`each_seat`). At 100 warscore (`W("total")`) a computer
  imposes its terms (`ai_demand`); a player's `make_peace` with provinces against another player below 100 becomes
  an `h_demand` request (`_answer_player` accepts it with `agreed`).
- **Army Power shown:** `Game.power_of(armies)` (= count × `POWER_K` × √(atk·(1+crit) × hp/30 / ((1−red)(1−parry))),
  Footman = 65) and `nation_shown_power(o)` for the army pill, HUD, roster, observer panel and spies. `raw_strength`
  (battles, bosses, retreat losses, bandit waves, all computer plans) is unchanged on purpose.
- **Costs/times:** `Game.dev_time(lv)` / `DEV_TIMES`; `Races.apply` sets the Lumber Mill price; `add_train_food()` and
  `design_stats` add `cost.food` (`train_food(cav)`); the AI's Mason/Wayfinder training now checks `can_pay`.
- **Pictures:** `-- --seed=ember --world=easy,easy --v197b=pillage|menu --shot=x.png`.
- **Battles by distance** (2026-12-01; `form_battles_near`, the old per-province start is `form_battles_prov`,
  both followed by `fight_battles`): hostile armies within `BATTLE_RANGE` 120 (`BOSS_RANGE` 240 when either is a
  boss; `reach_of`) fight, moving or not, in one province or neighbours (`can_meet`: no standing wall between them;
  a mob only in its own province). Province (`battle_prov`): the standing army's, else the one whose nation holds
  where it stands, else the earlier `arrived`, else the lower id; the other army is moved into it (`_join_battle`).
  A friend within reach of a fighter joins; a third nation waits. Retreating/exiting armies are never caught.
  `meet_head_on` and the stop-at-the-border rule are off under RULES19; instead an army whose `final` province holds
  a hostile gets `u.engage` and `step_engage` walks it at the nearest one (cleared by `walk_hops`/`halt_unit`).
  Mobs (`bandit`) chase the nearest hostile army, Wayfinder or Mason in their province at full speed
  (`chase_target`, `walk_toward` clamps into the province, `u.chasing`). Wayfinders/Masons within reach of an
  enemy army or mob die (`near_foe`, `civ_killed`), stealth excepted; the old flee/corner rules still apply
  outside reach. The computer still plans per province. Test: `tests/test_near.gd`.
- Found while testing: a game and a copy loaded from its save can drift apart after a while (both with and without
  these rules, depending on which games ran before in the same process). Multiplayer is not affected (the server
  and every client run copies loaded from one save, and those stay alike), so compare loaded copies in tests.
- Not tried on the real Droplet yet: all of the above.

## Architecture rules Claude must keep

- Lockstep: STEP 0.05 s, DELAY 3 steps, checksum every 100 steps; a mismatch resyncs by sending the save (costly:
  watch `journalctl` for "fell out of step").
- Every rule deterministic: `DMath` (fdlibm port) for sin/cos/atan2/exp/pow in `scripts/sim/`; random draws from the
  game's own streams (`rng`, `battle_rand`, Mulberry32 from the seed), never `randf()` in rules.
- **Views never change state** (the 0.19.6 bug and the old Auto button were both this). Player actions go through
  `game.do()` → `apply()`; host-only commands in `Lockstep.HOST_ONLY`.
- Rules never branch on whether `on_dialog` is connected (server and observers have no UI).
- Per CLAUDE.md: sim never draws, comment ports with `# web: <file> <function>`, `data/*.json` only via
  `tools/export_data.py`.
- Each release: bump `project.godot` + `export_presets.cfg` (file/product version) and add patch notes in
  `scripts/ui/patch_notes.gd`; `tests/test_build.gd` checks they match.

## Tests

- Full suite: `godot --headless --path . --script res://tests/run_tests.gd` (~17 min; run in the background).
  27 files (test_v197b.gd added), all passed on 0.19.5. 0.19.6 was not tested, at my request. 0.19.7: all pass.
- Run a few files: a small SceneTree runner that sets the same static flags as `run_tests.gd`
  (`VARIANTS`, `RULES19`, `QUESTS`, `SPAWN19` all false) and calls `load("res://tests/<name>.gd").new().run()`.
- A SceneTree script with a parse error never quits: always use `timeout` and write output to a file.
- `test_lockstep` is occasionally flaky (real network on a timer); passes on rerun.
- `test_play` skips the web game's `*_auto.json` recordings (automatic Wayfinders differ now). I asked for no
  Wayfinder tests for now.
- Picture modes (render with `xvfb-run -a` and `--rendering-driver opengl3`): `-- --mpwatch --shot=x.png`,
  `-- --loading --at=2 --shot=x.png`, `-- --mpmenu --menu --shot=x.png`, `-- --newgame --mapsettings --menu
  --shot=x.png`, `-- --world=easy,easy --quests=log|newquest --shot=x.png`.

## Not yet tried on the real Droplet

- Host online (finding a free port), Watch in a lobby and mid-game, the server ending a game and reopening a lobby,
  other players' loading screens, the lobby address/Copy, Auto Dig, and battles after the 0.19.6 fix.

## Late-game speed and the river freeze (2026-11-29, 0.19.7)

- My 47-min video: ~5-6 frames a second. Cause: `MapTown.step` asked `_danger(p)` for every townsperson, each
  scanning every battle and unit (villagers x units: 1317 x 64 = 24 ms a frame, 60 ms with 157 units). Now
  `MapTown.danger_provs` once a frame (0.5 ms). Hud's selection check is by unit id (was selection x units).
- Found while measuring: `MapLayers._paint_rivers` could loop forever (dash step rounded to 0) and freeze the game.
  Then I asked for the moving highlights to go for now (rivers will be redone later): rivers are drawn plain, the
  layer is no longer animated and redraws only when the zoom changes a step (`MapLayers.river_zk` in `refresh`).
- After the fix, headless CPU on a 47-min save (3 Difficult + 3 Moderate computers): ~9 ms a frame (7 early);
  map `_draw` ~3 ms; sim ~3-4 ms. Draw calls 690 early -> 986 late (zoomed out 1391 -> 1723); ~19k canvas
  objects early and late. Next suspects if it is still slow on the PC: draw calls (houses and villagers as single
  sprites), the sim at war (`path_avoid`), and HUD rebuilds; also `MapLayers.refresh` builds a string of every
  explored/visible key each frame (`fog_key`).
- How it was measured: a late save made headless (6 computers, 47 min of game time, `Game.update` in a loop, then
  `save_text()`), then the game started with `-- --fps` and an `RL_LOAD=<save>` hook added to `main.gd` that loads
  it, unpauses and centers the camera; per-section timers in `map_view.gd` (`static var PT`). The hook is not in the
  repo (local only). Headless frame time = CPU cost; xvfb software rendering gives draw-call/object counts only.
- Not yet checked on a real GPU, nor on the video's own save: I still need to copy that autosave into the project
  folder for Claude.

## Rally points and the tutorial (2026-11-29, 0.19.7)

- **Rally points:** the rules were ported long ago (`Game.rally`, `rally_go`, `rally_arrivals`, `MapOrders.draw_rally`)
  but nothing could set one. Now cell 0 (Q) of every training card is Set rally point (`Hud._rally_cmd`; the units
  shift to the free cells, around the cell-3 extras of a Mage Tower / Thug Den). Pressing it sets
  `hud.aim = {spell: "rally", key}`; the next left click sends the new order `set_rally [key, prov, x, y]`
  (`Game._cmd_set_rally`: explored province only; within 70 of the building clears it). Right-click / Esc: "Rally
  point unchanged." The flag is drawn for Thug Den and Ogre Cave too. Test: `test_ui._rally`.
- **Tutorial "broken":** its rules were fine (test_tutorial passes even with the real game's flags on). The
  see-through `MessageLog` (bottom left, added in 0.19.x after the tutorial panel) lay over the panel's Back and
  Next buttons and took their clicks, so the first line could never be dismissed. `Hud._ready` now moves
  `tut_panel` above `msglog`. Test: `test_ui._tutorial_panel`. Played the whole tutorial to the end through real
  clicks on Next (xvfb).
- Headless clicks for checking views: `Input.parse_input_event` at `control.get_screen_transform() * (size / 2)`,
  scaled by `root.size / root.get_visible_rect().size` (the window is 1600x900 under xvfb, the canvas 1920x1080).
- The "Invalid polygon data, triangulation failed" errors from `MapTown._ell/_ellp` are old (tiny ovals when
  zoomed far out), harmless.

## The map draws once (2026-11-30, still 0.19.7)

- **Kept layers** (`MapLayers.Kept`, set up in `MapView._setup_kept`): roads (z -11), walls (-10), lair glow (-9,
  pulsed by fading the layer's `modulate`, never redrawn for it), landmarks (-8), plaques (1), names (2), set-piece
  tags (3). Each asks a cheap `key` every frame and redraws only when it changes; items go into `CHUNK` chunks so
  the renderer skips the ones off screen. Keys: roads `hash(roads.keys())`; walls `walls_ver` + hashes of
  `wall_hp`, `wall_crack`, `gate_own`, `occ`, owners, explored count, wall kinds (every 30 frames) + sight of
  damaged walls; landmarks `MapLandmarks.body_key`; names `MapLabels.names_key` (zoom in ~6% steps); plaques
  `plaques_key` (own provinces' income checked every 0.3 s). `MapLayers.owners_key` (who holds each settlement) is
  built once a frame and shared.
- MapView's road/wall helpers draw on `_c` (the map or a kept chunk); `MapLandmarks.target(ci)` and `MapLabels.ci`
  do the same. Every frame only `MapLandmarks.draw_live` (crater glow + smoke, oasis ripples, fireflies, rift
  stones, ruins' door light, glints, travelers) and the townsfolk.
- **Baked art:** `tools/art/bake_code_art.gd` (needs a renderer: `xvfb-run -a godot --path . --rendering-driver
  opengl3 --script res://tools/art/bake_code_art.gd`, then `--import`) draws `MapTown.bake_jobs` and
  `MapLandmarks.bake_jobs` into `assets/art/townsfolk/<race>/` (legs in 8 frames + standing; tunic, head, hair,
  hood drawn white and tinted at draw time) and `assets/art/landmarks/common/` (oasis, heart, 3 set pieces, ruins,
  treasure, dig, dig_star, chest, cart) with manifests. Townsfolk parts go into one runtime atlas with mirrored
  copies (`MapTown.folk_ready`; a negative draw width does not mirror reliably) and draw via
  `draw_texture_rect_region`, so they batch. Death Mountain stays procedural (shaped to its province), kept.
- Small losses, by choice: the lava's pulse (crater glow still pulses), the heart's glow pulse and its crown's bob,
  the oasis reeds' sway, the rift's glow pulse.
- **Fixed:** the wall health bar called `Game.wall_life`, which writes `wall_hp`/`wall_max` (a view changing state;
  could differ per player). Now `MapView._wall_hp_shown` reads only. Test: `test_ui._kept_layers`.
- Measured (xvfb, software rendering, `new_world("ember","havva",3 easy)`, everything revealed, 60 walls + 60 roads):
  map `_draw` 35 ms -> 1.5-2.3 ms; draw calls 9,000 -> 500 (capital zoom); keys about 0.45 ms a frame. Whole-map zoom
  still 7.5 ms / 3,900 draw calls: settlements, houses and units are separate textures (next: atlas them).
- Note: `Game.new_world` with the same seed gives a different game run to run (leader/map options drawn at random),
  so before/after pictures differ in armies and border bands; that is not from this change.

## The codex (2026-11-29)

- I want an in-game codex. First step done: `Realmlings_Codex.pdf` (37 pages, sent to me, not in the repo), an
  inventory of everything it could hold: resources, terrain and variants, the three races, 24 leaders (starts spelled
  out), units per race with stats, monsters and bosses, weapons/armor/shields/mounts, buildings per race, all
  technologies, schools and spells, 21 mechanics entries, 20 quests and 34 relics, and notes.
- Regenerate it (after balance changes): `godot --headless --path . --script res://tools/codex/codex_dump.gd --
  /tmp/codex_dump.json`, then `python3 tools/codex/make_codex.py . Realmlings_Codex.pdf /tmp/codex_dump.json`
  (reportlab; the game's fonts and icons). The dump makes one game per race (leaders Havva / Aarg / Sariel, whose
  starts add no Armory designs) so names, costs, stats and techs are each race's own (`Races.apply`, `Races.words`).
- Decisions open for the codex: the Woodlings keep the Realmling names Granary, Storehouse and Bank (intended?);
  monsters and bosses have map sprites but no portrait icons; relics are drawn from shapes; entries could unlock as
  the player meets things (met nations, explored provinces, researched techs are tracked already).

## Open items / ideas

- **Performance, measured 2026-11-27:** a single battle is cheap (80 v 80: +0.1-0.3 ms a step). Being at war costs
  more: 7 Difficult computers averaged 3.2 ms a step at peace, 5.0 ms at war (likely computer armies' route
  planning that avoids enemies, `path_avoid`, whose route search checks every unit). Ideas, not started:
  sort units by province once per step for everyone to use; cache soldier stats (`stats_of`) for one step only
  (stats of another *player* switch seats 2-3 times per lookup). I said no step-timer/profiler for now.
- "Orders react late": input delay is DELAY 3 steps (150 ms) plus ping. Could lower DELAY or show orders at once
  locally (prediction). Not started.
- Pixel art swap via `assets/art/**/manifest.json`; balance passes (project docs `claude/ai-*`).
- Merge `server` → `main` when happy.
- To try on the real Droplet with 0.19.7: multiplayer games starting paused (any player starts them), Develop
  Province / Dismantle Fort / Destroy building from the province panel (they now go through orders), Ctrl-right-click
  Dig, the war panels under Diplomacy, occupation bars, and the late-game frame rate.
