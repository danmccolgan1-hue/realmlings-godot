# Handoff for a new Claude conversation (2026-12-13, version 0.48.0)

Attach or paste this whole file at the start of a new conversation, or tell Claude: "Read docs/HANDOFF_CLAUDE.md
in my Realmlings folder and continue from there." Also read the repo's `CLAUDE.md`.

**Where things stand:** the pixel-art game (0.36.1, not released yet) is on GitHub `server` (`548082e` + this
handoff commit). Since the pixel-art conversion (2026-12-02/03) the last conversation (2026-12-03 to 12-06) did:
animated units with weapons drawn in their fists, armor colors, full-size unit art, calmer 3x-finer ground, the
original fonts and banners again, Death Mountain redone, about thirty look/interface fixes, and before-and-after
pictures for social media. Details by topic below.

## 2027-01-02: 0.48.0 (neutral walls, fluttering banners, the Defeat picture in the pop-up)
- `Game.gate_ctl`: both sides empty: 0 (neutral, white flags, `gate_lets(0, anyone)` is true); one side held: that nation; both: the
  home province's holder, as before. Worked out from the land each time, nothing saved. A Wall of Flame (home -1) stays its caster's.
  `tests/test_v048_walls.gd`.
- Patch notes: everything about the campaign, its missions, briefings, dialog and the Scenario Editor is out of `PORT_NOTES`, all
  versions (Daniel's wish). Leave such changes out from now on; this file still lists them.
- "Update available" pop-up: `scripts/core/updates.gd` asks itch.io (`wharf/latest`, no key needed) for the newest build's `--userversion` when the
  main menu opens; newer than ours: `StartScreen.show_update`, Download opens the page in the browser, Close shuts it; once per start, over the main menu only. `data/update.json` holds the page
  and the channel. `tools/itch/upload_itch.ps1` uploads with butler (only such builds have a version; a Private page gives "invalid
  game"). `tests/test_v048_updates.gd`.
- `FlagBar.Cloth`: a notification banner's cloth rows shift by whole pixels, the bar still (`BAR`, `SWAY`).
- "Your realm has fallen" (`hud.gd`, no scenario, no victory condition) shows `ui/defeat.png`; a pop-up's picture with the meta
  "big" is drawn 420 x 360.

## 2027-01-01: 0.47.22 (garrisons under siege, briefing opening, the Dark Map)
- `Game.gar_besieged(p)`: no garrison refill (`gar_payday`, `gar_refill`) while an enemy army stands in the province.
- Briefing: `opening` ("picture" 2 s, "name" 2 s or a key, "up"), `_end_card` ("End of Briefing"), no speaker's name over the words.
- Quest `lostmap` is `quiet` (`Quests.quiet`): no pop-ups, not in the Quest Log; nine `lmap` ("Dark Map Piece") show the Orb's site.
- Raids (`Dungeons.special_peace`) take an `lmap` first. Demand "relics" (`Scenario.DEMANDS`, `ai_demand`, `ai_peace`); cause `raided`.
- The move X fades in 4 frames of 0.15 s (`MapOrders.MARK_FRAMES`, `MARK_FRAME_S`).

## 2027-01-01: 0.47.21 (Daniel's campaign art batch)
- `tools/art/campaign_art.py`: his Retro Diffusion pictures (`tools/art/campaign_src/<name>.png`, untouched) into the game's files and
  manifests; run it again after changing a source, then `--import`. It paints the radiating backgrounds of the 8 campaign portraits
  (`GLOW`, `backdrop`), colors the blank banner, and colors the forest path after each kind of tree (`retree`: wood, swamp, palms, mangrove).
- Map signs are `assets/art/marks/common/*.png` (`MapView._mark`, `MapOrders._mark`). Bar frames: `scripts/view/pix_bars.gd`
  (`PixBars.draw`: ends kept, middle stretched, channel filled). Ways: `MapEffects.draw_under` / `_bridge_art` pick the view by angle.
- `Duel.hit` stamps `par`, `rip`, `crt` on a soldier beside `blk` (views only: `MapEffects._pop_of`).
- Briefings: `assets/art/briefings/<scenario id in small letters>.png` is used when a briefing names no background; cut from his
  2000 x 2000 `Campaign Art/Campaign_<n>_background.png`. Blank button pictures get their word as a Label.
  No boxes behind the portraits (`_bare`), the objectives' half as wide; a narrator's line hides both portraits; otherwise both stand there, the speaker
  lit and the other dimmed (`_show_speaking`, `_other`).
- New speaker `king_martin` (for a later mission). One Defeat picture serves every race.
- Not made yet, on purpose (he may want them done another way): see the art tracker sheet.

## 2027-01-01: 0.47.20 (speakers, campaign artifacts, placed Reliquaries)
- Speakers who lead no nation: `LEADERS` entries with `"speaker": true` (`data/web/v105.json`); `Scenario.speakers()` lists them for
  messages and briefings, `leaders_of` leaves them out. Their portraits `icons/<race>/leader_<id>.png` (96x96) are stand-ins.
- Artifacts `locket`, `darkorb`, `council`: ITEMS in `quests.json` (the Orb is buried as the prize of the campaign quest `lostmap`, nine `lmap`) and ARTIFACTS (`game.gd`, `v95.json`).
  Picked up, `Quests.deposit` grants them (`grant_artifact(o, id, {})`, `has_art`): permanent, never in a Reliquary. `tech_mult`. The
  Orb: `Game.raise_dead` (a COMMAND; button on the capital's card), kinds "dead-<weapon>-<armor>" made from their name
  (`dead_design`), drawn as Ghouls, never retrofitted. `art_<id>.png` are stand-ins.
- Ways to get one: trigger effect `artifact` (player, what); `player.artifacts` [{id, after}] (Players tab; `after` as a mission's
  "Opens after", by any win ever: `Progress.won_with`), set in `_set_up`.
- A preset building "reliquary" may have `items`. It needs the Quests switch.

## 2027-01-01: 0.47.19 (war roles, Daniel's "Pac-Man" design)
- `scripts/sim/war_roles.gd` (`WarRoles`), called from `Ai.army_orders`: `update` shares out `a.warRole` (hunter, pincer, shadow,
  raider, cutter, wanderer, group) 1 s after a war begins; `N.warRole` = {kind: roles / group / human, foe, tgt} stays until the
  nation has no war left. One hunter and one pincer a side (`side_of`): when two sides merge the weaker steps down. Size = raw_strength.
- Not for a behavior with a posture or `together`; Help and Guard orders go first. Armies under 4 soldiers gather first; later ones
  get a part from 35% of the nation's largest. Two armies of one nation with parts never merge (two "group" ones do).
- A hunter attacks at 1.1 x what stands there, counting helpers within 3 provinces, and down to 0.77 x after 4 minutes (`PATIENCE`).
  Raiders with nothing left to take join it.
- `Ai.can_feed`: soldiers in training counted; at peace PEACE_FOOD (2) a payday left over, at war the stock lasts WAR_FOOD (600 s),
  never below WAR_LOSS (-30). `v104_dismiss`: under FOOD_LOW (500) stored and losing food, soldiers go home until it loses none.
- `Ai.war_partners` / `joint_power` / `declare_together`: allied computers count and declare together (not Easy, threatened, `solo`,
  at war elsewhere or in a truce); one that may not declare itself comes by `help_war`. Human allies aren't counted.
- `tests/test_ai.gd` still fails on the crowd / river recordings (the AI plays differently): to be recorded again (RECORD=1, takes over 4 min).

## 2026-12-30: 0.47.18 (after Daniel's full playthrough of Realm_3A)
- `step_war`: a human helper too occupies for the one it helps (`war_lead`), with its own message.
- `stay_off` (`Scenario.may_take`) now limits only what is taken in a peace (`connected_pick`), not where the armies go.
- Effect "mob": `looks` (slot; `a.looks` = nation id, drawn through `Art.worn_by`: colors and flag); soldiers of the same band
  spawned where it stands join it, so ranged ones stand behind (bandits_killed counts one gang).
- Behavior `together` ("", stack, near; `Scenario.TOGETHER`): `Ai.pack_of` / `_pack_think` / `_pack_step` / `_pack_places` /
  `pack_send`; the shared plan is `scn_run.packs` (saved). Only nations with the same setting, allied and all at war with the
  same enemy; an ally joins only wars declared ON its ally, so a lone attacker still comes alone unless triggers declare for both.
- `DiplomacyWindow._ally_wars`: an ally's exhaustion in Proxy Wars.
- `Scenario.start` draws the research offers again after bans and starting research; `war_wipe` scores for the side a helper helps
  (`war_lead`); `end_war0` ends the wars of those who `joined` one of the two against the other; `exhPer` 1 (was 2).

## 2026-12-30: 0.47.17 (Daniel's list after playing Realm_3A)
- `Game.full_war(foe)` turns a Proxy War into a war of its own (declareCost), `declare_war_with(foe, [allies])` does so at the
  declaration (boxes under Declare war). `war_lead(f, o)`: whom f fights o for; `war_shield` = `proxy_shield` also for helpers. A
  computer helper's occupation goes to the one it helps; `takeable` lets a winner take what a computer ally occupies.
- `note_lost` fills `dipl.lost`, which nothing wrote: exhaustion was always 0. `EXH_ARMY_MIN` 600 for a joiner without an army.
- Behaviors: `prefer` ("", cav, inf, rng or a design id; `Ai.favorite`: 3 in 4, saves up for it at war, builds a Stable by its
  Barracks), `stay_off` (`Scenario.may_take`; land it held before is in `scn_run.held`), posture `counter` (strikes enemies whose
  Army Power x 1.25 is below its own).
- Missions: no fort opinion, no big-ally fear, `placed` creatures give no loot or hides. Minimap pings (`ping_sources`), army
  colors. Gates' flags in the holder's color: Daniel's `.pxo` files through `tools/art/gate_flags.py` (`gate_*_flag.png`). Walls under attack: `Sound.wall_take`
  plays one of `bat_wall_1..18.mp3` (`tools/audio/synth_rubble.py <folder> game`) every 5 to 10 s, never one twice running.

## 2026-12-30: 0.47.16 (mission timers)
- Mission timers follow `g.t` (`scn_run.at`): single player steps once a frame, not every STEP, so nothing in `Scenario.step` may
  count by STEP. Tests must also try `step_fixed(1.0 / 60)`.

## 2026-12-29: 0.47.15 (storm, free a leader, play a sound: for Realm_3A's secret hard mode)
- Effects `storm` (player, what: terrain, type: all | land | units; capital spared), `free` (out of `scn_run.jail`; `imprison` now
  also locks up the leader of a nation that is gone), `sound` (`Sound.mission_sounds`, `play_mission`; "own:<file>" is
  scenarios/sounds/<file>). Winds `storm_howl`, `storm_shriek`, `storm_front` from `tools/audio/synth_storms.py`: Daniel picks one.
- Behavior `power_max` ("Army Power at most", 2026-12-30): `Ai.at_power_max` stops training soldiers and mages; nothing is disbanded.
- `tests/test_v04715.gd`.

## 2026-12-29: 0.47.14 (editor crash while typing)
- A focused text box gave its text only when its row was freed, to a row number that was by then another's or gone (since
  0.47.6). Now `_change`, `_undo` and `_redo` take it first (`_commit_text` in `_typed`), and rows check `_there`.
- A second quick click reached the old page while the new one was made: `_stale` pages take no clicks. A trigger's page is made
  only when its tab is looked at (`_make_page`).

## 2026-12-29: 0.47.13 (groups of causes, NOT, the Triggers List, research groups)
- A trigger's `groups` [{id, mode, not}]; causes stay one flat list, those with `g` count together as one (`Scenario.holds`,
  `_joined`); `not` on a cause or group; mode `nand`. One level only. Editor: `_when_rows`, `_in_group`, `_logic_words`.
- Cause `fired` (what: a trigger's id). New triggers never take an id a `fired` cause still names (`_free_tid`).
- "+ Add" lists: `QUICK` (15 of each) or what is ticked in the Triggers List (`_open_list`), kept in `user://editor_lists.json`.
- Research page: `Scenario.tech_groups(rc)` (TECH_THEMES; every technology but the school spells must be in one, the test
  checks), copy to one or all nations (`_r_copy`, `Scenario.tech_for`, TECH_TWINS).
- `tests/test_v04713.gd`.

## 2026-12-29: 0.47.12, second part (leaders taken prisoner, for Realm_3A)
- Behaviors: `lose` / `lose_more` (most provinces lost in one peace, more each time land was lost: `Scenario.loss_cap`,
  `scn_run.losses`; `demand_max(s, o, loser)`), `solo` (wars it declares don't draw in the defender's allies).
- Mission `truce` (minutes, Switches tab; `Game.truce_len()`). Trigger `every` (a repeating one fires again after N s while
  its causes hold). Effect `declare_war` has type all | alone.
- Causes `occupies` (player, prov), `war_over` (player, other), `jailed` (player), `prisoners` (n). Effect `imprison`: wars
  end, the nation goes dormant, its leader is in `scn_run.jail`. Annexed by Player 1 or an ally: jailed too
  (`leader_fell`); by anyone else: `scn_run.captives`, until that nation's leader falls.
- The mission's Dungeon (`Dungeons.mission`, `scn.dungeon` when the mission uses any of this): placed in Setup (Building) or
  by Spawn a building, never built or torn down by the player, no ransoms; the card shows 4 cells with portraits.
- `tests/test_v04712.gd`.

## 2026-12-28: 0.47.12 (trigger cause "developed")
- Cause "developed" {player, prov, cmp, n: level 0 to 3}: the player holds the province at that development level. Editor: "Has developed a province" (starts at the player's start province, at least 3). Tested in tests/test_v04711.gd.

## 2026-12-28: 0.47.11 (rally point, retreat and retrofit signs, pop-up layout)
- Behavior / effect "guard" is the RALLY POINT now (field name kept, missions use it): army_calls gives it only while the nation has no enemies and holds the province. Before, it held every army there at war too, whatever the posture.
- Game.school_open(): no school prompt when a scenario banned every school. Game.build_offered(type): build menus leave out buildings whose research is banned (until a trigger gives it).
- MapView._army: cmd_retreat / cmd_retrofit icon over the bars. HUD: no "develop" cell on the settlement card (the province panel has it).
- DialogBox: title wraps, centered; portrait always FACE (240); choices may have "color" (effect "ask": a_color.. from Scenario.BTN_COLORS; event "colors").
- Leaders without likes: "Unknown" (diplomacy). Codex kind "Feature": Armory. tests/test_v04711.gd.

## 2026-12-28: 0.47.10 (Striders cross rivers, monsters as groups, the editor's Armory tab)
- path_nbr: a Swampling WAYFINDER also takes tree_nbr(a, "river"). paths_mana(kind, close): 100 to open any way, 200 to seal a tunnel.
- Monsters: _line_figs gives each its battle figure (bosses still fight as their one picture); map_view hides the group's map picture while it is in a battle's lines, and MapView.pack_spots stands up to 10 on the map.
- Scenario "designs" [{id "dx-<race>-<n>", name, race, type, weapon, shield, off, armor, horse}] (Scenario.design normalises, soldiers_of lists, design_used). g.scn.designs: registered at start and by from_save, found by design_by_id, never in the player's own Armory. Editor: Armory tab = the game's ArmoryWindow with `editor` set, over a bare Game with all gear open (_arm_game); Setup's caster tool places Game.MAGE; a "school-..." among a computer's starting research sets its N.school.
- Editor preview: units' `born` is erased (computer armies were drawn at size 0 on the paused map).
- Trigger effect "timer": show "shown" | "hidden" (default), type also "stop" (stands still, hidden; causes still read it). Scenario.shown_timers -> TopBar._show_timers (left of the clock, gold on black; a countdown at 0 goes away). soldiers_of includes the race's ranged soldier ("rng-<race>").
- tests/test_v04710.gd.

## 2026-12-28: 0.47.9 (AI behaviors, locks, reserved plots, Arrange)
- Scenario field "behaviors" [{id, name, ai, dormant, prio {expand, economy, army, research}, max, want / avoid / guard, stances, war_at (threshold %), posture, attacks, demand, help}] (Scenario.behavior normalises; consts LEVELS, PRIOS, POSTURES). computers[i].behavior gives one at the start, effect "behavior" (player, what) later: it REPLACES everything the nation was told. ai.gd reads it through Scenario.prio / ai_say (_plan_priorities, _build_priorities, consider_war_at, war_goal, outpost_why, masons, fort_up, tech_payday, train). A nation without one plays as before.
- Effects "give_prov" (never a capital), "explore", "meet", "lock" (player, other, what: Scenario.ACTS or all, type prohibit | allow). Scenario.lock_why is asked by declare_why, war_join_why, make_peace (orders), dx_act, dip_request; ending an alliance and making peace hold both ways, and a held alliance doesn't end over a low opinion. Triggers themselves are never held. Cause "met" with other 0 = anyone.
- preset.reserved {prov: n}: plot_cap is n lower for everyone; only "spawn_building" builds there (g.reserved_plots). Unreserved spawning in a full province still does nothing.
- scenario_hud: messages no longer list quests; the objectives box is hidden when scn.kind == "campaign" (custom games keep it).
- Editor: AI tab, Setup "Reserve plot", Triggers window "Arrange" (one line each, drag and drop), up / down for causes and effects too, every refresh keeps its scroll place. Province pts are [x, y] pairs: draw them with _outline(P), NOT PackedVector2Array(P.pts) (gives zeros: the selected, explored, brush and shape highlights were invisible from 0.24.0 until this version).
- Ai.gar_strength(g, p, enemies): a garrison in raw_strength terms, counted in war_goal0, war_goal_v100 (raids) and danger_for (so routes go round forts too strong). Six Moderate wars: fights with a garrison the attacker was too weak for 45 -> 4 (tests/_gar.gd, not in git).
- Game.garrison_design asks Quests.gear_unlocked for armors and shields too (before, every garrison wore quest gear from the start).
- tests/run_tests.gd awaits run(), so a test may wait for frames. tests/test_v0479.gd.

## 2026-12-28: 0.47.8 (creatures and Ghouls in scenarios)
- preset.gangs entries may have "monster" (Scenario.MOBS: the three beasts of the wild and the four primal ones; never bosses) or "undead" (Ghouls: a gang's soldiers with the risen dead's skin, u.undead, Art.GHOUL). Scenario.place_mob makes them; effect "mob" (what: a MOBS kind, gang:<design>, ghoul:<design>; n, prov, item) spawns them. Setup tab: Creatures tool, Undead box on the Bandit Gang tool.
- computers[i].undead -> N.undead (saved with the nation): all its soldiers, garrisons too, drawn as Ghouls (Art.is_ghoul; not Mages or workers). Look only. Players tab. Only scenarios set it.
- MapEdit.remap_provs: gangs, dig sites, deposits and an effect's "to" follow the provinces' new numbers (they used to stay on the old ones after Sink / Merge).

## 2026-12-27: 0.47.7 (ways through closed borders, land along the coast)
- Effect "way" (player: whose doing, prov, to, type open | close): Scenario._way opens the closed border as Game.paths does (WAYS: river -> bridge, mountains / ruins -> tunnel, trees / palms -> forest), free and at once; cause "holds" (player owns prov). The Triggers window's province picker takes a key ("prov" or "to").
- MapEdit.raise_along(sc, segs) and coast_near: the Shape tab's "Raise by coast" (coast_pick, Finish land / Enter). Coast lists hold their borders either way round: MapEdit.coast_dir gives them as the province's outline runs.

## 2026-12-27: 0.47.6 (choices, scripted nations, branches)
- Scenario (scripts/sim/scenario.gd). Effect "ask" (what = the choice's name, answers a..d): scn_run.asking until answered (a loaded game asks again), order Game.scenario_choice -> Scenario.choose -> scn_run.choices[what] = "1".."4"; the dialog has no way out but an answer (DialogBox.must). Cause "choice".
- Orders to a computer nation live in N.orders (saved with it): dormant, attack {target: {type, n, third, since, used}}, demand, ally {target or 0 = everyone: always | neutral | enemy | never}, guard, help. Read them through Scenario.asleep / stance / peaceful / no_ally / told_enemy / demand_of / war_why / army_calls. A nation without orders plays exactly as before.
- Attacks (_step_attacks, each step): period (from the end of the last truce), power (nation_shown_power), target_war, with (third at war with the target). declare_war(a, b, true) = scripted: no cost, border or difficulty rule; w.scripted wars skip the 3-minute stall peace (WAR_TIMER's 20 minutes still end them). Nations with orders look for goals up to 60 provinces away (else 16).
- Demands: only at 100 warscore, also with ai_diplomacy off; gold = goldTerm (300), or the treasury term with advwar.
- Help: help_war() joins as a Proxy War when an enemy army stands in the helped nation's land; armies go there, then back to the guarded province. Their own land invaded: guarding stops.
- In a scenario no computer asks for an alliance (dip_request). Alliances made by a trigger (A.scripted) or between "always" friends don't end over a low opinion.
- Moments: Scenario.happened(kind, by, on, mood) -> run.events, seen by causes "declared", "flirt", "growl" for one step (n = only the n-th time). Causes "met", "power", "invaded" are states.
- Branches: scenario field "after" {mission, what, answer} (what "" = any win); Progress won[id].choices (latest win) and .ever (all answers won with); locked_why, next_mission, _before. header() has "after" and "asks".
- Editor: _commit_text() before Save / Test Play / Briefing Editor; assign_ai_leaders gives a scenario's picked leaders first (their start kit used to be a random leader's).
- CodexWindow links: trailing letters or 's join the link; singular() for plurals; links also work in messages without a speaker and in quest texts.
- tests/test_v0476.gd.

## 2026-12-27: 0.47.5
- mv_cavalry.mp3 = the first horse again (sfx_original's, from the web game; Daniel: Claude made it); rider_mv_* gone, so Riders' orders play mv_cavalry (they still answer with the Footmen's lines when selected).
- war_declare.mp3 = synth_sounds.py's horn, its first call's tone held, 4 s (JarredGibb's is gone). the Victory card (missions and custom games) plays victory_<race>.mp3: "Banners High" an octave lower in brass (realm; tools/audio/synth_sounds.py), drums (swamp) and harps (wood; both tools/audio/synth_race_victories.py, dry: Daniel found echo too electronic).

## 2026-12-27: 0.47.4 (sound sources)
- RULE (Daniel): new sounds must need no credit: his own recordings or made by code. tools/audio/synth_sounds.py <folder> makes them from arithmetic alone (numpy): the galloping horse (mv_cavalry.mp3, rider_mv_1..4.mp3, in the game), a war horn and five victory pieces.
- The old gallop (Freesound 645465, NonCommercial, itself from a YouTube video) is gone from the files, though still in the git history.
- sel_ogre / mv_ogre (sihil's grunts) removed: Ogres have Daniel's voice takes over the army march; with no takes they fall back to the soldiers' sounds.
- War horn (war_declare.mp3): JarredGibb on Freesound; the horns of his found are CC0 (no credit needed); Daniel to confirm which.
- Source not recorded: the web game's older effects (sfx_original and those not replaced since).

## 2026-12-27: 0.47.3
- RULE (Daniel): the middle version number goes up only with his explicit yes; ask when it seems due. Otherwise only the last number.
- Quests.gang_dropped: a Reliquary with room, else always a chest (never the army's bag). gang_gone (Game.remove_army): a `drop` carrier killed outside a battle leaves a chest too. An old save's army with a bag sets it down at the next payday. A chest without chest_at (by the province's middle) opens for any scouting unit standing in the province, whatever its slot; others keep CHEST_REACH.
- Reliquary slots: `items` stays the plain list; e.spots (9 ids or "") only remembers places: always read through Quests.layout(e). Orders move_relic [p, a, b], send_relic [p, slot, q]. Sending: Game.relic_sends (saved), Quests.step_sends, SEND_TIME 10, SEND_CD 60 (e.send_cd, on the sending Reliquary, from arrival); send_targets lists only own, unoccupied Reliquaries with an empty slot. The AI doesn't send. CommandCard: cells with drag / drop, on_drop, on_alt (right click); hud _relic_drop, _relic_menu.
- UiKit.outline_room(): margins for a RichTextLabel with outlined words (it clips at its edge): DialogBox, Briefing.
- Victory card: "Next Mission" (Progress.next_mission, main.next_mission) for a won campaign mission with one after it; else End Game, also in Test Play. Sound slot "victory" (assets/audio/sfx/victory.mp3): not there until Daniel picks from five.
- UiKit.back_arrow(f): the Back button of every menu page (StartScreen._sub_head puts it at the bottom left; show_screen keeps it last), and Diplomacy's province picking. The main page's gold profile arrow stays. The tutorial's Back / Next step through its lines: kept.
- _open_campaign(rc): the first mission not won: plays it at once; else the campaign's page.
- Tooltips: UiKit.tip_name(text) finds the name (its own first line, or before ": " / " · "), bold_tip draws it bold over Godot's tooltip label (tree.node_added, main.gd). Write new tooltips as "Name: explanation" or "Name\nexplanation".
- tests/test_v047.gd.

## 2026-12-27: 0.47.2
- RULE for every campaign page: locked missions aren't listed at all (no "???" button) until the one before is won (_fill_campaign).

## 2026-12-27: 0.47.1
- RULE for every campaign page, future ones too (Daniel): on top only the campaign's name in a box of the race's color, with a flag OUTSIDE the box on each side; mission buttons small, all as wide as the longest name shown, text left (_mission_btn); back arrow at the bottom left. _build_campaign(rc) does all of it for any race: a new campaign needs its CAMPAIGNS entry opened, a CAMPAIGN_FLAG, and "camp_<race>" in _build_all. The Campaign (races) page's arrow is at the bottom left too.
- _race_pick: only the picked race in its colors; the others beige with INK letters.

## 2026-12-27: 0.47.0
- Campaign pages (start_screen.gd): "campaign" = the three races' campaigns (CAMPAIGNS: race, words, name, open; Swampling and Woodling disabled), "camp_realm" = _build_campaign("realm") / _fill_campaign: the banner (CAMPAIGN_FLAG: blue, crown, #e8b830) and a button per mission with only its title. Missions = campaign scenarios whose player race is that race; the lock chain runs within the race. The first locked one shows as "???", later ones not at all; a won one always shows. No leader choice: play_scenario(path) uses the first leader ticked. _back_arrow. _fill_scenarios is the Challenges' only.
- RACE_BTN / _race_btn / _race_pick: race-colored pixel buttons ui_btn_realm|swamp|wood_* (tools/art/race_buttons.py recolors ui_btn_main_normal), also in the New Game: Nation race row (RACE_HI gone; _race_chip only for Random).
- Scenario.victory_sure(g): result is victory, or a fired trigger still has a Victory Card to come (no Defeat Card before it). ScenarioHud._process records the win then (win_kept), not only when the card shows; not in Test Play. Picture flags: --campaign, --campaign=realm.

## 2026-12-27: 0.46.5
- Trigger causes "bandits" (what gangs|monsters|any, cmp, n: bandit units on the map; new ones default at most 0), "bandits_killed" (what, prov, cmp, n: run.stats.bandit_kills[prov][gangs|monsters], counted by Scenario.bandit_died from Game.remove_army when a bandit army goes with no troops left), "carried" (player, what: Quests.carried, a scouting unit's bag). "item" stays Reliquary-only. Tests in test_triggers._bandit_causes.

## 2026-12-27: 0.46.4
- assets/audio/music/briefing.ogg (Daniel's pick D "Council of War"): tavern_harp + tavern_percussion from 60 s, pitched down 3 semitones (asetrate ×0.8409), harp lowpass 3 kHz, drums 700 Hz, a B/F#/B drone, echo, -20 LUFS, 150 s with the last 4 s crossfaded into the start; .ogg so it loops without the mp3 gap (_load_track loops Ogg too).

## 2026-12-27: 0.46.3
- Briefing: no auto-advance; any key (not Escape) / a click anywhere: finish the line, then the next; blinking prompt label. Enter no longer starts. Briefing.lead_of(sc): player.leader, else player.leaders[0] (scenarios store "leaders"; 0.46.0 read a "leader" field that isn't there, so the preview's left was empty). Narrator lines (speaker "") silent. The Briefing Editor adds a Sound node so Preview has sound.
- Sound.music_override (static): "briefing" while a Briefing is up → MUSIC_TRACKS.briefing = assets/audio/music/briefing.mp3 when present (not yet: Daniel picking from 4 options), no half volume for the pause.

## 2026-12-27: 0.46.2
- Codex links: CodexWindow.link_bbcode / link_plain / link_targets ([[Name]] or [[Name|label]] → [url=codex:Name] gold #ffd34a underlined), CodexWindow.follow(meta) → static opener (the HUD sets it to codex.open_to). open_to: search = name, exact name first, move_to_front. DialogBox speech words and Briefing lines/objectives use them (typing counts the plain text). Briefing opens its own CodexWindow over itself (the HUD's is beneath); the editor preview just names the entry.
- main.gd uses the briefing scripts by preload (BriefingScript / BriefingIntroScript), not class name: a pulled copy whose editor hadn't rescanned new class_names failed to parse (Daniel's errors). briefing_intro no longer names Briefing; scenario_editor loads briefing_editor.gd by path.

## 2026-12-27: 0.46.1
- Briefing: Exit button (art slot briefing_exit.png) and Escape → signal exited → main.to_main_menu(false) (keep=false: no autosave of the unbegun level). The last line stays up when done (no clearing).

## 2026-12-27: 0.46.0
- Mission briefings. scripts/ui/briefing.gd (Briefing): file res://scenarios/briefings/<scenario id>.json {id, title, bg, intro, mark [x,y], objectives, lines [{speaker, text}]}; export include_filter has scenarios/briefings/*.json. Layout by anchors: title, left portrait = the player's leader (game.leader, else sc.player.leader) all through, dimmed while another speaks; right portrait = the current speaker if not the player's leader (empty for the player's own lines and for a narrator, speaker ""); middle = name + words (bold, ScenarioHud.say_color: nation color in game, else LEADERS.say / race), LETTER_S 0.025, mumble talk_N every 3rd letter, HOLD_S 1.5 then the next line; objectives lower left (text, else the scenario's main quest titles); Replay / Start lower right (art slots assets/art/ui/briefing_start.png, briefing_replay.png (+ _hover, _pressed), briefing_frame.png; drawn stand-ins otherwise); Skip in Test Play. Space hurries, Enter starts; keys don't reach the game.
- scripts/ui/briefing_intro.gd (BriefingIntro): the "intro" picture revealed by a noise-edged radial shader from "mark" over REVEAL_S 6, then a pulsing marker, HOLD_S 2.5; click/key: reveal all, then go on.
- main.play_scenario → _brief(sc, test): game.paused while the intro/briefing shows (CanvasLayer 120).
- ScenarioHud.say_color(g, id, L) static (the old _say_color wraps it).
- Briefing Editor: scenes/briefing_editor.tscn + scripts/editor/briefing_editor.gd (BriefingEditor; excluded from exports like the scenario editor). Open with `-- --briefing`, or the Scenario Editor's "Briefing Editor" button (saves the scenario, kept state comes back with "Back to the Scenario Editor"). Picture flags: --briefing --preview --shot=.
- Scenario Editor Expand: panel_bg scaled 1.3, fills the screen, tab columns 1100 wide, solid background; a map tool or the Triggers window shrinks it. Flag --expand.
- tests/test_briefing.gd.

## 2026-12-26: 0.45.12
- Editor: trig_win (_open_triggers / _fill_trig_win / _trig_page): a TabContainer, a tab per trigger, causes and effects in two scrolling columns; trig_force picks the tab after a refill (new, copy, remove, pick). _set_tool hides it while tool == "pick". The side tab is a summary list (_trig_summary). Picture flags: --load=<scenario.json>, --triggers.

## 2026-12-26: 0.45.11
- talk_1..8.mp3 replaced with Daniel's pick "B1 flat up3": clean harmonic hum (115-135 Hz, nasal formant 240 Hz, 700 Hz lowpass, cosine in/out), 4th-order 220 Hz highpass, pitched up x1.65. Volume 0.18 (~-29 LUFS in play, below the -24 unit sounds).
- Mason / infantry / wayfinder voice takes re-cut from Daniel's edited Audacity projects (*.aup3, read with tools/art/aup3_to_wav.py; same cut as cut_voice_lines.py: -42 dB silences, 0.6 s gaps; wayfinder_mv min take 0.12 s).

## 2026-12-26: 0.45.10
- talk_blip removed (too high, Daniel). assets/audio/sfx/talk_1..8.mp3: synthesized syllables (sawtooth 135-160 Hz through vowel formants, 1.5 kHz lowpass, 70-90 ms), volume 0.3; DialogBox plays a random one every third letter, pitch m 0.92 / f 1.12 ±6%.

## 2026-12-26: 0.45.9
- assets/audio/sfx/talk_blip.mp3 (760 Hz sine, 45 ms; made by a script, swap freely). Sound.play/sfx take a pitch. DialogBox ticks every other new letter (not spaces/marks), pitch speech.pitch (scenario_hud: m 0.88, f 1.18) ±3%. LETTER_S 0.025.

## 2026-12-26: 0.45.8
- compute_fog: bandits (gangs, monsters) standing still in a province newly explored get seen/seenAt (shown on the map).
- Quests.place_caches (full-map games with QUESTS, not scenarios): round(20*n/199) min 3 digs {item "", reward {kind: 50|100|250}, cache true}, seed ":caches"; _dig_reward pops "A Cache Found" (on_dialog) for the digger's seat. Desert Forgotten Treasure removed (TREASURE_CHANCE unused). tests: test_quests counts relic digs apart and checks 20 caches; test_victory ignores caches.
- DialogBox typing: LETTER_S 0.05 per letter.

## 2026-12-26: 0.45.7
- scenario_hud._say_color: the speaker's nation color (player_info of the seat/nation whose leader is the speaker), else LEADERS.say, else SAY_COLOR by race. DialogBox: luminance < 0.22 → outline #f3ead2 instead of black.

## 2026-12-26: 0.45.6
- captain_anders say color red #e8413a.

## 2026-12-26: 0.45.5
- DialogBox: speech mode puts the leader portrait in `side` (left column, square, as wide as the text column is tall, 150-340), text 560 wide; outline_size 9 pure black. Wayfinders keep CARRY=1 (Daniel).

## 2026-12-26: 0.45.4
- map_layers._paint_clouds: on maps under 199 provinces the fade uses fit_zoom * sqrt(n/199), so the drifting clouds come at the zoom a 199-province map would show them.
- quest_log.gd: Scenario.shown_quests(g) listed as "Main quests" / "Side quests" (ids "scn:<id>"), page with the quest's text.
- DialogBox.ask(..., speech := {name, words, color, rest}): bold colored outlined words, typed per word (WORDS_PER_S 4.5, visible_characters at word ends); first click finishes, signal speaking(on) for a future talking portrait. scenario_hud._notify passes speech; color = LEADERS[id].say (Martins #5aa0ff, Anders #ff9f43) else SAY_COLOR by race. hud dialog_queue entries carry a 6th element.

## 2026-12-26: 0.45.3
- A gang a scenario placed (`a.placed`) is drawn as the soldiers chosen (Art.bandit_look skips the random-race
  gang look: Footmen stay Footmen).

## 2026-12-26: 0.45.2
- Gangs of other races' soldiers drew as black dots: `Art.bandit_look` takes the race from a d-sw- / d-wd- design.
- A beaten gang's relic with no Reliquary room goes in the winning army's bag (deposited when a Reliquary has room,
  counted as carried); `remove_army` hands a bag to another army there, else drops it in a chest.
- Editor tool "Gold deposit" (`preset.deposits`, `deposits_only`: none at random, and no deep-survey ones either).

## 2026-12-26: 0.45.1 (editor: research picker, Bandit Gangs, dig sites; the Bandits' Map)
- Setup tab: "Choose research…" opens a full-screen picker (`_open_research`): columns Government, Military, Magic
  (any school) and one per school; a click marks "Shut away" or "Researched at the start" (`r_mode`); each column has
  Shut all / All at start / Clear; one Undo per click (`_r_set`). (`_set_techs` / `_set_banned` are left unused.)
- Tools "Bandit Gang" (design × count, Drops: a relic) and "Dig site" (relic, gold / wood / food, research, seen from
  the start) -> `preset.gangs` / `preset.digs`; Erase clears them; markers on the editor map (red ring + count, X).
  Scenario._set_up spawns them (`spawn_bandit` then its troops; `a.drop`); a dig site's extras go in `reward`.
  A relic that is a quest's part-2 site (`Scenario.is_prize`) is `hidden` until `Quests.place_prize` shows it there.
  Any relic used this way brings its quest into `quest_pick` (the Quests switch must be on).
- Quests: `gang_dropped` (a gang with `drop` wiped out: Reliquary / chest; hooked in game.gd and duel.gd beside
  `beast_fell`), `_dig_reward`, `chance_by` (a dig site with no relic), rewards in gold / wood / food. quests.json:
  group "campaign" (never picked at random, not in the Codex): `banditmap` (3 × `bmap` -> the `bmap_hoard` site ->
  +1000 gold). tests/test_v044.gd `_bandit_map`.

## 2026-12-26: 0.45.0 (editor: shut research, campaign leaders, emblem color)
- Scenario `preset.banned` {player: [tech ids]} (editor Setup tab: "Research this player can never take", schools
  first: `school-<k>` shuts a branch). Scenario.start puts it in `g.scn.banned` by game player id; `Game.scn_banned`
  is checked by `tech_for` (the player) and by Ai's research and school picks.
- Campaign leaders in v105 LEADERS (`campaign: true`, start "none": the capital alone, no bonus): ensign_martin,
  captain_martin, captain_anders (realm, male). Never chosen at random, not on the New Game page, not in the Codex;
  a scenario allowing "any" leader leaves them out. Placeholder portraits (gray Cormac / Finn, manifest
  `placeholder: true`) until Daniel's art.
- Editor nation rows: "Emblem color" (Races.EMBLEM_COLORS; the nation's `secondary`). tests/test_v044.gd.

## 2026-12-25: 0.44.18
- Your Wayfinders / Striders / Scouts may be sent into a province with seen bandits or a boss (not through one:
  can_enter / boss_block keep q != tgt): bandit_flee now covers bosses, the province counts as explored (wf) and he
  runs back; a fleeing one of yours escapes a boss too (step_scouts). Death Mountain still shut. tests/test_v044.gd.

## 2026-12-25: 0.44.17
- Sound.kind_of: an army that is at least half Mages (Eliwen's starting Druid is an army holding one) is "mage", so
  it speaks with the Mage / Warlock / Druid lines, not the infantry's.

## 2026-12-25: 0.44.16
- Under a Champion's or Ogre's move voice: the army march (mv_army), not the gallop / grunt (Sound.move).

## 2026-12-25: 0.44.15
- flag_bar: the "spell ready" flags (Grave Robbing, Interdimensional Trading, Sacred Pyre) removed (per-caster
  cooldowns since 0.44.1). SPELL_FLAGS stays for the click handler only.

## 2026-12-25: 0.44.14
- Champion / Protector select takes 1-3 say "Milord", 4-6 "Milady" (pocketsphinx, checked by ear by Daniel's
  recording order); Sound.TAKE_SEX plays only those fitting the owner's leader (`sex_of`). Their move lines say
  neither, so all play.

## 2026-12-25: 0.44.13
- bat_blades.mp3 = Daniel's 4:42 battle recording (voice lines\Bat_blades.wav): the sound looped under a battle of
  yours on screen; −20 LUFS, its last 3 s crossfaded into its start, stereo; play starts at a random point. The old
  4 s clash is bat_wall.mp3, for blows on a wall.

## 2026-12-25: 0.44.12
- The sounds as they were at 0.44.4 kept in assets/audio/sfx_original (all 38). Sound.CLASSIC := true plays them
  again with their old volumes (CLASSIC_FILES) and no voice lines; war_alarm then = the old war_declare.

## 2026-12-25: 0.44.11
- Architect voice lines (3 move, 4 select). Realm Riders: move = one of four 1.6 s stretches of the galloping horse
  (rider_mv_1..4, no footsteps on top), select = the Footmen's takes (VOICE_ALIAS rider_sel -> infantry_sel).

## 2026-12-25: 0.44.10
- The magical note redone to Daniel's picks, "barely there" (LEVEL 0.055): Mage a soft sparkle swell, Warlock a
  bubbling swamp brew, Druid one airy flute note (voice_magic_note.py; re-run cut_voice_lines.py first).
- All sounds evened out: SFX_FILES volumes set from each file's loudness (ebur128) so in play stingers (war_, wn_,
  bat_win / lose, research, school) ≈ −21 LUFS, spells −22, unit / building sounds and the battle loop −24,
  clashes / falls / hammering −28; files too quiet for that were raised (bld_outpost +5.3 dB, mv_army, mv_cavalry,
  mv_wayfinder, bld_done). Voices VOICE_LEVEL 0.71 (≈ −22). A new file: measure it and set its volume the same way.

## 2026-12-25: 0.44.9
- A magical note under every Mage / Warlock / Druid take (tools/art/voice_magic_note.py, run after
  cut_voice_lines.py: four rising bell notes and a shimmer, Mage bright, Warlock low, Druid airy, at ~22%).

## 2026-12-25: 0.44.8
- Daniel's voice lines (Documents\Realmlings\voice lines, one WAV per unit and action, several takes each): cut
  at the silences into one MP3 per take (tools/art/cut_voice_lines.py: the takes found, padded, loudness evened)
  in assets/audio/voice_lines/<set>_<sel|mv>_<n>.mp3. Sound.VOICE_SETS picks the set by kind and race; `say()`
  plays a random take (never the same twice running) on `unit_voice` (a new line cuts the last). Selecting: the
  voice instead of sel_*; moving: the voice plus the footsteps at half volume. No lines (Architect, Rider): old.

## 2026-12-24: 0.44.7
- Ogres' own sounds (sihil ogre1.wav): mv_ogre = its 1st grunt (0–1.0 s), sel_ogre = its 3rd (3.17–4.01 s).
  Sound.kind_of: an army mostly of Ogres is "ogre" (before the cavalry check).

## 2026-12-24: 0.44.6
- mv_cavalry.mp3 = Daniel's galloping horse (sonically_sound, 1.5–3.1 s, loudness matched to the old one, fades).

## 2026-12-24: 0.44.5
- war_declare.mp3 = Daniel's war horn (jarredgibb, first 7.9 s, fade out, mono 44.1 kHz): plays when a war starts
  (you declare, are declared on, or a war you're in gains members). The old sound is war_alarm.mp3: pillaging,
  Fireball, being proclaimed an enemy. Battle sounds unchanged (Daniel kept the old bat_blades).

## 2026-12-24: 0.44.4
- `army_no_route(u, target)` replaces the catch-all "can only enter explored provinces, and needs an open route":
  the target unexplored / closed to you, else `_route_with()` searches again letting through gates, fog or closed
  borders one at a time to name the blocker; nothing helps → mountains, tree lines or water.

## 2026-12-24: 0.44.3
- menu_fire.png: the stray brown stroke right of the dwarf's shoulder (frame x 343–370, y 295–340, all 12 frames)
  replaced with menu_bg.png's dark background; embers kept. Allied gates checked: an army walks through an ally's
  capital wall (gate_lets / has_access since 0.44.0). Sound list: project doc claude/sound-effects.md.

## 2026-12-23: 0.44.2 (small list)
- peace_check "isolate": "They have no alliances" when the foe has none (grayed). Minimap toggle `ownerShade`
  (Settings.view): territory fill 0.42 instead of 0.05. Scenario / victory box (`scn_ui.box`) reparented to `scn_low`,
  just under the first window (armory), so windows cover it. Haunts drawn (map_effects: race tech_haunt icon + ring).
- Race picker: `_race_chip` (plain button on the race's color: realm blue, wood purple, swamp green, random gold).
- Upkeep: Champions 6 food, Ogres 5 (`OGRE_FOOD` +1 over the cav base), Riders 4; Hisola / Taal / Cerathon −1 each
  (`leader_upkeep_cut`).
- Army Manager joiners (`rallyArmy`): not selectable (`set_selection` filter) and not in the outliner until merged;
  `follow_arrivals` merges into an army that is battering a wall (moving but `sieging`).
- Codex: buildings with no blurb get one from their numbers (`_build_text`): Farm, Lumber Mill, Gold Mine.
- Risen Dead: `rz_` copies of body / hand sheets (tools/art/risen_skin.py: Realmlings forest green, Swamplings and
  Ogres blackish brown); WalkArt.draw(..., risen) uses them; Woodlings keep the darker mod.

## 2026-12-23: 0.44.1 (economic spells)
- Grave Robbing, Interdimensional Trading and the Sacred Pyre: cooldown per caster (`CD_PER_CASTER`, keys
  "graverob<id>" etc., flat 180 s, not divided by Mages in an army); several may cast at once. Grave Robbing's button
  always shows tech_graverob (the shovel) and keeps its name. AI: per-unit `resT` instead of the nation's spellT.
- Harvest: several casters at once; `harvest_gold()` = Farms × HARVEST_GOLD[lvl] (3/4/5) × casters, added in
  compute_income; the food bonus does not stack. AI: one caster's worth of gold. Daniel will buff other economy
  bonuses to make up for it.

## 2026-12-23: 0.44.0 (Daniel's 26-item list)
- Rivers: `map_layers.river_dry` — the ink edge is drawn only between the river's first and last real vertex
  (mouth extension into the sea / lake has no outline, no end cap); lakes: `merge_cells` merges a lake's cell
  polygons before the ink edge. Forest paths / tunnels: `setup()` closes their edges while `MapDecor.build` runs so a
  loaded game keeps the tree / rock line (bridges stay open).
- Mana cell: ui/glyph_mana.png, blue count, sweep = 1 − mana/cap. Forest Path 100 mana (`paths_mana`), its icon =
  the race's tech_forest.
- Enemy units' command cards no longer work (hud press owner check + `apply()` UNIT_FIRST_CMDS owner check).
- Walls: masons only on borders where one side is their own fort (`_my_fort`). Gates let allies through.
- Bridges may be built into unexplored provinces. Dungeon ransoms skip allies.
- restGo cleared when the army leaves / is healed / gets new orders (armies were pulled back to the barracks).
- Retreat lock 15 s with the new combat (`RETREAT_LOCK43`).
- Battles: a lunge only when the soldier really struck (`sd.at`), garrison soldiers drawn with their design's gear
  ("gar:<o>"), Risen Dead darker (gear.mod), auto-cast toggle `set_auto_spell` on the spell page, bear health bar.
- Siege: blows heard (`bat_blades`, ≤ 1 per 0.9 s per wall, `_siege_snd` not saved), hit/chips fx on the wall,
  figures lunge at it (`_siege_lunge`).
- Sacred Pyre spell drawn with buildings/swamp pyre_lv2.png. Retrofit menu refreshes each payday. Thug Den "has room"
  counts Thugs in training. Star-fell banner and Players box have an X. Shift-click in the outliner adds armies.
- "Paused" with no name no longer shows "Paused by ".

## 2026-12-23: 0.43.5
- Techs flanking (mil I, 100) and flanking2 (mil II, 150, req flanking), all races. `Duel.reach_of(g, o)` 1/2/3,
  `Duel.across(..., reach)` (nearest bucket first: ceil(d − 0.5)); melee only (shooters in the front keep 1).
  Icons: realm tech_flanking(2).png = cmd_rows.png with the red tabards blue / gold (Daniel).

## 2026-12-23: 0.43.4
- TopBar `codex_btn` under the Quest Log (140 × 54 like the others), `icons/common/ui_codex.png` (item_callum.png
  with its blue cover turned oxblood), opens `hud.codex.toggle()`.

## 2026-12-22: 0.43.3
- Take Shelter!: `Hud.press` handles "shelter" (only `_press_part` did: the unit card's button did nothing).
- Rock Armor in battle: three stones round each line figure of an army with `rock` (draw_battle); the line ring
  keeps only its stone bar. `Game.army_may_explore(q)` replaces the one-province-into-the-fog rule in can_enter.

## 2026-12-22: 0.43.2 (Daniel's fixes list)
- `go_to_barracks`: its waypoint is a slot one (slot −1), so the army stays (it walked to a slot and back).
- `retro_plan` / `retrofit_now` skip ranged kinds. `switch_why` / `Game.switch_fits`: a switch only with its
  soldiers. `Duel.step` forms the lines at once; the view draws no old melee under Duel. `_line_figs` skips
  monsters and bosses (they draw as themselves). Rock Armor in a battle circles the camp's line (`ac`).
- Reported, not changed: MP settings (profile switching on the multiplayer page / two copies on one computer
  share settings files); armies entering the fog (the 2026-12-06 one-province rule, and enemy land at war).

## 2026-12-22: 0.43.1 (battle health bars)
- `MapEffects._hp_bar` over each line figure (`hp` = soldier hp / mx from `a.sol` / `b.gar.sol`). Picture flag
  `--rounds=n` with `--battle --wide --inbattle` (how many rounds in).

## 2026-12-22: 0.43.0 (combat overhaul, Daniel's design: claude/combat-overhaul-sims-0430.md in the project)
- `scripts/sim/duel.gd` (class Duel) fights every battle: `Game.fight_battles` calls `Duel.step(g, b, now)` when
  `Duel.ON` (a static var; `Duel.use_rules(false)` gives the old pooled rules, still in game.gd, for a test).
  State: `a.sol` (soldiers {u, k, hp, mx, stun, bl, blr, blk}), `b.ln[camp key]` {f, b} soldier ids (front 12
  centred, back row 12 of shooters), `b.down[army id][kind]`, `b.gar` (a garrison fighting), `b.rnd`, `b.campOf`,
  `b.foes`. Camps: `Duel.camps` (camp 0 = lowest owner + friends, camp 1 = first foe + friends, others wait).
  `Duel.leave` turns soldiers back into `a.wounds` when an army leaves a battle; `Duel.recover` (50% +20 Rock
  Armor −20 enemy Curse −25 outnumbered 2:1) at the end; `Duel.abandon` on a retreat (no retreat losses).
- Blows: `Duel.hit` (BLOW_K 0.16 tuned to ~34 s for 12 v 12 Footmen); crit `Duel.crit_of` (stats keep the web
  values: axes 0.1, others 0; Duel adds the new 10%/15%); parry 20% sword/thrust (constant, stats keep 0.1);
  shield blocks `BLOCK` by `st.tier` (new `st.shield`, `st.tier`, `st.riposte`, `st.str` in design_stats);
  armor ×0.9; Charge! ×3 rounds 1, 11, 21… (`a.charge`); Set Pikes (`a.pikes`) counter ×3 before the charge;
  Ogre Crush! (`a.ocrush`) rounds 5, 10…; bosses `_boss_round` by id; Bleeding (Paladomis) per soldier.
- Switches: `Game.SWITCHES`, `switch_why`, `set_switch` (in COMMANDS); HUD army cells X (Charge! / Ogre Crush!),
  C (Set Pikes); computers switch in `Duel._ai_switches`.
- Techs added to data/web/tech.json (TECHS and TECH_BY_ID): garrisons (gov II, 200), charge (mil I, req stable,
  realm), setpikes (mil I, all), ogrecrush (mil I, req stable, swamp).
- Garrisons: `gar_max`, `gar_sync` (building fields gar, garM, garO, garPd), `gar_payday`, `gar_refill`,
  `garrison_design` / `garrison_stats` / `garrison_art`; occupation sets gar 0; `form_battles_near` starts a
  battle for an army at war standing in a fort/capital province with a garrison. HUD `_garrison_cmd` on cell 7 (F)
  of the fort's and capital's cards ("count" field drawn by CommandCard, sweep = refill).
- Prices `CAV_GOLD`, `CHAMP` 350, horses in equip.json; Swampfeet speed 1.4; boss health `Duel.adjust_stats`
  (game DSTATS only, equip.json keeps the web numbers). Healing: `heal_rate`, `near_barracks` (60),
  `go_to_barracks`, `a.restGo`; retrofits walk to the Barracks first.
- View: `MapEffects._line_figs` draws the lines from `b.ln`; `_side_marks` (shield over the defenders, sword over
  the attackers); battle bar by camp (with the garrison). Picture flags `--battle --wide --inbattle --play=60`,
  `--switches --selarmy`, `--switches --capital`.
- Traces re-recorded (play, siege, ai). test_triggers' kill count runs with the old rules (the 3 retreat unharmed
  under the new ones). test_v043.gd covers the rules. Scratch: tests/_duelsim.gd (A=d-sword:12 B=... runs= k=).

## 2026-12-22: 0.42.9 (WoW-style cooldown sweep on the command card)
- `CommandCard._cd_sweep`: a cell with `cd` (1 just used .. 0, null = ready) keeps its normal look; a dark wedge
  covers the icon from the sweep's edge clockwise round to 12 o'clock, with a bright edge line; a 0.35 s flash
  when it turns ready. Hotkey and mana cost drawn above it. The orange cooldown bar is gone.
- `Game.cd_frac(k, c)`, `cd_total(k, c)`, `cd_left_of(k, c)` (view only): per-caster keys (spyre, tportal, gelem,
  pfire = key + caster id, length / Mages in it). `cd` is set on spells, quest spells, surplus/raids and Fly.
  The spell tooltip's "Cooldown: n s" now reads the per-caster cooldown too (it read the bare key: never showed).
- Garrison refill (combat overhaul, not built yet) should pass `cd` the same way.
- Picture flag `--selmage --spellpage --cdclip=<dir> --shot=x.png`: films the spell sweeps (card corner, 150 frames).

## 2026-12-21: 0.42.8 (Woodling stone tower)

- `walls/wood/tower.png`: the common tower recoloured to the Woodling stone (Daniel: "for now"): each shade matched by
  brightness rank to the stone shades of his rotation sheet, the moss to his vine greens. `_px_wall` draws the race's
  tower when it has one (Woodling stone walls had none in 0.42.7).

## 2026-12-21: 0.42.7 (Daniel's Retro Diffusion batch: icons, walls, effects, victory art)

- Source: `Realmlings pixel art\\Retro Diffusion\\victory screens and touchups\\` (PNG and .pxo; a .pxo's visible layers
  merged). White backgrounds (Take Cover, All Clear) and Buy Food's translucent blue cleared (flood fill from the
  edges, then white areas below the bell tower).
- Icons: `icons/common/cmd_{shelter,allclear,buywood,buyfood,woodraid,foodraid}.png` (Hud `_surplus_cmd`: buy for
  Realm/Wood, raid for Swamplings), `icons/wood/cmd_riptide.png` (Riptide card), `icons/swamp/tech_rep_sword.png`
  (Axe Mastery) and `tech_rep_horsespeed.png` (Swift Ogres), `icons/realm/tech_advwar.png`,
  `tech_{woodsurplus,foodsurplus}.png` (realm: buy, swamp: raid), `ui/glyph_prov.png` (province limit). Staged for
  0.43.0 (in the manifests, nothing uses them yet): `icons/realm/tech_{charge,setpikes,garrisons}.png`,
  `icons/swamp/tech_ogrecrush.png`. Card art is 88 px; cells scale it.
- Victory: `ui/victory_<race>.png` (92 x 180), shown by `ScenarioHud._art` (the end pop-up of scenarios and victory
  conditions) for the player's race, 360 tall, nearest filter.
- Walls: `walls/wood/` and `walls/swamp/` (own manifests) from his 3 x 3 rotation sheets (80 x 84 cells): front =
  the straight-on cell, diag = the ~45 degree cell (mirrored to rise to the right). Woodling stone: Daniel's arch only
  at gates (`gate_stone_front/diag`, scale 2.9); plain segments built from his arch's stones (front: the left pillar
  + its mirror; diag: the face stones tiled over the opening along the slope 0.43); no towers for it; step 7.
  `MapView._px_wall/_px_gate(..., race)` use the holder's race folder, else common.
- Effects (`fx/common`): `riptide.png` (his 8 crash frames, 176 x 256) over the broken wall (`portal_fx` water);
  `rock_armor.png` (his 6 rocks) circling the army's whole ring (`_army_ring`, 8 stones, back ones darker), flying
  apart when it breaks; `missiles.png` (arrow, bolt, sling stone; 32 px cells, scale 2.7 = the soldiers' pixel size,
  Daniel: very small on purpose): `_missiles` from each ranged battle figure (DSTATS ranged; race picks the missile)
  in an arc to the enemy line every 1.6 s. `_boss_attack`: placeholder boss attacks every 2.2 s (dragons breathe
  fire/frost/gold from the mouth, Inferno fireshock, Skeleton King purple bolts, Scarabs a swarm, Sherman a
  shockwave stomp, Ursa/Serpent slashes) until Daniel draws boss attacks.
- Picture flags: `--fxranged`, `--fxrock` (with `--fx`), `--walls` / `--walls=stone` `--wallat=<n>` (walls round the
  capital, camera on the n-th).
- His `body mail - walk toward.png.pxo` copy in that folder is identical to the one in use (no change).
- Fallen soldiers (`_battle_fx`, Daniel: they lost their colours): drawn in their walk art with armour and nation
  colours, tipped about the feet (`rot` added to `Art.draw_frame`, `Art.draw_unit`, `WalkArt.draw`).

## 2026-12-20: 0.42.6 (Swampling soldier and Ogre loincloths)

- Daniel repainted the Swampling soldier and Ogre colour layers in `Weapon animation layers\\<unit>\\body - walk
  toward|away.png.pxo` (game size, one row of 8 frames, named layers). `WALK_LAYERS` in `nation_colors.py`: Swampling
  toward has a layer per armour (Staghide, Wyvern, Bone); Swampling away and both Ogre rows one layer for all sheets,
  kept only where the armour leaves the plain body showing (under the armour; same skin's `_staghide` sheet as the
  reference). Every pixel on a colour layer counts (his Ogre toward layer came out shaded, not magenta). These replace
  the older strips' masks for those walk sheets, so Swampling and Ogre eyes are no longer coloured (not on his new
  layers; offered to add them back). Frames found by column runs of the 'body' layer, aligned to the plain sheet.

## 2026-12-20: 0.42.5 (Mages, Warlock, mail: nation colours at full strength)

- Daniel: his layers' opacity only helped him see; every painted pixel is recoloured in full, over the art's
  shading (`read_pxo` takes opacity 1). New layers: all three Mages repainted (robes; Realmling hat) with their own
  `cast.png.pxo` (used instead of `follow`), the Swampling Warlock (`swamp/mage_a_anim_nc.png`), and the Realmling
  mail body in `Weapon animation layers\\realm_soldier\\body mail - walk toward|away.png.pxo` (`OWN_LAYER`, replaces the
  leather helmet mask on `body_chain`). Run: `nation_colors.py "<Unit animations>" "<Weapon animation layers>"`.
- Left as drawn: the Warlock's cast frame 3 has magenta and grey-brown patches in its base art, outside his layer
  (asked Daniel whether they are spell glow).

## 2026-12-20: 0.42.4 (villager walks, Mithril over the colour)

- **Villagers:** Daniel drew two new leg poses as layers on row 1 of `Realmlings pixel art\\Villagers\\<race>_villagers.png.pxo`
  (layers "Layer 1" (the old stride), "frame 3", "frame 2/4"). The walk is stride, 2/4, 3, 2/4, each pose taken from
  the column of the same number (the last column when the sheet has fewer; the Swamplings had 3, now 4). The other
  colour rows are exact recolours of row 1 (same pixels), so the new poses are copied to every row through row 1's
  colour map (8 Swampling shades not in row 1 take the nearest one). New `townsfolk/<race>/px_sheet.png`, manifest
  `frames` 4 and `w`. Scratch script: `/home/claude/work/villagers.py <race> <fw>` (not in the repo).
- **Mithril:** `nation_colors.py` `ARMOR_ON_TOP = {'wood_soldier'}`: on armours other than the plain body, colour only
  pixels the plain body has (Mithril keeps its own colour). Mail (Realmling chain) left as is: Daniel will colour it
  himself.

## 2026-12-20: 0.42.3 (Daniel's art: nation colours, flags)

- **Nation colours:** Daniel painted a magenta layer ("Nation Color", opacity 0.5 to 1) in his Pixelorama files
  `Realmlings pixel art\Unit animations\<body>\walk toward|away.png.pxo` (champion, ogre toward only, realm_mage,
  realm_soldier, rider, swamp_soldier, wood_mage, wood_soldier; not yet the swamp mage). `tools/art/nation_colors.py
  <Unit animations folder>` reads the .pxo files (zip, pxo v8: raw RGBA per cel) and writes, beside each sheet that
  uses a painted body, a colour sheet of the same layout: `assets/art/walk/<unit>/nc_<body>.png` (61 sheets with the
  older ones) and `assets/art/units/<race>/<kind>_anim_nc.png`. Pixels: grey (the art's own shading, its brightest
  tenth white) with the layer's opacity as alpha. Placement: walk frames found by pixel matching (exact; other
  armours share the offset); the Rider's walk is a newer, larger drawing: his helmet mask is scaled on, kept on the
  helmet's steel, from each horse's leather sheet for all three armours; the Mages' cast row follows the standing
  frame's painted part (`follow`). Re-run it when Daniel repaints (it overwrites).
- Drawing: `Art.draw_frame(..., mod)`; `WalkArt.draw(..., tint)` draws `nc_<body>` over each body layer (under
  weapons and shields); `Art.draw_unit` draws `Art.nc_tex(sp)` over older sheets; `Art.in_colors(game, gear, o)` sets
  `gear.tint` for nations only (not bandits or monsters): map units, army figures, battle figures, Armory preview
  (yours); `WalkArt.portrait(p, tint)` for unit buttons. Battle stills and old portraits are unchanged.
- **Flags:** Daniel's `Flags\A_shamrock_of_three_...-<n>.png.pxo` files: -13 claw, -15 shield, -11 tooth (a magenta
  layer over the white patches: the emblem colour key) and -5 spiral (base redrawn). Copied (layers merged) into
  `tools/art/flags_src/emblem_{claw,shield,tooth,spiral}.png`, then `tools/art/make_pixel_flags.py`.
- **New art folders on Daniel's PC** (`Realmlings pixel art\\`, each with a README): `Villagers` (the three races'
  townsfolk `px_sheet.png`, for a middle walking frame: columns are frames, rows colour variants; one row drawn is
  enough, the others can be recoloured from it), `Bosses and Elemental` (each boss's toward/away picture, the
  Elemental's walk strips and stills; attack/defend art goes there later), `Retro Diffusion` (for his new art).
- Not yet: the Swampling Mage's colour layer (Daniel will paint it; then re-run the tool).

## 2026-12-18: 0.42.2 (bug fix, Difficult AI gear)

- `Game.roll()`: `minf(rng.randf(), 0.99999994)`, a roll in [0, 1). Godot's `randf()` can return exactly 1.0, and
  `floor(randf() * size)` then read past a list's end (a bandit's `patrol_point` hit it in the overnight meta games,
  then errored every frame). `dev_rand`, `battle_rand` and `js_rand` all use it; the two sort-key uses of `randf` stay.
- Difficult computer (`ai.gd`): research weights in `tech_weight_v103` (forges 50, own weapon family 50, own armor
  line 40); `forge` in gov `priority_techs` once it has a Barracks; the Forge in the build list after the Barracks;
  two research wants in the mil tree (`draw_options`). New `Ai.retrofit` (from `payday`): an idle army at its own
  unoccupied province with a Barracks retrofits outdated soldiers (`retro_targets`: main family → `N.design.inf`,
  pole/blunt → `N.cdes`; not ranged, mages, cavalry, magic or bosses) when the new design has more atk or red. Paid
  from `N.stock` with `AI_RETRO_RESERVE` 400 gold kept (800 at war); `a.aiRetro` {prov, done, from, to, paid}, 2 s a
  soldier; moving, battle or another province cancels with a refund. Other difficulties unchanged.
- Measured (scratch `tests/_gear.gd`, 4 games of 6 Difficult nations, 60 min): Tier II+ weapons at 30 min 54% → 75%,
  average weapon tier at 60 min 2.21 → 2.29, mil techs 7.0 → 8.8, armor tier 1.25 → 1.42, soldiers 51 → 55.
- AI traces `tests/fixtures/ai/crowd.json` and `ember.json` re-recorded. Test in `test_v042.gd` (`_roll_and_retrofit`).

## 2026-12-17: 0.42.1 (bug fix)

- A boss in a battle drew a soldier figure: `Art.is_design` counted `b-` kinds as designs, so `design_art` gave the
  boss a Realmling's figure (since the web port, every boss). `MapEffects.fighters(armies)` leaves boss armies out of
  `battle_figures` (the boss fights as its own map picture); `is_design` excludes `b-`; `_battle_old_fig` takes a
  monster's or boss's own picture first. Picture flag `--fx --fxboss=<id>`. Test in `test_v042.gd` (`_boss_figures`).
- Combat overhaul (0.43.0) decisions and simulations: project doc `claude/combat-overhaul-sims-0430.md`; scratch
  simulator in `/home/claude/work/sim` (not in the repo), scratch GDScript preview on local branch `scratch-battle2`.

## 2026-12-17: 0.42.0 (Daniel's features, answers in the conversation)

- Bandits: `spawn_bandit` sets `a.race` (Mulberry32 "<seed>:gang:<n>", a third each); views only: `Art.bandit_look`
  draws a gang's d-sword as d-sw-axe / d-wd-sword in that race (map_view armies, map_effects battles).
- Army Manager: `purchase_order(draft, rally_p, army_id := -1, recur := false)`; `to_army(id)` (every order building
  has a route), `to_why(..., army_id)`; queue entries' rally `{army, name}` → `rally_go` sets `rallyArmy`;
  `follow_arrivals` (follow / merge / stop with `_stop_follow`); `set_order_recur`, `step_recur` (one recurring order,
  after the last is done, affordable, `order_food_after` > 0). ArmoryWindow: "Join an army" options, Recurring checkbox
  (new order and each order row).
- Advanced Warfare (`advwar`, mil T3 400): declare_why border rule, Dungeons raid takes all, peace kinds `treasury`,
  `isolate` (`dipl.isolated[o]` until the truce; `isolated_left`, checked in ally_why / player_ally_why /
  form_alliance). `cap_break` returns false (no war limit; the AI's own judgment unchanged).
- Roster: Select Capital, "x/y free Masons", sheltering rows; CountryWindow Explored x/y (land provinces).
- `woodsurplus` / `foodsurplus` (gov T2 60, req market; Swampling names Wood Raid / Food Raid in SW_TEXT):
  `surplus_deal`, `surplus_why`, `buy_surplus` (cd "surplus" 60 s); hud `_surplus_cmd` (Marketplace Q/W, Thug Den E/R).
- `gelem_left(o)`; MapView `_mana_bar(..., f_over, col)` draws the elemental's bar; `riptide_why` / `riptide`
  (lone elementals, cell F, aim "riptide").
- Shelter: `sheltered` (SAVE_FIELDS; out of `units`), `shelter_why`, `take_shelter`, `all_clear`,
  `release_sheltered(p, o, walk_home)`, `kill_sheltered` (occupation in step_war), released by transfer_prov
  (walk home) and dismantle_fort, removed in kill_nation / game_over. `unit_total` counts them. Icons
  cmd_shelter (the Fort Upgrades picture) and cmd_allclear (the gate).
- `fully_developed(o)` taken off the province count in tech_cost (Game and Ai).
- Sieges: step_war's `close` (standing armies within `SIEGE_NEAR` 150 of the province's `ic`); progress × 0.5
  without one. Army slots are 68-125 from `ic`, so only an army placed farther off is slowed.
- tests/test_v042.gd.

## 2026-12-17: 0.41.2

- hud part_commands: Barracks / Ogre Cave design pages (`train_page[qkey]`, 10 a page on cells 1-10); `tpage:-1` on
  cell 13, `tpage:1` on cell 14 (grayed at the ends). Training buildings' queue: one cell (12) with `plus` = units
  waiting; CommandCard draws "+N" in a sun badge top-right. The capital's card keeps 4 queue cells.
- `--bpages` picture flag (with `--barracks`).

## 2026-12-17: 0.41.1

- QuestLogWindow `_layout`: top-left at `hud.topbar.quest_btn`'s bottom-left (+8 px); the page beside it, same top.
- CommandCard: spell mana cost 20 px (15 px past 3 characters), outline 5, glyph 18 px.

## 2026-12-17: 0.41.0 (Daniel's UI list)

- DiplomacyWindow `_layout`: the directory always at x = 16; `_truce_lbls` / `_truce_text` tick the rows' "Truce m:ss".
- QuestLogWindow: list (`_row`) at the left, `det` window with the selected quest (`sel`, `_detail`), `_layout` like
  Diplomacy; the old fold-out (`folded`) is gone. `--questlog` picture flag.
- hud: walls/paths name the neighbour (`prov_name`); the province screen lists walls only; Forge xup on cell 3;
  den places [4..11, 3]; Barracks/Ogre Cave cell 11 `armymgr` (kinds on 1-10) → `armory.open(1)`; caster mana key
  (first free of 15, 14, 10, 9, 13, 3; best mana in `selection`); spell cells carry `mana` (`_mana_txt`), drawn by
  CommandCard `_cell_insides` (glyph_mana + blue text, black outline).
- Roster: lone casters' pill = mana (blue); armies with a caster "(mana x/y)".
- "Army Training Order" → "Army Manager" (Armory tab, top-bar tip); orders' toasts say "Army order N".
- Picture flags: `--dipltruce`, `--questlog`, `--selmage [--spellpage]`.
- tests/test_v041.gd.

## 2026-12-17: 0.40.1

- FlagBar: war / peace news (D.news without "text") gathered into at most one flag each, id
  `dxnews:<id>,<id>...`; dismiss / click dismiss every id. Multiplayer text news keep a flag each.
- hud part_commands: a training building's Tear down is always cell 15; its queue shows 3 (cells 12-14, "+N more"
  on the third). The capital's card keeps 4 and "+N more" in cell 15.
- Every building on a plot has Tear down (cell 15, or 15 on training cards); settlements have Dismantle fort.

## 2026-12-16: 0.40.0 (Daniel's quick fixes of 2026-12-16)

- Crops: `Ai.CROP_NAMES[crop][race]`, `crop_name(crop, race)` (web v104 names); Woodling Farm → Orchard
  (`Races.WD_WORDS`; hud/prov_panel `_fw()`); `Races.an_fix` after any vowel word ("an Architect").
- Messages: `retreat()` only tells you about your own armies; `bandit_flee` names the monster (`found` / name).
- `seen_if_known(a)` in spawn_bandit / spawn_monster: seen when any seat explored the province.
- Siege: step_war keeps `occ_prog` while the besiegers are near (paused), instead of erasing it when an enemy stood
  in the province before the battle started. `OCC_FORT_MUL` 1.3, `OCC_CAP_MUL` 1.5 (× occCapital 2 → 3).
- Walls: `repairs_at(p)` / `repair_cost(p)`; rewall jobs carry `fix` (edge indices) and restore full health.
- Tunnels drawn with `icons/<race>/tech_underworld.png` (MapEffects.draw_under); `path_why` has no province rule.
- `dev_why`: one development per nation. Tear down on training cards (cell 11 or 15); `destroy_extra` refunds the
  queue when the last building of that type there goes.
- `gate_lets(ctl, o)`: own nation or a truce (path_nbr0, siege_hold).
- Victory: scenario_hud `_show_vic` boss rows and "Ultimate Victory!"; status_text "Leading Nation: N" (max of
  everyone); `Quests.place_digs` puts 3 trmap sites on the boss armies' provinces.
- `conquered_capitals(o)` added to `fort_limit` (both Game and Ai; rep_closed uses the limit without it).
- `auto_mage_gear(id)` at the end of finish_tech.
- UI: build-on-plot menu remade every payday (`_plot_menu`, PickMenu meta "plot"); lone caster's shock on cell 7;
  Abandon Magic School red and last; FlagBar flags no longer swing.
- Art: site.png and `*_rise*.png` restored from `ab95b3f` (with their platforms; 165 files); icons
  `realm/tech_w_bastard.png` (= gear_weapon_sword), swamp `tech_horse_breeding` (gear_ogre_arabian),
  `tech_horse_training` (gear_ogre_friesian), `tech_rep_horsespeed` (the Ogre with the Swift Steeds dust),
  `tech_rep_armor` (gear_armor_dragon2). Walk sheets: 22 stray frames cleared (docs/WALK_ART_STRAYS.md).
- Already in 0.39.0 / 0.38.3 (Daniel's copy was older): battle figures in the walk art; starting buildings with no
  upkeep. Not made: a Swampling Axe Mastery icon (crossed axes): Daniel will draw it.
- Pictures: `--fx --fxmix` (your race's cavalry in the battle).
- tests/test_v040.gd.

## 2026-12-16: 0.39.0 (Daniel's bug list of 2026-12-16)

- `set_crush` added to `COMMANDS` (0.37.0 forgot it: the button did nothing); test_v037 now goes through `do()`.
- Wayfinders: entering a boss's province (`boss_in`) → `civ_killed` in step_unit; in step_scouts a fleeing Wayfinder
  isn't killed by a non-boss bandit or monster (`near_foe` killer cleared).
- Capitals: `spawn_pick` / `pick_ai_capital` take any free home-terrain province (they wanted 8); `home_ground(cap,
  rc)` for computer and human seats: the capital and its 3 closest provinces (by hops, then distance; never unique
  or guard provinces, lakes or claimed land) get `set_terrain`, plain variant and `BASE_YIELD`. Before: 16 of 56
  computer capitals off-terrain over 8 seeds (3 on thistle-hollow-32); after: 0.
- `path_why`: the caster's province may be owned, occupied (occ == ME) or unclaimed.
- `to_buildings` adds `stable:<p>` (Ogre Cave) for Swamplings; messages name the Ogre Cave.
- Occupation: `stop_training_at(p, o)` when occ is set in step_war (a seat's queues there cancelled and refunded
  through `cancel_training`; a computer's N.queue entries refunded by `Ai.unit_cost`); `train` / `train_why` refuse
  while occupied. Nothing in the history shows an earlier fix of this (Daniel remembered one).
- Walls: `wall_look(o)` ("spiky" / "stone" / "wood") and `wall_word(o)` for the wall under construction (map_view)
  and the messages; `wall_kind()` kept for WALL_HP.
- Art: shockwave.png repacked into 6 frames of 304 × 128, each ring centered on its dark rim (the old 256-wide grid
  cut 4 rings in half); MapEffects.SHOCK_K keeps the drawn size. menu_fire.png: the Mason's elbow (x 326–352,
  y 296–350) frozen to frame 1, brightness following his torso's. Battle figures draw through `Art.draw_unit` with
  `Art.unit_gear` (WalkArt) when the kind has a walk; `_battle_old_fig` for the rest; a 5 px lunge per blow.
- Not reproduced: "10+ Warlocks" (5 × 45-minute all-Swampling games: never over the cap; every soldier kind resolves
  to its own art). Crop names per race were lost in the port (web v104 CROP_NAMES): suggestions given, not changed.
- tests/test_v039.gd.

## 2026-12-16: 0.38.3 (Daniel: no hungry starts; starting buildings free)

- game.gd `START_FARMS` (paladomis 2, cormac 2, marl 1, zariel 1, alathandrious 1) added in `apply_leader_start`
  after `apply_leader_start0`, then `free_start_buildings(o)` sets `freeFor` on every capital extra with born −10
  (the existing v106 no-upkeep rule; the AI's upkeep honors it too). Victory.after_quests marks the Crowns / Treasure
  Hunt Reliquary `freeFor` (it has no upkeep today anyway). Starting income per payday after: Paladomis +6/+8/+3,
  Cormac +6/+8/+5, Marl +8/+7/+3, Zariel +6/+8/+3, Alathandrious +6/+8/+4; every Mage Tower / Forge leader +3 wood.
  Test in test_v037.

## 2026-12-16: 0.38.2 (Daniel: the Bone Regalia still off)

- **Reminder for Daniel (he asked, 2026-12-16):** when the current big tasks are done, walk him through fixing the
  Woodling Bone Regalia picture by hand in his own pixel art (the source is off-center the same way), so a re-export
  doesn't undo 0.38.2.

- gear_armor_mithril5.png moved 5 px more (12 in all; armor now x 12–92, its weight centered at 48.2): the art is
  asymmetric (the right pauldron wider), so center such icons by the body's centerline / pixel weight, not the bbox.

## 2026-12-16: 0.38.1 (Daniel: the Bone Regalia picture off-center)

- assets/art/icons/common/gear_armor_mithril5.png moved 7 px right (its armor sat at x 0–81 of 96; now 7–88). The
  other Tier V armor icons were already centered.

## 2026-12-16: 0.38.0 (Daniel: War Exhaustion by occupied land; gold tiles for the legendary armors)

- War Exhaustion (game.gd): `WEX_MAX` 10, `WEX_VAL` [1, 5, 10] (outpost, fort, capital); `wex_occupied(w, o)` sums o's
  provinces occupied by the war's foe; `wex_cost(w, o)` = round(level × occupied ÷ 3) of each resource a payday;
  `step_war_exh` drops it when the foe's warscore is ≤ 0. `start_war_exh` refuses when the demander is a player, and
  `_answer_player` no longer starts it (the h_demand text no longer mentions it). `WEX_COST` is gone. Top-bar chip
  and tooltip show the new cost. test_v197b updated for the new numbers (Claude wrote it in 0.19.7).
- Armory: `_legendary(k)` (Tier V "<family>5" quest armors) → 82 × 80 tile, gold frame `LEGEND`, pale gold, two-line
  name in `LEGEND_INK` (`_two_lines`: after "'s ", else the last space), icon 36. Picture: `--legendgear --armory`.

## 2026-12-13: 0.37.2 (Daniel: a green check mark in Barter)

- BarterWindow._card: the check is `assets/art/ui/glyph_check_green.png` (glyph_check with its gold pixels shifted to
  green, same pixel art), drawn without smoothing in the card's top right, z_index 1.

## 2026-12-13: 0.37.1 (Daniel: the builder's word by race)

- `Game.mason_word(o)`: `Races.words("Mason", race)`: Wright (Swamplings), Architect (Woodlings), Mason. Used by
  `outpost_btn_why` (No free …, A … is already on it), the road / wall / bridge "must stand next door" checks, the
  plot menu, prov_panel ("… on the way", `_mason()`), hud `_mason()` and the free-plot flag's tip. (0.37.0 had used
  the unit's name, which for Swamplings is "Swampwright".)
- Barter: a picked card's check mark is anchored inside the card's top right (z_index 1); it was at x = CELL − 22 and the
  next card drew over it.

## 2026-12-13: 0.37.0 (Daniel's list: Crushing Blows, Diplomacy directory, barter provinces, barriers, fixes)

- Crushing Blows (game.gd `crushing`, `crush_why`, `set_crush`; HUD army cell 11, icon icons/wood/tech_twohand.png):
  an army flag `a.crush` (Woodling armies). On: Champions always, Protectors with tech `twohand` (renamed Crushing
  Blows in tech.json / wood.json) use two_mul. Designs' old `two` still counts (computer nations' designs, old saves),
  so the AI is unchanged. Armory grip rows removed. Paladomis (human): a plain "Protector" design and the start army
  with crush on; his bleeding uses `crushing`. Split armies keep the flag.
- Allies: `ally_why` (ME branch) no longer checks the other side's ally count; between two nations the one-ally rule
  holds only when neither is human; `player_ally_why` has no limit.
- Diplomacy (diplomacy_window.gd): `sel` (the chosen nation) replaces `open_set`; `_row` (arrow, flag, portrait, name,
  opinion number, relation icon dx_war / dx_enemy / dx_ally), `_detail_ai` / `_detail_player` in a second window
  `det` (DET_W 700) right of the directory (DIR_W 560); `_layout` puts the directory at the left when `det` is shown.
- Barter provinces: extra `gv` / `wv` (-1 none) in Quests.trade_clean / trade_any / trade_why / trade_do / trade_text;
  rules in game.gd `barter_prov_why` (own, not capital, not occupied, borders the other) and `barter_provs`. The
  screen has an OptionButton per side; coins icon (res_gold) in its title and on Diplomacy's Barter button.
- Techs `magicforts` (gov III, 400) and `magictowers` (mag III, 400, school "*"; race names in WD_TEXT / SW_TEXT):
  `barrier_why(p, by)` in `rift_why`. A capital counts as a fort. Icons tech_magicforts / tech_magictowers in each race
  folder (a magic dome over the fort / tower art; script in the 0.37.0 conversation).
- Research: `ALWAYS_OFFER` (["market"]) is made sticky in draw_options; Woodlings get `a-ornate1` in
  apply_leader_start. Interdimensional Trading: `KEEP_NAME`, `spell_icon_tech`. Champion Weaponsmithing icon:
  wood/tech_horse_breeding.png = Wrathful Spear under the Ancient Hammer; Ornate Weaponsmithing: the Oblivion Blade.
- Menu: version line without the seed text; `FADE_IN` 1.5 s black on a real start-up; menu_fire.png rebuilt so the
  flame body is frame 1's in every frame (the sparks above still move); menu_lava_glow.png added (BLEND_MODE_ADD,
  pulsing, MenuBackdrop.lava); Multiplayer: `_mp_profile_pick` (OptionButton + New Profile) replaces the name box,
  the lobby shows "Playing as".
- Fixes: `wayfinder_no_route` (the real blocker); plot menu and other HUD strings use the race's Mason name
  (`_mason()`); fully upgraded `_xup_cmd` returns {} (empty cell); prov_panel's key no longer holds the develop
  seconds (`_dev_tick` moves the bar); "Heavy Infantry" and "New Champion design" in the Armory.
- Pictures: `--leader=paladomis --selarmy` (the army card), `--joinwar --dipl` (Diplomacy), `--menu --mpmenu`.

## 2026-12-13: 0.36.1 (Daniel's upscaled loading screens)

- `assets/art/loading/{realm,swamp,wood}.png`: Daniel's "<Race> Loading Screen_1280x720.png" (really 1792 × 1008,
  and JPEG data under a .png name, which Godot can't import: saved as real PNGs). Imported with mipmaps; the
  loading screen's picture is filtered smoothly (LINEAR_WITH_MIPMAPS, was NEAREST for the 480 × 270 pixel art at 4×).
  Picture: `--menu --newgame --loadart=<race> --shot=`.

## 2026-12-13: 0.36.0 (Daniel's list after a play test)

- Profiles (`scripts/core/profiles.gd`): no Default. With no profile, `current()` is "" and `has()` false;
  `path()` points into `STAGING` (user://profile_new/), where the main menu's settings (and, on a first launch, the
  files from before profiles) wait. `create(name, adopt=true)` moves them into the first profile. `delete` takes the
  one in use too (then another, or none: settings reload). Existing profiles (a "Default" made by older versions)
  stay as ordinary profiles. tests/test_v021.gd rewritten to these rules (it expected Default).
- StartScreen: Single Player / Multiplayer go through `_need_profile` (the New Profile window first when there is
  none); the Profiles page is an ItemList with Select, Delete (red, asked in a window: `_prof_delete_ask`) and New
  Profile (`_new_profile`: a window with a box, Cancel, Create; made, it is used and the menu goes back to the main
  page, or on to the page that asked). `_open_modal` / `_close_modal`: a UiKit.window over the dimmed menu.
  Multiplayer's name is the profile's (`_mp_name_box`, not editable; joining a listed game too). Renaming a profile
  is no longer offered (Profiles.rename still exists). The main page: "A game by Daniel McColgan" over the version
  line, lower down. Pictures: `--menu --newprofile`, `--menu --delprofile`.
- Train buttons (and the queue and the Codex: `Hud.unit_icon`): a design's picture from its hand-drawn walk
  (`WalkArt.portrait`: the standing pose walking toward you, every layer, cut square, at most 128 px, made once per
  set of layers). `--armorlooks --barracks` for a picture (a Barracks, and for Realmlings a Knight design and an army
  of Riders and footmen).
- Riders: armies drew every cavalry figure at 0.85; `MapView._army_mul` keeps Realmling cavalry (the Riders) at 1.0.
- Colour/Armour -> Color/Armor in scripts, data and docs (the web reference code and the art tools keep theirs).

## 2026-12-13: 0.35.2 (Daniel: an error on Start Game)

- `main.status` was the menu's status line taken once at start-up; the menu's pages are made again when the profile
  changes (StartScreen._rebuild_all, since 0.21.0), so Start Game wrote into a freed Label ("Invalid assignment of
  property or key 'text' ... previously freed", main.gd start_from_menu). `status` is now a property that reads
  `menu.status` each time.
- Checks: `--soakmenu=S` presses Start Game on the menu's custom game and plays unpaused S real seconds, then quits
  (`--rebuild` first makes the menu's pages again, as a profile change does: it showed the error before the fix);
  `--soak=S --shot=...` plays a started game S seconds.

## 2026-12-13: 0.35.1 (the test runner catches tests that stop on a script error)

- A test's `run() -> Array` that stopped on a script error handed back an empty Array, which the runner took for a
  pass. `tests/run_tests.gd` now adds a `Logger` (`ErrorCount`) and fails any test during which a script error was
  logged (checked: a test that crashes part way now fails; the whole suite still passes, so none was hiding one).
- Daniel's `game ready` folder got the corrected Swampling axe sheets and manifest (0.34.1's fix), so a later import
  from it won't bring the swap back.

## 2026-12-13: 0.35.0 (Daniel's new pictures)

- Woodling outpost (`settlements/wood/outpost.png`): from Daniel's `Woodling outpost.png.pxo` (his `.png` had not
  been re-exported); anchor moved to the new ground tile (187.8, 280.7), same scale.
- Fireshock (`fx/common/fireshock.png`, 10 frames of 128: 6 fireball growing, a burst, 3 smoke; cut from his JPEG,
  the painted checkerboard removed). `spell_fx` entries carry `o` (the caster); `MapEffects._fireshock` draws a
  Swampling's Shockwave as the fireball flying in an arc, the burst and the smoke (others keep the Shockwave rings).
  `--fx --fireshock=0..1` for pictures.
- `icons/common/gold_deposit.png` (64 px, its manifest entry) in place of the drawn nugget on a province's plaque;
  `--deposit` for pictures. `ui/glyph_mana.png`: the blue star (top bar and elsewhere). `icons/common/item_coin.png`:
  the Coins of the Fallen Masters; the old picture (a red ring) is `item_treasure.png`, the Treasure Hunt's
  treasure's icon (data/quests.json `treasure.icon`).
- The Oasis and the Heart keep their pictures (Daniel tried V2 pictures with the outpost's spot drawn in, then chose
  not to use them) and are drawn smaller: `Game.UQ_SIZE` 0.85 on `uq_rect`'s size.
- Codex: Outpost, Fort, Capital (your race's pictures), Mana, Hidden Gold Deposit, Fireshock (a frame of the strip:
  `CodexWindow._fx_frame`).

## 2026-12-13: 0.34.1 (Daniel: the Swampling war axe was drawn)

- Swampling walking toward: Daniel's `body - walk toward_battleaxe.png.pxo` is the war axe (double head, as the
  walking-away war axe and `assets/art/weapons/waraxe.png`) and `body - walk toward_battle.png.pxo` the battle axe
  (single blade); the converter had used the first for the battle axe and skipped the second. `w_waraxe`,
  `w_waraxe_off`, `w_waraxe_off_back` got the converter's toward rows from the battle axe's sheets; the battle axe's
  toward rows were made from `toward_battle` the way the converter places frames (each 184 px frame 18 px left and
  1 px down in its 210 × 180 cell; checked by remaking the converter's three sheets pixel for pixel). Layers:
  `mainhand` main, `offhand head` off front, `offhand handle` off back. The manifest says so (`_note_0.34.1`).
  `WalkArt.STAND_IN` is empty again. The Ogre's axes were right (their own files).

## 2026-12-13: 0.34.0 (Daniel's hand-drawn walks with armor and weapons)

- `assets/art/walk/<unit>/` (realm_soldier, rider, swamp_soldier, ogre, wood_soldier, champion: 187 sheets) and
  `manifest.json`, made from Daniel's Pixelorama files by another conversation's converter (not in the repo; ask
  Daniel before re-deriving anything from the `.pxo` files). Imported with mipmaps, like the other unit sheets.
  Every sheet: 2 rows (toward = "dr", away = "ur"), 8 frames, cells fw × fh + 2 px, feet at (ax, ay).
- `scripts/view/walk_art.gd` (`WalkArt`): `plan({race, cav, main, off, shield, horse, look})` -> {u, sc, rows: [toward
  layers, away layers]} (sheet names, bottom first; a row is null when its body or a held thing has no sheet: that
  row keeps the old drawing). Body by armor look (`BODY`), the Rider's by horse (`HORSE`, riding = rouncey), the
  Ogre's by skin (`SKIN`: friesian bloodknuckle, percheron leviathan, the rest plain). Order: shield back, main back,
  off back, body, off front, shield, [Ogre left hand], main, [Ogre right hand], [Rider `hand_<armor>`]. Ogre hands
  only walking toward, none when the main weapon's manifest entry has `hand_right: false` (spear, pike); the left
  hand is `w_<off>_hand_left_<skin>` if drawn, else `hand_<skin>_left_grip` with an off-hand, else `_left_open`.
  Game rules repeated: no off-hand or shield with a two-handed weapon, no off-hand with the Shield of Sham, a
  Champion with a non-champion weapon carries the Champion's Sword. `STAND_IN`: (0.34.0) the Swampling's war axe walking toward
  stood in with the battle axe; empty since 0.34.1. `SCALE`: Realm, Rider (enlarged on purpose), Swamp, Ogre at the older
  sheets' px per unit; Wood and Champion at half (their sheets are half the older ones' size). `MIRROR_ROWS`: the
  Champion's away row is drawn facing left, as his older sheet was (checked: the new sheet matches the old pixel
  for pixel, unmirrored).
- `Art.walk_plan(game, kind, design, sp)` (designs "d…", computer designs "ai…", ranged "rng-…"; not mages, workers,
  monsters), put in `Art.unit_gear` as `gear.walk`; `Art.draw_unit` draws it (not for work rows) and returns its
  height. The Armory preview makes its own plan from the draft and sizes from it. The old system (`_held`,
  `_draw_held`, `Art.armored`) is untouched and draws anything without a plan.
- `tests/test_walk_art.gd`: every sheet loads; every Armory weapon of each race in every armor (and horse) is drawn
  both ways; the stacking order; the game's rules; the starting designs and ranged soldiers.

## 2026-12-10: 0.33.3 (Dan: an arrow for Change)

- The profile line's Change link is a flat 44×40 button that draws a gold left arrow with a dark outline (a bar
  and a triangle: the fonts' arrow glyphs come out tiny), lighter while the pointer is on it; a tooltip says what
  it does.

## 2026-12-10: 0.33.2 (Dan: the main page without its card)

- `show_screen` gives the card `bare_sb` (StyleBoxEmpty) on the main page and `card_sb` (gold border) elsewhere.
  The main page is `MAIN_W` (358) wide. `profile_line` ("PROFILE:" 26 px, the name 32 px, CHANGE 26 px, all bold
  `TEXT_GOLD` with a dark outline, `_gold`) is a child of the StartScreen, placed by `_process` between the logo
  and the buttons (in the scroll box it was cut off when wider than the buttons). The version line is gold too.

## 2026-12-10: 0.33.1 (Dan: the main menu's look)

- `_big` buttons use Fonts.bold (every page). The main page's profile line: 26 px, bold, in capitals ("CHANGE" too;
  `_link` sizes its underline to its own font size). The main page is as wide as its version line plus
  `FOOT_MARGIN` (36), set in `_process`. The card: a StyleBoxFlat with a 4 px `GOLD` border, in place of the
  parchment-frame skin (its black ridges).

## 2026-12-10: 0.33.0 (Dan: the campfire main menu)

- `scripts/ui/menu_backdrop.gd` (`MenuBackdrop`, the StartScreen's first child): Dan's 1280×720 pixel art
  (`assets/art/menu/menu_bg.png`) covering the screen, nearest filtering. Over it `menu_fire.png` (12 frames, 4×3,
  712×540 each, drawn at (520, 180), 12 a second: the fire, its sparks, its light on the four and the lantern) and
  `menu_eyes_shut.png` (the woods from (20, 160) with the eyes painted out): each pair in `EYES` blinks on its
  own every 2.5 to 9 s (half, shut, shut, half). The frames came from Dan's Pixelorama art by a script
  (OpenCV: the flame cut out and re-placed swaying, drawn sparks, the light pulsing); the island backdrop is still
  generated behind it (hidden).
- StartScreen: at start-up with no command-line arguments, `_start_intro`: the card hidden for 3 s, then "Press
  any key to continue" (fades in, breathes); any key, click or pad button: `end_intro` fades the card in.
  `--menu --intro --shot=` for its picture.
- The logo: Dan's `Realmlings logo.jpeg` cut out of its black (the dark joined to the edges, not the ribbon's
  dark-blue folds) and shrunk to 381×360 (`assets/art/menu/menu_logo.png`). StartScreen `logo`, shown only on the
  main page (`page`), above the card and centred on it; the two together are centred top to bottom, the logo
  shrinking (down to 120 px) when the card is tall. The written "Realmlings" title is gone; the main page's
  buttons are in capitals.
- Sound: `on_menu()` (no game, the menu showing): no music; `assets/audio/menu_campfire.ogg` (a 30 s loop made
  from noise, crackles and roar, no pops) fades in at the sound effects volume × 0.8 and out when a game starts.

## 2026-12-07: 0.32.0 (Dan: the Codex; no war timer in Capture All Crowns)

- `scripts/ui/codex_window.gd` (`CodexWindow`, `hud.codex`; the in-game menu's Codex button): `build(g, hud)`
  makes the entries from the live tables (g.TECHS, g.BUILD_DEFS, g.unit_defs, MONSTERS, BOSSES, ARTIFACTS,
  Quests' ITEMS, SCHOOLS, LEADERS, TERRAIN_MOD, UQ_NAME, explored provinces, resources, races), each
  {name, kind, text (`one_sentence`), tex}. Pictures: race icons (tech_, build_, unit portraits), the first frame of
  monster / boss sheets, landmark and ground art, a tree's banner glyph for a technology with no icon. Search:
  names that start with it, then hold it, then texts; kind chips. `--codex=<word>` for pictures.
- Capture All Crowns: `step_war_timers` does nothing and FlagBar shows no white-peace countdown.
- Tests: tests/test_codex.gd.

## 2026-12-07: 0.31.0 (Dan: joining a war in progress)

- `Game.joinable_wars(o)` ([{side, foe, why: ally | enemy}]), `war_join_why(o, side, foe)` (alive, they're at war,
  not at war with the foe or that side, not allied with the foe, no surrender lock, no truce; the side is your
  ally, or the foe is your proclaimed enemy and the side hasn't proclaimed you: `_proclaimed`), and the order
  `join_war(side, foe)`: `new_war(foe, ME, root war id)` (a Proxy War like an ally drawn in: it ends with the main
  war), `by` = the player, `joined` = side; everyone concerned is told. No cost (allies drawn in pay none).
- Diplomacy: `_join_rows` in the nation's section (computer or player): a "Join the war" box per joinable war.
  HUD: `_join_tick` (once a second) shows a banner per newly joinable war (▸ Diplomacy opens that nation).
- Pictures: `--joinwar` (a player ally at war; `--dipl` opens Diplomacy). Tests: tests/test_join_war.gd.

## 2026-12-07: 0.30.0 (Dan: a new Barter screen)

- `scripts/ui/barter_window.gd` (`BarterWindow`, `hud.barter`): opened by Diplomacy's Barter… button in a
  player's section (the old inline boxes and relic word buttons, `_trade_rows` / `_trade_extra`, are gone). Offer
  (left) / Request (right): leader portrait and name, 12 relic cards each (`Quests.items_of`, icons through
  `QuestLogWindow.item_tex`, a check when picked), prisoners as toggles when there are any, gold / wood / food
  SpinBoxes; the footer shows `barter_why` (in the player's seat) and Exit / Send Offer (`offer_barter` order).
- RequestBox: a barter offer's relics as icons with their names on hover (`_barter_text`); other requests'
  text is escaped for BBCode now.
- Pictures: a "human" slot in `--world` is a second player; `--barter` (the screen), `--barterin` (an offer).
- Tests: tests/test_barter.gd.

## 2026-12-07: 0.29.1 (Dan: Treasure Hunt raids)

- In a Treasure Hunt, Dungeons' "raid" peace needs 100 warscore and takes every map piece the loser holds
  (`Victory.raid_pieces_of` / `raid_pieces`: Reliquaries, or a computer's `vic.treasure.kept`; a computer winner's
  pieces go through `ai_found`). Computers take it first at 100 (`ai_peace`, `ai_demand`) and go to war for pieces
  (`Ai.crown_war` serves both modes).

## 2026-12-07: 0.29.0 (Dan: victory conditions for Custom and Multiplayer games)

- `scripts/sim/victory.gd` (`Victory`; `g.vic`, a SAVE_FIELD, empty for Classic): set from the map settings
  (`opts.victory`, `opts.time_limit` minutes; Map Settings' Victory row and Time limit, `M.map`, both menus; the
  lobby summary says it). `Victory.step` (unpaused steps) keeps every player's stats (gathered, spent, deaths,
  kills, wars: `soldier_fell`, `war_begun`) and ends a Timed Game. `finish(g, winners, why)`: results per player.
- Timed Game: ranks by provinces (ties share a place), every result "rank". Crowns: `vic.crowns` {crown: holder},
  `need` = `crowns_needed(n)` (2:1, 3:2, else n/2); `declare_why` skips the border and cap rules; peace kind
  "crowns" at 100 warscore (`peace_check`, `make_peace`, Diplomacy's Take their crowns; computers take crowns first
  in `ai_peace` / `ai_demand`); `nation_gone` from `kill_nation` / `game_over`; computers: `Ai.crown_war`.
  Boss Rush: `vic.bosses` at the start, `boss_slain` from `Game.boss_slain`; computers: `Ai.victory_goal` /
  `boss_target` (gather at their nearest province, go in at 1.25 x the boss's raw strength; plan's powerGoal).
  Treasure Hunt: quest "treasure" and items trmap (17 sites, icon jmap: `Quests.icon_of`) and treasure
  (data/quests.json); `Quests.setup` picks it alone (no beasts or stars); reward victory ->
  `Victory.treasure_found`; computers dig in their land and unowned land (`Quests._ai_dig_ok`), their finds are
  counted in `vic.treasure.kept` (`ai_found`), nine place their treasure site (`Quests.place_prize`).
- Crowns and Treasure Hunt give each human player a Reliquary at the capital (`after_quests`; needs Game.QUESTS).
  Crowns show in the first Reliquary's slots (`Art.crown_texture`: the flag's crown in the nation's color; a
  command cell's `icon_tex`).
- View: ScenarioHud shows `Victory.status_text` in its box (now placed under TopBar.left_col) and the end card
  (`_show_vic`; `_show_end` takes a title, line, stats and ranking; a multiplayer game isn't paused for it).
  Pictures: `--victory=<mode>`, `--vicend` / `--vicend=lose`, `--relic` (crowns in the Reliquary).
- Tests: tests/test_victory.gd.

## 2026-12-07: 0.28.3 (Dan: a plainer title card)

- The main menu lost the tagline, the parade of figures (PARADE, `_draw_parade`) and the music / sound rows
  (`_audio_row`; they're in Settings). The start screen's card (every page) sits LEFT (48 px) from the left edge,
  centred from top to bottom.

## 2026-12-07: 0.28.2 (Dan: the start screen tidied)

- Main menu: Continue, Single Player, Multiplayer, Settings, Patch Notes, Quit; the links under it are gone (How to
  play removed; HOWTO_SHORT is unused now). Single Player has Load Game (`main.import_save`) last. The start
  screen's Settings has a Recorded games row (Watch… -> `SettingsWindow.on_recordings`, set by main to
  `recordings.open`; not in a game). `--menu --settings` for pictures.

## 2026-12-07: 0.28.1 (Dan: a Single Player page)

- The main menu: Continue, Single Player, Multiplayer, Patch Notes, Quit. The `single` page (`_build_single`):
  Campaign, Custom Game (the New Game pages, now titled "Custom Game: Nation" / "Custom Game: Map Settings", also in
  a multiplayer lobby), Challenges, Tutorial; their Back buttons lead to it. `--menu --single` for pictures.

## 2026-12-07: 0.28.0 (step 9 of the scenario plan: the Campaign and Challenges menus, unlocks per profile)

- Scenarios have `order` (their place in their list) and `needs` (ids won first); the editor's Scenario tab has
  Order and Needs won. `Scenario.header(path)`: a file's settings without decoding its map.
- `scripts/core/progress.gd` (`Progress`): `progress.json` in the profile's folder, `{won: {id: {version, time (the
  fastest, s), date}}}`; `scenarios(kind, dir)` in order; `locked_why(h, all)`: a campaign mission needs the one
  before it won, any scenario its needs; `record_win`, called by ScenarioHud's Victory pop-up (not in Test Play).
- Start screen (moved to the Single Player page in 0.28.1): Campaign and Challenges (disabled, "Coming later", while there are
  none: res://scenarios/ has no scenarios yet); pages `campaign` / `challenge` (`_build_scenarios`,
  `_fill_scenarios`, refreshed each time they open): a card each with won (best time) / New / locked (why), the
  leader (the scenario's allowed ones, or any of its race) and Play -> `main.play_scenario(path, leader)`.
  `--menu --campaign` / `--challenges` for pictures.
- Tests: tests/test_campaign.gd.

## 2026-12-07: 0.27.0 (step 8 of the scenario plan: the computer rule set framework)

- Dan's decision: `data/*.json` is edited directly now (CLAUDE.md says so); don't re-export from the web game.
- `data/ai_rules.json` (AI_RULES, and AI_RULES_NOTE listing the keys): a rule set has name, about, base (the
  AI_DIFF difficulty underneath), diff (AI_DIFF values changed), war (normal / never / player / not_player),
  war_after (seconds), rival (player), army (times the soldiers kept). easy / moderate / difficult are plain sets;
  ids starting with _ are for tests and not offered in the editor. Dan describes a computer's behaviour; Claude adds
  a set (and a new key with its hook when the behaviour needs one).
- Scenario computers' `ai` is a rule set id (`Scenario.check` refuses unknown ones); `Scenario.start` passes the
  set's base as the slot. `new_world` gives the nation a copy, `N.rules` (`Ai.rule_set`: with `D`, the merged
  difficulty values), so saves keep it; `Ai.D(N)` reads `N.rules.D`. Hooks: `Game.declare_why` (`Ai.war_why`: also
  stops bribed wars; a dungeon ransom war still starts), `Ai.plan` (army), `Ai.v104_think` (rival). Editor:
  Players tab "Plays as" lists `Ai.rule_sets()` with the about text as tooltips.
- Tests: tests/test_ai_rules.gd.

## 2026-12-07: 0.26.0 (step 7 of the scenario plan: shape editing; step 6 waits for Dan)

- `scripts/editor/map_edit.gd` (`MapEdit`, editor only): every edit changes only province polygons (`verts`) and
  `vertices` (and lakes / rivers), then `rebuild(w)` makes the rest again the generator's way: edges (open / style
  kept by their corner pair; a river's edges closed, style river), each province's id (index + 1), edges, nbr / adj,
  coast `[u, v, lake?1:0]`, site (centroid), rivers whose borders went are dropped, `_junctions`, `_bounds`. On a
  fresh island `rebuild` gives back the same data.
- Edits return "" or why not (the scenario is put back in place: `restore`, so holders of `sc.map` see it):
  `move_corner`, `scale_province`, `scale_island`, `split` (the line through two points must cross exactly two
  sides; the new half is appended), `merge` (the two must share exactly two corners), `sink` (to the sea; to a lake
  only inland, joining a lake next to it), `raise` (a lake cell back to land, or a quad out from the nearest sea
  coast), `add_river` (mouth on the sea coast, every step a border, not along a river already), `remove_river`.
  `problems(w, only)` (corners, crossing itself, too small: MIN_AREA, crossing another shape) and `cut_off(w)`
  (provinces armies can't walk to from #0). A province that goes: `_drop_province` -> `remap_provs`, which
  renumbers starts, presets, explored, trigger provinces, locked names, variants and unique places.
- Editor: a Shape tab (`_build_shape_tab`; tools in SHAPE_TOOLS go to `_shape_click`, which needn't be on land);
  `_shape_edit(f, done)` makes one Undo per edit and keeps the camera. Move corner drags (`corner_drag`, `drag_to`,
  `_corner_done` on release); Split and Merge take two clicks (`shape_from`); Draw river clicks corners then Finish
  or Enter (`river_path`); Check the shapes (`_check_shapes`). `--tool=<id>` for pictures. Tabs moved up one after
  Map (`--tab=2` is Shape now).
- Tests: tests/test_map_edit.gd (every edit, refusals, renumbering, then check / save / start / 300 steps / save
  round trip after each; and the Shape tab through clicks).

## 2026-12-07: 0.25.0 (step 5 of the scenario plan: triggers, quests, victory and defeat)

- Rules (`Scenario`, the format is described above `CAUSES`): `g.scn` now also keeps the scenario's `triggers` and
  `quests` (a save keeps the logic it started with); `g.scn_run` (a SAVE_FIELD, `Scenario.new_run`) keeps fired
  counts, `was` (for repeating triggers: they fire again only after coming false), timers (countdown / stopwatch,
  moved by STEP), quest statuses, running effect sequences (a wait holds the rest; game time), the result and the
  stats. `Scenario.step` runs every unpaused step from `Game.step` (after the bandit waves).
- Causes: building, unit (a design, mason, wayfinder), resource, tech, provinces, explored, alliance, war, item,
  time, timer; cmp at_least / at_most / exactly; modes and / or / xor (exactly one) / xand (all or none). Effects:
  notify (Player 1 only; speaker a leader id), victory, defeat (the first ending stands), quest, spawn_unit,
  spawn_building (an empty province becomes the player's outpost first; within the plots), resource (less than 0
  takes; not counted in the stats), tech, timer, wait. `place_troops` / `place_worker` / `place_building` are shared
  with the setup.
- Stats: Player 1's stock rises and falls each step (gathered / spent), `soldier_fell` (from the two places soldiers
  die: kills when a Player 1 army is in that battle), wars Player 1 is in (`new_war`). `game_over` in a scenario is a
  Defeat (`Scenario.end`) in place of the usual pop-up.
- View: `scripts/ui/scenario_hud.gd` (`ScenarioHud`, made by the HUD): the objectives on the left under the two
  buttons; a notify pops up with the speaker's portrait and the active quests and pauses the game until closed
  (`pauses`); Victory / Defeat pop-up with the art (assets/art/ui/scenario_victory.png / scenario_defeat.png when
  they are there; a placeholder until then), the stats, Continue and End Game (`main.to_main_menu`, which goes back
  to the editor after a Test Play).
- Editor: Quests and Triggers tabs (`_fill_quests`, `_fill_triggers`, `_step_box`, CAUSE_PARAMS / EFFECT_PARAMS);
  Pick… then a map click fills a province (`pick`, tool "pick").
- Tests: tests/test_triggers.gd; test_editor covers the tabs and the pick.

## 2026-12-07: 0.24.0 (step 4 of the scenario plan: painting and setup tools)

- The editor has tabs: Scenario, Map, Players, Setup, Switches. A tool (`tool`, set by the toggle buttons;
  `_set_tool`) is used by a left click on the map (`click` -> `_use_tool`); every change goes through `_change`
  (one Undo each; the preview is made again, ~0.8 s on 199 provinces). Esc: back to Select.
- Map: Terrain (drag paints, applied on release: `painting`, `_paint_done`), Variant (on / off / as rolled:
  `world.variants`, honoured at the end of `Game.roll_variants`; off = `Game.BASE_YIELD`), Border (nearest border
  to the click, `_edge_near`; rivers stay), Unique place (`_unique`, `_ring`: the place's terrain, its borders closed
  with mountains / palms / trees but the way in from its guard; Its guard; Remove), Select + Name/Lock/Unlock.
- Players: Player 1's race, nation (name, color, flag, capital), the leaders allowed, start; computer nations
  (add, remove: their presets go and the numbers after them shift, `_remove_computer`), race, leader, difficulty,
  nation, start. Setup: for a player: Settlement (outpost/fort; again removes it), Building (a plot of the player's
  province: PLOTS_BY_STAGE), Army (design x count; joins the player's preset army there), Worker, Explore (Player 1),
  Erase; stock (-1: the usual), research (Scenario.techs_of: Races.race_is), wars and alliances.
- `Scenario`: designs_of, leaders_of, tables_of (a bare game per race), techs_of; `check` covers unique places;
  `_set_up` skips presets that don't fit (the preview starts scenarios that still have problems).
- NB: a Node script can't have a member called `owner` (Node.owner): the editor's is `for_player`.
- tests/test_editor.gd `_tools`: a scripted session with every tool.

## 2026-12-07: 0.23.0 (step 3 of the scenario plan: the editor shell)

- `scenes/editor.tscn` + `scripts/editor/scenario_editor.gd`: developers only, left out of both exports
  (export_presets exclude_filter). Open: `godot --path . -- --editor` (main.gd hands over at the top of _ready), or
  open scenes/editor.tscn in Godot and press F6.
- The panel: New, Save (res://scenarios/<id>.json), Undo/Redo (Ctrl+Z / Ctrl+Y, 40 steps; every change goes through
  `_change`), Open (the scenarios list), Island (seed, provinces 20-199, shape, peninsulas, coves, trees, lakes;
  `make_island`), Scenario (id, title, kind, blurb), Problems (`Scenario.check`), Test Play. The map is a paused,
  fully revealed preview game (`Scenario.start`; made again when the map may have changed); hover shows the
  province's number, name and terrain. `MapView.no_clouds`.
- Test Play: writes user://editor_test_play.json, keeps the editor's state in the static `kept`, sets
  `Scenario.test_play` and changes to the main scene, which plays it; `to_main_menu` goes back to the editor.
- Picture flags: `--editor --shot=<png>` (`--provs=N`: an island of that size).
- tests/run_tests.gd now starts one frame late (`_run.call_deferred()`), so a test can add a scene and get its
  _ready; a test whose run() stops with a script error now FAILS (it used to count as a pass). The compile check
  covers scripts/editor/. tests/test_editor.gd.

## 2026-12-06 late: 0.22.0 (step 2 of the scenario plan: scenario files and playing them)

- `scripts/sim/scenario.gd` (`Scenario`): the file format (top of the file), `list`, `read` (JSON settings +
  SaveCodec map, `normalize` back to ints), `write`, `upgrade` (format migrations: none yet, FORMAT 1), `make(id,
  seed, provs, opts)` (an island with no unique places: `unique` all -1), `check` (what's wrong), `start(sc, leader)`.
  Player numbers: 1 = the human (HOST), 2.. = `computers` in order = `AI_IDS[i]`; `g.scn.slots` maps them.
- Game hooks: `new_world(..., scenario)` sets `scn_setup` (not saved) so `setup_game` / `spawn_ai_nations` take the
  scenario's starts and the world extras obey the switches (ruins = setpieces, ruins and travelers; monsters = lairs
  and beasts; boss; quests; relics = digs; stars = star_next -1). `g.scn` (saved) holds id, version, title,
  switches, slots; `g.scn_on(k)` (true outside scenarios) guards bandit waves, `check_ai_demands` and `dip_request`
  (ai_diplomacy). Locked names: `world.names`, put into the name table by `prov_name` (a rename and reset go back to
  it). Saves of a scenario carry `d.map` (= `g.scn_map`, the map as it came); `from_save` uses it for mode "scenario".
- Preset exploring goes into `known` (compute_fog makes `explored` from known and Wayfinder visits).
- Generator: `opts.provs` (RealmGen.MIN_PROVS 20 .. MAX_PROVS 199; under SMALL_PROVS 60 no lakes unless asked:
  they don't fit). 12 provinces fail the barrier step.
- `--scenario=<path>` plays a scenario file (developers; works with `--shot=`). `scenarios/` (packed:
  export_presets include_filter) is empty: the editor (step 3) makes them. tests/test_scenarios.gd checks every file
  there plus tests/fixtures/scenarios/trial.json, and a made-up scenario for every feature.
- Difficulty names are easy / moderate / difficult (DIFF_NAME), stand-ins until step 8's rule sets.

## 2026-12-06 night: 0.21.0 (step 1 of the scenario plan, plus the computer scouts)

- **Profiles** (`scripts/core/profiles.gd`): `user://profiles/<name>/` holds settings.json, quicksave, autosave,
  mp_autosave, mp_saves/ and recordings/ (`main.AUTOSAVE` etc. are properties now; `MpSetup.host_dir()`,
  `Recorder.dir()`). The profile in use is in `user://profile.json`; window size, full screen and the bug token are
  in `user://machine.json` (`Settings.MACHINE_KEYS`). First launch moves the old files into Default
  (`Profiles.setup`). Start screen: "Profile: X  Change" and a Profiles page (`_build_profiles`, `_prof_*`; picture
  flag `--menu --profiles --shot=`). Switching calls `Settings.reload_profile()` and rebuilds the start screen
  (`_rebuild_all`). NB: never name a static func `reload` on a class_name script: `Settings.reload()` calls the
  Script resource's own reload().
- **Per-race memory**: `opts.by_race[race] = {name, leader, color, emblem, secondary, capital}` in Settings.menu
  (`StartScreen._remember_race` / `_recall_race`, on race switch, Continue/Done and Start Game).
- **Capital name**: `nation.capital` (New Game: Nation's Capital box; lobby nations carry it too) is stored in
  `my_nation.capital` by `set_nation` and applied as `prov_rename[capital]` in `start_capital`.
- **Computer scouts** (`Ai.scout_danger`): monsters, gangs and enemy armies, plus where one of the nation's
  Wayfinders died in the last `WF_LOST_FOR` (300 s, `N.wfLost`, set in `civ_killed`), are avoided as targets and on
  paths (`Game.order` sets `path_avoid` for computer Wayfinders); a scout with danger in its province runs home
  (`aiFlee`). Own unsurveyed provinces compete with new land for scouts when quests are on. Test game: 45 scout deaths
  in 20 min before, 0 after. The test_quests survey-own-land check is back.
- Tests: tests/test_v021.gd. tests/fixtures/ai/crowd.json re-recorded (the scouts).

## 2026-12-06 evening: step 0 of the scenario plan (claude/scenario-editor-plan.md in the project)

- The web game is retired. `Game.RULES19`, `Game.VARIANTS` and `Game.SPAWN19` are removed and their rules are
  permanent; the web-only code paths (`form_battles_prov`, `meet_head_on`, `_has_forge`, `RETREAT_LOCK`, old bandit
  wave sizing) are deleted. `Game.QUESTS` stays (it becomes the per-scenario quests switch).
- The trace fixtures (tests/fixtures/play, econ, setup, war, ai, siege, dipl) were re-recorded from this game with
  `tests/test_record.gd` (`RECORD=1`). test_save replays the same games through save and load and passes.
- Tests adjusted for the 0.19 rules: the work sound waits for the Mason to reach the plot; two human armies stand
  within reach; the Heart's Fae Forest keeps its own yields; lockstep trains an affordable unit.
- (Fixed in 0.21.0: computer Wayfinders being killed by monsters and gangs.) `new_world` starts slightly differently from run to run (fine for
  multiplayer, which sends the host's save; a loaded save plays out identically in separate processes).

## 2026-12-06 afternoon (0.20.0)

- **Rules (RULES19):** retreat lock 5 s (`RETREAT_LOCK19`); Arcane Scouts see neighbours except across trees or
  mountains (`compute_fog`); Imperialism / Terrified −200 at 50 provinces (`opinion_parts`, `EMPIRE_PROVS`,
  `EMPIRE_OP`); the Barracks trains Crossbowmen without a Forge (`trainable`, `Ai.rng_forge`); the Heart of the
  Forest is always Fae (`roll_variants`, after the roll; `MapDecor.add_variants` gives it no extra clumps).
- **Unit renames** are a command (`rename_unit`, `unrename_prov`) and stored per seat (`cur.unames`, written into
  `unit_defs` by `apply_unames()` in `use_seat` and `to_save`, which saves a deep copy). Fixes renames lost on resync
  and Woodling clients seeing the host's names. An `--mpplay --mpclient` run (client copy with the screen on) had 0
  resyncs in 8,200 steps.
- **View:** province search on the minimap (`Minimap._build_search`, picture flag `--search=<text>`); spy report
  pop-up (`Game._spy_report`); falling-star countdown banner (`Hud._star_tick`, 10 s); Diplomacy minimizes while
  picking peace provinces (`_minimize`/`_restore`, Esc); `Art.is_design` (computer designs were black dots);
  per-row `mirror_rows` in unit manifests (Champion "ur", Architect "dr"); `sword.png` and `greatsword.png` flipped
  upright.
- **Houses:** `tools/art/house_roofs.py export|install <folder>`: roof masks the user edits (magenta), installed
  into `assets/art/houses/*/house_vN_r<hex>.png`. Rerun `install` after editing the masks again.
- **Not done:** Capital City name in New Game: Nation (Feature 5). The Arcane Scouts tech blurb in the data still
  says "sees all neighboring provinces" (data changes go through tools/export_data.py). The full test suite was not
  run for 0.20.0 (compile check only).

## 2026-12-06 session (two lists of fixes, all under 0.19.8's patch notes)

- **Rules:** chests open for any nation's scout within 120 of where the carrier fell (`chest_at`, `Quests.open_chest`,
  `CHEST_REACH`); row orders (`set_row_order`, `row_movable`, `rng_major`, `row_preview` for views); `split_kind`;
  bridges (`bridge_why`, `start_link(.., "bridge")`, `open_edge(i, "bridge")`, `BRIDGE_COST/TIME`); cross-tree tech
  requirements (`req_met` also asks `has_tech`); `set_stealth`; `Quests.clear_pieces` when a prize is dug up;
  multiplayer Mage casts finish (`step_magic` uses the caster's seat first). Behind `RULES19`: 11 Forts max and
  Expand Administration 8 (`fort_cap`, `admin_lv`, `rep_closed`), occupied provinces in sight, an army may go one
  province into the fog, player armies route round seen monsters (`mob_provs`, `_avoid_hops`), wave gangs 4 Chain I /
  6 Plate I Footmen (`BANDIT_GEAR` ids `dbandit1/2`, `ensure_bandit_designs`), Oasis/Heart box (`uq_rect`) kept out
  of building plots (`bslot_of`).
- **Interface:** army card pages (`Hud.army_spells`; Spells on cell 6, Back on 6, Shockwave/Fireshock on 7; nothing
  overwrites anything), Open a path (`xpath`, aim "path"), Rows and Split menus (`PickMenu` rows with buttons:
  `btns`), Retrofit menu with pictures, Thug Den slots (cells 3-11), Thug Den flag (`FlagBar.den_rooms`),
  Highwaymen coin, Bridge on the Mason's Advanced page + Ctrl+right-click, Sneak button, Choose provinces in peace
  terms (`DiplomacyWindow.pick_war/picked/map_click`, `MapView.demand_provs` red outlines), annexing only when every
  province is explored, rally list by name.
- **Look:** roads by tier along the road (`road.png`, new `road_gravel.png` from `tools/art/road_textures.py`,
  `road_paved.png`; kept chunks now copy `texture_repeat`); Eyes of the Forest (`marks/common/eyes_forest.png` from
  Daniel's art, `tools/art/eyes_forest.py`); monster health bars, boss skull, calmer bosses; Champion sheet
  `mirrored`; buildings without slabs (`tools/art/plots_no_platform.py`, reads originals from git `ab95b3f`);
  Ogre Cave / Hall of Champions research icons; cast effect on the Mage's spot (`MapView.mage_spot`) and cast bars
  (`MapView._cast_bar`); pyres drawn over buildings; Oasis/Heart above the middle.
- **Unit animations for Daniel:** `Realmlings pixel art\Unit animations\<body>\<row>.png` (export/install with
  `tools/art/unit_edits.py`; only edited bodies are rebuilt; stills d0-d7 untouched).
- **Picture flags added:** `--roads=1|2|3`, `--armycard[=spells|eyes]`, `--landmark=boss|mob`, `--uqtown`.
- **Not done / to do:** computer nations' designs (`ai…` ids) still draw as black dots (proposed fix: treat any id in
  `DSTATS` like a `d` id in `Art.unit_anim` and the army figure lookup); the wall-without-vision report wasn't
  reproduced; house roof masks (plan only); Haunt has no picture; Wayfinder `ssight`/`follow` buttons not built.

**How I update my PC now: git, not zips.** Close Godot, then in `realmlings-godot`: `git fetch origin` and
`git reset --hard origin/server` (my folder tracks `server`; I don't edit files there; untracked files like
`assets/fonts/*` stay). The old `*_update.zip` files are obsolete.

## Where things are

- **Repo:** https://github.com/danmccolgan1-hue/realmlings-godot (public). Work branch: **`server`**, not merged
  into `main`.
- **Claude pushes** from its clone `/home/claude/realmlings-godot` to `server`. Commit author: the one of commit
  `d742489`. Never force-push. A fresh session may need `git fetch --deepen=50` for old history.
- **My PC (Windows):** `C:\Users\Woods\Documents\Realmlings\Realmlings-godot\realmlings-godot` (git clone, Claude
  doesn't commit there). Claude reaches `C:\Users\Woods\Documents\Realmlings` through the desktop app's device bridge
  (list, stage, write files; no shell, no deleting). **Close Godot before git on my PC.**
- **Pixel art folder (mine):** `C:\Users\Woods\Documents\Realmlings\Realmlings pixel art\` (Icons, UI, Flags, Loading
  Screens, Scenery, Units, Units v2, Test, Tilesets, `unit animations and building plots`, ...). Retro Diffusion returns
  zips `selected-images-<date>.zip`, pictures numbered newest first.
- **Social media pictures:** `C:\Users\Woods\Documents\Realmlings\Social media\` (see below).
- **Godot:** 4.7.2, GDScript only, warnings are errors. In Claude's workspace:
  `/home/claude/godot/Godot_v4.7.2-stable_linux.x86_64` (download
  `https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip` if
  missing), then `--headless --path . --import` (~5 min for a fresh clone).
- **Rules reference:** `reference/web-v106/` (the web game). `docs/RULES_SPEC.md` maps systems to files.
- **Trackers (artifacts):** "Realmlings Map Art Tracker" Sheets (https://claude.ai/artifact/7HEZhuumTGq5qBnCb6BWwx;
  tabs incl. Units v2) and the art-tracker sheet `32db1760-dac4-47dd-8f88-5d69c1f9d6e7`.

## Units (Units v2, 2026-12-03/04)

- **Source art:** my finished unit zip in `/home/claude/ua` (files `...-N.png`, N = number; a fresh session must stage
  it again from `Realmlings pixel art\unit animations and building plots`), plus the Realmling soldier in
  `Realmlings pixel art\Test` (`A_leather*-10/8/12`). One body per race for soldiers (Swamp = Berserker), own sheets for
  Mage x3, Mason x3, Pioneer x3, Rider, Ogre, Champion, Grand Elemental (idle, glides). Rotation sheets exist for all 16.
- **Installer:** `tools/art/install_units_v2.py install` (helpers `tools/art/unitlib.py`; `preview`, `armor` commands).
  Before re-running: `git checkout -- assets/art/units && git clean -fd assets/art/units`. RES = 2: frames are kept at
  full size (the art model's frames are real detail); fists are found on a half-size copy.
  - `units/<race>/<name>_anim.png`: the bare body, rows dr (walking down-right), ur (up-right), then hammer / cast;
    8 frames. Manifest: `anim, fw, fh, pad, rows, k, scale`, and for armed bodies `hold` (each frame's main and off
    fist in sheet px + swing-back), `wscale`, `dr_angle` (Ogre/Champion -140), default `weapons`.
  - `<name>_hands.png`: the fingers, drawn again over the weapon's handle.
  - `<name>_anim_a1/_a2.png`: armor colors on the vest (Realm blue chain / grey plate, Swamp green wyvernscale /
    white dragonbone, Wood pale green mithril / pale pink ornate) for the Armory soldiers and Rangers (`unitlib.armor`).
  - d0-d7 stills (battles, Armory fallback, portraits) still have the old baked weapon.
  - Kinds include Thug (dark tunic, no weapon), Rangers (light tunic; Slinger with a sling), Ogre color kinds
    `d_sw_ogre_friesian` (Bloodknuckle, red) and `_percheron` (Leviathan, blue). Pioneers are sized to their race's Mason.
- **Fixes made to my sheets:** Woodling soldier and mason up-right walks turned mid-walk (first 4 frames used twice;
  redo for smoothness), Mage up-right staff missing in frames 7-8, Woodling mason hammer splash, mirrored sheets (Rider
  up-right, Woodling mason walk + hammer, Realmling mason hammer, Realmling soldier up-right), Swampling teeth flicker,
  Realmling Mason walk = sheet 112 (114 barely moved). Unused: rider sheet 27 (rearing, maybe a charge later).
- **Weapons are drawn by the game.** `assets/art/weapons/` is **mine to edit**: one upright PNG per Armory weapon id
  (made from the gear icons), bow/crossbow/sling, `shield_kite/round/tower`, and `weapons.json` (per weapon: grip
  fractions, pose family, scale; `poses` per row dr/ur: angle, mirror, behind, swing, hide). Shields are hidden walking
  away (`hide`), kite 1.15x, tower 1.2x. Made once by `tools/art/weapons_seed.py` (won't overwrite without --force).
  Code: `Art.unit_gear` (the design's weapon/off/shield), `Art._held`, `Art._draw_held` inside `Art.draw_unit`; off-hand
  weapons are mirrored and behind the body.
- **Drawing:** `Art.unit_anim / anim_dir / draw_frame / draw_unit`; map units and army figures walk from sheets, Masons
  hammer while building, Mages cast; no bobbing; idle units turn to a random diagonal every 10 s after 5 s idle
  (`MapView._view_th`, view only). Unit art has mipmaps and MapView draws with `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`.
  Armory preview animates with the draft's gear.
- **Portraits/icons from unit art:** `tools/art/unit_portraits.py` (d1 stills), `tools/art/unit_cmd_icons.py` (Join
  army, Detach, Thugs step out, Grand Elemental).

## Map and interface (2026-12-04)

- **Ground:** 192 px textures (`assets/art/ground/common/`, raw in `tools/art/ground_src/`), 3x finer than before:
  `land.gdshader` px 0.6667 world units per texel, `tsize` 192, terrains picked by hue, baked image read smoothly
  (inline, not through a function). Grass/desert made seamless by `tools/art/seamless_tile.py`; swamp teal (no brown);
  forest shifted onto the old forest green. **Water layers (`tiled.gdshader`: sea, shallows, rivers, beach) are still
  the old coarse pixels** (would need new textures).
- **Death Mountain:** its province ground is dark ash (`MapLayers.DEATH_GROUND` + shader `cdeath`), no scenery on it,
  the volcano and the small volcanoes without platforms or bones (`tools/art/death_no_platform.py`; originals kept as
  `death_mountain_platform.png`, `death_peak_platform.png`). Drawn by `MapLandmarks.death_items` in kept layer
  `death` (z -15) back to front: northern border mountains, volcanoes above the middle, the big volcano, volcanoes
  below the middle, southern border mountains (`MapLayers.death_mtns` holds those mountains, taken out of `still`).
  The small volcanoes are a jittered grid filling the province (`_death_peaks`). Picture flag `--landmark=death`.
- **Buildings:** building sites (`buildings/<race>/site.png`) while a level-1 building goes up; plot buildings drawn
  before settlements (capitals stand in front); Warlock Tower/Spire pictures swapped to the right levels; menus and
  action card use pictures made from the map art (`tools/art/building_icons.py`, `Hud.building_icon`).
- **Selection:** one thin gold ring (`MapView._sel_ring`), building ring drawn under buildings, none over a battle.
- **Townsfolk** walk round building footprints (`MapTown._obstacles/_detour`). **Stone walls** use the blocky slanted
  pieces everywhere.
- **Interface:** original fonts (Alegreya, Cinzel Decorative; no pixel fonts), original painted notification banners,
  framed leader portraits (`Hud.frame_portrait`) and minimap; old 0.17 race `cmd_*` icons removed; Auto Survey on E,
  Auto Dig on R with gold-framed icons (`tools/art/auto_icons.py`); Armory: Ogre/Bloodknuckle pictures swapped;
  Training Order window no longer grows (wrapping labels need a width; `_fit` after layout); ranged soldier first on
  the Barracks card.
- **Names/rules:** Strider and Wright (`Races._short_sw`), the Warlocks' Fireshock (orange `icons/swamp/cmd_shock.png`),
  leader likes in their race's words. Behind `RULES19` (so the web-parity tests still pass): a Mason walks to the plot
  before building; a Mage Tower / Grove / Warlock Tower can't train and upgrade at the same time.
- **Picture flags** (`xvfb-run -a <godot> --path . --rendering-driver opengl3 -- <flags> --shot=x.png`):
  `--race=realm|swamp|wood` (current version only), `--leader=<id>`, `--seed=N`, `--zoom=N`, `--play=N`, `--battle`,
  `--armory`, `--orders`, `--armorlooks`, `--world=easy --landmark=death --reveal`, `--capital`, `--houses`, `--siege`.

## Social media (2026-12-04/06)

`Documents\Realmlings\Social media\`: before/after the pixel art for each race's capital, Death Mountain with the
red dragon (wide and "(tall)" versions), and the leaders (Havva, Cormac, Taal, Glurg, Sariel, Ultanitous). "Before"
= commit `2ebb458` (the last before the pixel art), taken from a worktree at `/home/claude/before`; same seed and
leader in both (`--leader=havva|phlyo|sariel --seed=4 --play=8 --zoom=2`; Death Mountain `--world=easy
--landmark=death --reveal --seed=5`). Composer scripts were in `/home/claude/scripts/social.py` and
`leaders_social.py` (not in the repo).

## Open / ideas

- Weapons: attack swings; battles and portraits still use the stills' baked weapons; tune shields and the Armory
  weapons in `weapons.json` (I said I'd adjust them myself).
- Redo the Woodling soldier and mason up-right walks (they turned mid-walk); the Realmling mason's hammering looks like
  wiping his brow.
- Monsters have no rotations or walks yet (dragons, Ursa, Ent, zombies, ...).
- Water layers still coarse; Death Mountain still has small dark smudges where bones were.
- Six command buttons had no picture before (now done); check the gold boot (it is the move cursor's footprint).
- Not seen on screen yet: Ogres dual-wielding and their colors, army ring size, idle turning, townsfolk detours.
- Release 0.19.8: export Windows + Linux Server and update the server (below).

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

## Game rules changed in 0.19.3-0.19.8 (short)

- Starting positions (`spawn_first/spawn_block/spawn_pick`, `SPAWN_GAP` 40), Map Settings ranges (`Game.roll_map`),
  Random race, Dungeon in any multiplayer game, quests start on picking up a relic, automatic Wayfinders, 0.19.6
  desync fix, 0.19.7 occupation/war panels, Pillage, War Exhaustion, rally points, late-game speed, the draw-once
  map (kept layers); 0.19.8 the RULES19 items above. Details: `git log` and `scripts/ui/patch_notes.gd`.

## Architecture rules Claude must keep

- Lockstep: STEP 0.05 s, DELAY 3 steps, checksum every 100 steps; a mismatch resyncs by sending the save.
- Every rule deterministic (`DMath`, the game's own random streams, never `randf()` in rules). The web game is
  retired (2026-12-06): `RULES19`, `VARIANTS` and `SPAWN19` are gone and their rules are permanent. The trace
  fixtures are recorded from this game: after an intended rule change, re-record with `RECORD=1` (tests/test_record.gd).
- **Views never change state.** Player actions go through `game.do()` → `apply()`; host-only in
  `Lockstep.HOST_ONLY`. Rules never branch on whether `on_dialog` is connected.
- Per CLAUDE.md: sim never draws; comment ports with `# web: <file> <function>`; `data/*.json` only via
  `tools/export_data.py`; art through `assets/art/**/manifest.json`.
- Each release: bump `project.godot` + `export_presets.cfg` and add patch notes (`tests/test_build.gd` checks).
  Everything since the pixel art is under 0.19.8's notes.

## Tests

- Full suite: `godot --headless --path . --script res://tests/run_tests.gd` (~15-25 min; run in the background).
  29 files, all pass. `test_lockstep` now trains a unit its seat can afford (it was flaky: "order never arrived").
- Some files: copy `run_tests.gd` to `tests/_some.gd` (ignored) with `TESTS` set. A script with a parse error never
  quits: use `timeout`.
- `test_ui` prints "Drawing is only allowed inside _draw" errors from kept-layer items drawn outside a draw (harmless).
- Other ideas (older): `path_avoid` costs ~2 ms a step at war; DELAY 3 makes orders feel late; the in-game codex
  (`tools/codex/`); merge `server` → `main` when happy.
