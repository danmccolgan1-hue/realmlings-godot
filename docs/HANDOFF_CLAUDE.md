# Handoff for a new Claude conversation (2026-11-28, version 0.19.7)

Paste this whole file at the start of a new conversation, or tell Claude: "Read docs/HANDOFF_CLAUDE.md in the
realmlings-godot repo (branch `server`) and continue from there." Also read the repo's `CLAUDE.md`.

## Where things are

- **Repo:** https://github.com/danmccolgan1-hue/realmlings-godot (public). Work branch: **`server`** (built on
  `quests`), not merged into `main` yet.
- **My PC (Windows, PowerShell):** `C:\Users\Woods\Documents\Realmlings\Realmlings-godot\realmlings-godot`.
  Claude can reach this folder through the desktop app's device bridge (list, read, write files; no shell).
- **State on 2026-11-28:** GitHub `server` = 0.19.5 (`25ab93b`). My PC has **0.19.6 and 0.19.7 written but not
  committed** (0.19.6: the battle-bar fix; 0.19.7: occupation bar/hatching and warscore panels). First thing:
  `git add -A; git commit -m "0.19.6 + 0.19.7: ..."; git push` (delete any leftover `*.patch` files first).
  More 0.19.7 hotfixes are expected: keep the version at 0.19.7 until I say a release is out.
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
  26 files, all passed on 0.19.5. 0.19.6 was not tested, at my request. 0.19.7: all 26 pass.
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
