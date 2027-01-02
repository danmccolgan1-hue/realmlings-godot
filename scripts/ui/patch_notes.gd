class_name PatchNotes
extends Control
## Patch Notes on the start screen: one collapsible section per version, newest first, each with its date.
## The Godot port's own notes first, then the web game's (PATCH_NOTES, data/web/v106.json) that this port follows.
## web: v106.js renderPatchNotes

const PORT_NOTES := [
	{"v": "Godot 0.47.23", "date": "January 2, 2027", "items": [
		["Walls", "A wall with no one's land on either side is neutral: it flies white flags and its gate lets everyone through. If only one nation holds land beside it, the wall is theirs. After a storm, walls used to go back to whoever built them and shut you out."],
		["Notifications", "The notification banners flutter like the small flags on the map."],
		["Defeat", "The Defeat picture also shows when your realm falls in a game without a victory condition."],
	]},
	{"v": "Godot 0.47.22", "date": "January 1, 2027", "items": [
		["War", "A garrison gains no soldiers while enemies stand in its province. A besieged capital used to get a new guard every minute, which could keep it from ever being taken."],
		["Mission briefings", "A briefing opens with its picture, then the level's name in the middle of the screen, which goes up as the briefing begins. Its text boxes leave out the speaker's name, and every briefing ends with \"End of Briefing\"."],
		["Map", "The X where you send your units fades away in 4 quick frames."],
		["Campaign", "The Lost Map is now the Dark Map, without a quest of its own in the Quest Log. Raiding a Reliquary always yields a Dark Map Piece if one is there."],
		["Scenario Editor", "A computer nation can take relics at 100 warscore, and triggers have the cause \"A relic is raided from their Reliquary\"."],
	]},
	{"v": "Godot 0.47.21", "date": "January 1, 2027", "items": [
		["New art: campaign", "New portraits for everyone who speaks in the campaign, each with a glow behind them, in a carved frame. Mission briefings have their own background pictures and carved buttons, no boxes round the portraits, a narrower one for the objectives, and no portraits while the narrator speaks. New pictures for the three campaign artifacts and the map pieces."],
		["New art: map", "Wooden bridges, the mouth of the Underground Passage and the opening of a forest path are pixel art and turn to the way you cross. A forest path has the colors of the trees around it."],
		["New art: bars", "Pixel-art frames for health, mana, casting, building, surveying, occupation, walls and the battle bar, and a parchment plate for an army's power."],
		["New art: signs", "New survey stakes, order flags, move mark, siege badge, question and danger bubbles, and the eye over a spotted Wayfinder. A green heart hangs over an army healing at a Barracks, a bandage over one that lost more than half its health."],
		["New art: battles", "A sign pops up over a soldier who blocks, parries, ripostes or takes a critical hit, and stars circle over a stunned one."],
		["New art: interface", "New notification banners, Swampling and Woodling crops, arrows for the pages of designs, and a Defeat picture."],
	]},
	{"v": "Godot 0.47.20", "date": "January 1, 2027", "items": [
		["Campaign artifacts", "Three artifacts, yours for good like the bosses': Hisola's Locket (riders eat 1 less food, have 10% more health, and their research costs half), the Orb of Darkness (every 5 minutes, 5 Undead Soldiers rise in your capital with your best sword and armor: a button on the capital's card), and Seraphinous' Council (10 more mana each payday, magic research 25% cheaper)."],
		["Campaign artifacts", "Nine Lost Map Pieces make a map of the campaign's own: it shows where the Orb of Darkness lies buried."],
		["Scenario Editor", "Artifacts: a trigger can give one (\"Give an artifact\"), and a mission can start with one (Players tab), always or only if an earlier mission was won with a certain choice."],
		["Scenario Editor", "New speakers for messages, choices and briefings: Necromancer Captive, Swampling Envoy, Admiral Acosta and Seraphinous."],
		["Scenario Editor", "The Building tool places a Reliquary for any player, with the relics you choose in it."],
	]},
	{"v": "Godot 0.47.19", "date": "January 1, 2027", "items": [
		["Computer players", "When a war begins, the armies of Difficult computers share out parts for as long as it lasts. The largest is the Hunter and goes for the largest enemy army; the second is the Pincer and comes from another side. Each of the others is, by luck, a Shadow (follows its largest ally), a Raider (takes what is weakly held), a Cutter (closes the ways out) or a Wanderer."],
		["Computer players", "Difficult computers that are outnumbered when a war begins stay together near home and pick off smaller armies."],
		["Computer players", "Easy and Moderate computers send one Hunter; their other armies are Raiders."],
		["Computer players", "Computers that fight beside a player follow the largest army on their side with their own largest, and raid with the rest."],
		["Computer players", "Computers train only soldiers they can feed. At peace some food must be left over each payday; at war they may lose up to 30 a payday while their stored food would last 10 minutes."],
		["Computer players", "A computer that loses food and has less than 500 left sends home just enough soldiers to stop losing it."],
		["Computer players", "Allied computers count their armies together when they weigh a war, and declare it together."],
	]},
	{"v": "Godot 0.47.18", "date": "December 30, 2026", "items": [
		["War", "When you help an ally in its war, what you occupy is theirs, in their color, and counts for their warscore."],
		["War", "Proxy War exhaustion rises half as fast from soldiers lost."],
		["War", "Fixed: an ally who came to help you stays at war no longer when you make peace, and its victories count for you instead of the enemy when you declared the war."],
		["Missions", "Fixed: research a mission bans could be on offer at the start, or a place on the list was empty."],
		["War", "Diplomacy shows how exhausted an ally is in the wars where it helps."],
		["Editor", "Spawn a gang: \"Looks like\" a nation (its colors and flag), and soldiers spawned where the same gang stands join it, so slingers shoot from the back."],
		["Editor", "AI behavior \"With its allies\": nations told so gather, count their armies as one and attack together, as one great army or near each other to converge."],
		["Editor", "AI behavior \"Never keeps its enemies' home country\" (was \"Stays out of\"): the nation now occupies it in a war for the warscore, but doesn't take it in the peace."]]},
	{"v": "Godot 0.47.17", "date": "December 30, 2026", "items": [
		["War", "When you declare war you can choose to fight an ally of theirs as a full enemy too, or turn a Proxy War into a full war later: you can then occupy their provinces and take them in a peace of their own."],
		["War", "What a computer ally occupies no longer blocks you: you can demand it, and an ally who came to help you occupies for you."],
		["War", "Fixed: Proxy War exhaustion never rose. Soldiers lost now count."],
		["Map", "The minimap shows each army in its nation's color, and rings where battles are fought, walls are torn down and Shockwaves strike. Every gate flies flags in the color of the nation that holds it."],
		["Sound", "Tearing down a wall: 18 new sounds of falling stones, one at random every 5 to 10 seconds."],
		["Missions", "Forts on the border no longer offend anyone, and a mission's creatures drop only what the mission gives them."],
		["Editor", "AI behaviors: Trains mostly (riders, Ogres, ranged or a soldier of your own), Defends and strikes back when stronger, and Stays out of its enemies' home country."]]},
	{"v": "Godot 0.47.16", "date": "December 30, 2026", "items": [
		["Missions", "Fixed: a mission's timers ran about three times too fast. They now follow the game clock."]]},
	{"v": "Godot 0.47.15", "date": "December 29, 2026", "items": [
		["Editor", "New trigger effects: Storm (wipes out a player's land and units on a terrain), Free a nation's leader, and Play a sound (the game's sounds, three new high winds, or your own files in scenarios/sounds)."],
		["Editor", "AI behaviors: Army Power at most, so a computer nation stops training soldiers at the strength you choose."]]},
	{"v": "Godot 0.47.14", "date": "December 29, 2026", "items": [
		["Editor", "Fixed two crashes in the Triggers window: taking out a cause or effect while still typing in another (what you were typing is kept, in the right place), and clicking twice quickly. The window is also faster with many triggers."]]},
	{"v": "Godot 0.47.13", "date": "December 29, 2026", "items": [
		["Editor", "Trigger causes can be put in groups, each with its own AND, OR, XOR or NAND, and any cause or group can be turned round with NOT. New cause: A trigger has fired."],
		["Editor", "The + Add lists hold the 15 most used causes and effects; the Triggers List has them all, to tick into those lists or to use once."],
		["Editor", "Research page: whole groups at a click (by tier, or by use: Economy, Expansion, Riders and more), and a nation's research copied to one nation or to all."]]},
	{"v": "Godot 0.47.12", "date": "December 29, 2026", "items": [
		["Missions", "A mission can ask you to develop a province, or to capture enemy leaders: click your Dungeon to see who is in its cells."]]},
	{"v": "Godot 0.47.11", "date": "December 28, 2026", "items": [
		["Armies", "A white flag over an army shows it is retreating; a sword and wrench, that it is being retrofitted."],
		["Provinces", "Develop Province is on the province panel only, no longer on the action card too."],
		["Pop-ups", "Long titles go on to a second line, and a speaker's portrait is always the same size."],
		["Missions", "Buildings and schools of magic a mission doesn't allow are no longer offered."],
		["Codex", "The Armory has its entry."]]},
	{"v": "Godot 0.47.10", "date": "December 28, 2026", "items": [
		["Striders", "Swampling Striders swim across rivers, as Woodling Scouts slip through trees."],
		["Underworld Passage", "Opening one costs 100 mana (was 200). Sealing it again still costs 200."],
		["Monsters", "Every monster of a group is seen, on the map (up to 10) and in battle, instead of one standing for them all."],
		["Missions", "A mission can show a countdown or a stopwatch beside the game clock."]]},
	{"v": "Godot 0.47.9", "date": "December 28, 2026", "items": [
		["Missions", "Land can change hands, provinces can be revealed and nations can meet as the story goes on, and computer nations can change how they play."],
		["Missions", "A mission can forbid a diplomatic action, such as breaking an alliance: its button is greyed out."],
		["Campaigns", "A mission's quests are listed in the quest menu only, no longer on the map or in its messages."],
		["Computer nations", "At war they count a fort's or capital's garrison: they gather an army first instead of sending soldiers in one by one, and march round garrisons too strong for them."],
		["Garrisons", "They no longer wear quest armor and shields their nation hasn't earned."]]},
	{"v": "Godot 0.47.8", "date": "December 28, 2026", "items": [
		["Missions", "Ghouls, Walking Ents, Roaming Zombies, Jackal-men and primal beasts can stand in a mission's provinces, or turn up as the story goes on. A necromancer nation's soldiers can all be undead."]]},
	{"v": "Godot 0.47.7", "date": "December 27, 2026", "items": [
		["Missions", "Nations can bridge a river, open an Underworld Passage through the mountains or a path through the woods as the story goes on."]]},
	{"v": "Godot 0.47.6", "date": "December 27, 2026", "items": [
		["Missions", "People can offer you a choice, and what you choose changes the mission. The campaign can branch: win a mission both ways and both paths stay open, while Next Mission follows your latest win."],
		["Missions", "Other nations can be dormant, sworn friends, neutrals or enemies, strike on their own schedule or together, come to your help, and answer a flirt or a growl in their own words."],
		["Map", "An outpost going up shows the same roped-off building site as any other building."],
		["Codex links", "Letters right after a link are part of it: [[Wayfinder]]s is all gold. A plural finds its entry too."]]},
	{"v": "Godot 0.47.5", "date": "December 27, 2026", "items": [
		["Sound", "Victory has its own theme for each race, \"Banners High\": brass for the Realmlings, drums for the Swamplings, harps for the Woodlings."],
		["Sound", "A new war horn when a war starts: one long call. The first galloping horse is back for cavalry."]]},
	{"v": "Godot 0.47.4", "date": "December 27, 2026", "items": [
		["Sound", "The Ogres' old grunts are gone: they speak with their own voice lines."]]},
	{"v": "Godot 0.47.3", "date": "December 27, 2026", "items": [
		["Relics", "What a Bandit Gang carried now drops in a chest where it fell, and only a scouting unit can pick it up; its quest starts then. With a Reliquary that has room, it still goes straight in. Armies no longer carry relics."],
		["Reliquary", "Drag a relic to another slot to move it (two relics trade places)."],
		["Reliquary", "Right-click a relic to send it to another of your Reliquaries with an empty slot. It takes 10 seconds, and then that Reliquary can't send another for 60 seconds."],
		["Campaigns", "The Victory card's button leads to the next mission. A campaign whose first mission you haven't won starts with that mission at once."],
		["Menus", "Every menu's Back button is an arrow at the bottom left."],
		["Tooltips", "The name of what you point at is in bold, apart from the words about it."],
		["Dialog", "The words' outline is no longer cut off on the left side."]]},
	{"v": "Godot 0.47.2", "date": "December 27, 2026", "items": [
		["Campaigns", "A mission you haven't reached yet isn't in the list at all until the one before it is won."]]},
	{"v": "Godot 0.47.1", "date": "December 27, 2026", "items": [
		["Campaigns", "A campaign's page has only its name and flags on top, the flags on either side of the name's box. Mission buttons are small, with the name on the left, and the back arrow is at the bottom left."],
		["Custom Game", "Only the race you pick wears its colors; the others are plain."]]},
	{"v": "Godot 0.47.0", "date": "December 27, 2026", "items": [
		["Campaigns", "The Campaign page shows a campaign for each race: Flight from Aeternus (Realmlings), The Blackmurk Consolidation (Swamplings) and Our Lady of Victory (Woodlings); the last two come later."],
		["Flight from Aeternus", "The Realmling campaign has its own page: a button for each mission with its name, and a click plays it. The next mission's name stays hidden until the one before it is won."],
		["Campaigns", "A mission counts as won the moment its victory is reached, so leaving the game before the Victory card still opens the next one."],
		["Custom Game", "The race buttons wear each race's colors: gold on blue, brown on green, green on violet."]]},
	{"v": "Godot 0.46.5", "date": "December 27, 2026", "items": [
		["Editor", "New trigger causes: Bandits left on the map (gangs, monsters or both; at most 0 means none left), Bandits destroyed in a province (picked on the map; by anyone), and Carries (a relic in a scouting unit's pack, as a Wayfinder's). Has in the Reliquary still counts only what is in a Reliquary."]]},
	{"v": "Godot 0.46.4", "date": "December 27, 2026", "items": [
		["Mission briefings", "Briefings have their own music, \"Council of War\": the harp and drums of the game's music, slower, deeper and muffled, looping."]]},
	{"v": "Godot 0.46.3", "date": "December 27, 2026", "items": [
		["Mission briefings", "Each line now waits for you to read it: any key or a click brings the next (\"Press any key to continue\"). Your leader is the one on the left in the editor's Preview too (the first leader ticked). Speakers make the talking sound; the narrator is silent. The briefing can have its own music."]]},
	{"v": "Godot 0.46.2", "date": "December 27, 2026", "items": [
		["Codex links", "What people say in messages and briefings can link to the Codex: [[Reliquary]] shows Reliquary in gold, and a click opens the Codex at that entry ([[Reliquary|a Reliquary]] shows other words)."]]},
	{"v": "Godot 0.46.1", "date": "December 27, 2026", "items": [
		["Mission briefings", "An Exit button (or Escape) goes back to the main menu without starting the level. After the last line, its speaker and words stay up until Start."]]},
	{"v": "Godot 0.46.0", "date": "December 27, 2026", "items": [
		["Mission briefings", "A scenario can open with a briefing in the style of StarCraft's: a background picture, your leader on the left, whoever speaks to you on the right (only while they speak), their words typed out in the middle in their color with the talking sound, the objectives in the lower left, Replay and Start in the lower right. Lines follow one another on their own; a click or Space hurries a line, Enter starts."],
		["Map intro", "Before the briefing, a map picture can be revealed slowly out of the dark from where you are, with a glowing marker on your position. A click shows it all, the next goes on."],
		["Briefing Editor", "A developer-only editor for the briefings (the Scenario Editor's Briefing Editor button, or --briefing): background, map intro and marker, objectives, and who says what, in order. Preview plays it."],
		["Scenario Editor", "Expand makes the editor's panel fill the screen with larger text, easier to read; Shrink (or picking a map tool) gives the map back. Test Play shows the briefing with a Skip."]]},
	{"v": "Godot 0.45.12", "date": "December 26, 2026", "items": [
		["Editor", "Triggers open in their own big window with a tab for each trigger: its name and how it fires on top, its causes (When) and effects (Then) side by side, Copy and Remove. The Triggers tab lists every trigger in a line with Open. The window steps aside while you pick a province."]]},
	{"v": "Godot 0.45.11", "date": "December 26, 2026", "items": [
		["Dialog", "A new talking sound: a soft, flat, higher hum of syllables, played quieter than the other sounds."],
		["Voices", "Daniel's smoothed Mason, Infantry and Wayfinder voice lines."]]},
	{"v": "Godot 0.45.10", "date": "December 26, 2026", "items": [
		["Dialog", "The talking tick is gone: a speaker now mumbles soft, muffled cartoon syllables as their words come, quiet and a little varied, lower for men."]]},
	{"v": "Godot 0.45.9", "date": "December 26, 2026", "items": [
		["Dialog", "A speaker's words come twice as fast (a letter every 0.025 seconds) with a soft telegraph tick, lower for men and higher for women."]]},
	{"v": "Godot 0.45.8", "date": "December 26, 2026", "items": [
		["Bandits", "A province explored by a building or tower going up beside it shows the Bandit Gangs and monsters in it, in every game."],
		["Caches", "Every game buries about 20 caches of 50, 100 or 250 gold, wood or food (fewer on smaller maps). Survey to find one and dig it up with a scouting unit. Digging one up shows \"We have discovered a cache of ...\"."],
		["Treasure", "Surveying a desert no longer turns up Forgotten Treasure: the caches take its place."],
		["Dialog", "A speaker's words come one letter at a time, one every 0.05 seconds."]]},
	{"v": "Godot 0.45.7", "date": "December 26, 2026", "items": [
		["Dialog", "A speaker's words are in the color of the nation they lead (black for a black nation, teal for a teal one); a very dark color gets a light outline so it can be read. A leader who leads no nation in the level keeps their own color."]]},
	{"v": "Godot 0.45.6", "date": "December 26, 2026", "items": [
		["Dialog", "Captain Anders speaks in red."]]},
	{"v": "Godot 0.45.5", "date": "December 26, 2026", "items": [
		["Dialog", "A speaker's portrait stands down the left side of the box, its full height, and their words have a heavier black outline."]]},
	{"v": "Godot 0.45.4", "date": "December 26, 2026", "items": [
		["Clouds", "On a smaller map the drifting clouds come only as far out as they would on a full 199-province map."],
		["Quest Log", "A scenario's Main quests and Side quests are listed in the Quest Log; click one for its text."],
		["Dialog", "A speaker's words come one word at a time, bold in their own color (Ensign and Captain Martin blue, Captain Anders orange) with a thin black outline. A click shows the rest at once."]]},
	{"v": "Godot 0.45.3", "date": "December 26, 2026", "items": [
		["Bandits", "A scenario's Bandit Gangs look like the soldiers chosen for them."]]},
	{"v": "Godot 0.45.2", "date": "December 26, 2026", "items": [
		["Bandits", "Bandit Gangs of any race's soldiers look like them (no more black dots). An army that beats a gang carrying a relic picks it up when no Reliquary has room."],
		["Scenario editor", "Hidden Gold Deposits can be placed, with or without the game's own."]]},
	{"v": "Godot 0.45.1", "date": "December 26, 2026", "items": [
		["Scenario editor", "All research on one screen, with buttons to shut away or give whole groups (Military, each school of magic). Bandit Gangs can be placed with the soldiers you choose and something to drop. Dig sites can be placed, holding a relic, resources or research."],
		["Campaign", "A first campaign quest: the Bandits' Map, in three pieces carried by bandits, leading to a hoard of 1000 gold."]]},
	{"v": "Godot 0.45.0", "date": "December 26, 2026", "items": [
		["Scenario editor", "A scenario can shut research away from a player, schools of magic included. Nations' emblem colors can be chosen."],
		["Campaign", "Three campaign leaders for the Realmlings: Ensign Martin, Captain Martin and Captain Anders."]]},
	{"v": "Godot 0.44.18", "date": "December 25, 2026", "items": [
		["Exploring", "Wayfinders, Striders and Scouts may be sent into a province with bandits or a monster: they explore it and run straight back."]]},
	{"v": "Godot 0.44.17", "date": "December 25, 2026", "items": [
		["Voices", "A Druid, Mage or Warlock travelling on its own (like Eliwen's first Druid) now speaks with its own voice, not the infantry's."]]},
	{"v": "Godot 0.44.16", "date": "December 25, 2026", "items": [
		["Voices", "Champions and Ogres march off like infantry when you send them."]]},
	{"v": "Godot 0.44.15", "date": "December 25, 2026", "items": [
		["Notices", "No more banners saying Grave Robbing, Interdimensional Trading or the Sacred Pyre is ready."]]},
	{"v": "Godot 0.44.14", "date": "December 25, 2026", "items": [
		["Voices", "Champions and Protectors call you Milord or Milady, by your leader."]]},
	{"v": "Godot 0.44.13", "date": "December 25, 2026", "items": [
		["Sound", "A new, fuller battle din plays while your battles are on screen."]]},
	{"v": "Godot 0.44.12", "date": "December 25, 2026", "items": [
		["Sound", "The old sound effects are kept, so the game can go back to them."]]},
	{"v": "Godot 0.44.11", "date": "December 25, 2026", "items": [
		["Voices", "Architects speak too. Riders answer like Footmen when selected, and their horses gallop off when you send them."]]},
	{"v": "Godot 0.44.10", "date": "December 25, 2026", "items": [
		["Voices", "The magical note is fainter: a soft sparkle for Mages, a bubbling brew for Warlocks, a flute note for Druids."],
		["Sound", "All sound effects and voices evened out, so none is much louder than the rest: alarms and fanfares a little above unit sounds, battle clashes and hammering below."]]},
	{"v": "Godot 0.44.9", "date": "December 25, 2026", "items": [
		["Voices", "Mages, Warlocks and Druids speak over a magical note."]]},
	{"v": "Godot 0.44.8", "date": "December 25, 2026", "items": [
		["Voices", "Units speak when you select them and when you send them off, a different take each time: Wayfinders, Striders and Scouts, Masons and Wrights, Mages, Warlocks and Druids, Footmen, Berserkers and Protectors, Champions and Ogres."]]},
	{"v": "Godot 0.44.7", "date": "December 24, 2026", "items": [
		["Sound", "Ogre armies have their own voice when you select them and when you send them off."]]},
	{"v": "Godot 0.44.6", "date": "December 24, 2026", "items": [
		["Sound", "Cavalry gallop off when you order them to move."]]},
	{"v": "Godot 0.44.5", "date": "December 24, 2026", "items": [
		["Sound", "A war horn sounds when a war starts."]]},
	{"v": "Godot 0.44.4", "date": "December 24, 2026", "items": [
		["Orders", "When an army can't reach a province, the message says why: the province isn't explored, its nation doesn't let you in, a gate won't open for you, unexplored land is in the way, or mountains, tree lines or water cut it off."]]},
	{"v": "Godot 0.44.3", "date": "December 24, 2026", "items": [
		["Main menu", "A stray brown smudge beside the dwarf at the campfire is gone."]]},
	{"v": "Godot 0.44.2", "date": "December 23, 2026", "items": [
		["Peace terms", "Disband Alliances is grayed out when the enemy has no alliances."],
		["Map", "A new button by the minimap shades every province in its owner's color. Haunted provinces show the Haunt icon with a ring for the time left."],
		["Windows", "The Capture All Crowns line (and the other objectives) no longer shows over the Diplomacy, Quest Log and other windows."],
		["New game", "The race picker highlights the chosen race: Realmlings blue, Woodlings purple, Swamplings green."],
		["Upkeep", "Champions eat 6 food, Ogres 5, Riders 4. Hisola, Taal and Cerathon each take 1 off their units' upkeep."],
		["Army Manager", "Soldiers on their way to join an army aren't in the outliner or selectable until they join, and they join an army battering a wall."],
		["Codex", "Farm, Lumber Mill and Gold Mine have their entries."],
		["Risen Dead", "Risen Realmlings have forest-green skin, risen Swamplings and Ogres blackish brown."]]},
	{"v": "Godot 0.44.1", "date": "December 23, 2026", "items": [
		["Grave Robbing", "Always called Grave Robbing, with its shovel icon (Death Taxes and Charon's Riches are its upgrades). Each Mage or Warlock has his own 3-minute cooldown."],
		["Interdimensional Trading", "Each Mage has his own 3-minute cooldown."],
		["Sacred Pyre", "Each Warlock has his own 3-minute cooldown."],
		["Harvest", "While it is channeled, every Farm also gives 3, 4 or 5 gold (by its level). Several Mages or Druids may channel it at once, each adding that gold again."]]},
	{"v": "Godot 0.44.0", "date": "December 23, 2026", "items": [
		["Map", "Rivers flow into lakes and the sea with no black edge; a lake is one water, no lines between its parts. Tree lines with a Forest Path in them stay after loading a game."],
		["Mana", "The Mana button shows the mana icon, the mana in blue under it, and a cooldown sweep until mana is full."],
		["Forest Path", "Costs 100 mana and shows its research picture."],
		["Walls and gates", "Masons build walls only on the borders of their own forts. Allies may pass through your gates. Enemy workers can no longer be given orders."],
		["Armies", "Armies may build bridges into unexplored land. Armies are no longer pulled back to the barracks. Retreat opens after 15 seconds of battle. Shift-click armies in the outliner to select several."],
		["Battles", "Soldiers lunge only when they strike. Garrison soldiers wear their own gear. Risen Dead look like ghouls and Army of Death / Risen Dead can be turned on or off. The bear's health bar is back. Armies at a wall are seen and heard hitting it."],
		["Other", "Sacred Pyre has its pyre art. The Retrofit menu updates each payday. The Thug Den notice counts Thugs in training. Dungeon ransoms skip allies. The star-fell notice and the Players box have a close X. No more \"Paused \" with nothing after it."]]},
	{"v": "Godot 0.43.5", "date": "December 23, 2026", "items": [
		["Flanking", "New research for every race. Flanking (Military I, 100): melee soldiers strike any enemy up to 2 places to either side of the one across from them. Enhanced Flanking (Military II, 150, needs Flanking): up to 3. The nearest enemy is still struck first."]]},
	{"v": "Godot 0.43.4", "date": "December 23, 2026", "items": [
		["Codex", "A Codex button (an oxblood book) under the Quest Log opens the Codex."]]},
	{"v": "Godot 0.43.3", "date": "December 22, 2026", "items": [
		["Take Shelter!", "The button works again (it did nothing)."],
		["Rock Armor", "In battle its stones circle every soldier of the army until it breaks."],
		["Exploring", "An army may go into unexplored land only where it is the land of a nation it is at war with, or unclaimed land next to its own nation's land or next to the land of a nation it is at war with."]]},
	{"v": "Godot 0.43.2", "date": "December 22, 2026", "items": [
		["Fixes", "An army sent to rest or retrofit stays at the Barracks (it walked back and forth). Archers, crossbowmen and slingers are never retrofitted: they stay as they are. A monster in battle is drawn once (it showed twice). A battle shows its lines from the first moment (the old melee flashed first). Rock Armor circles the army's battle line."],
		["Army switches", "Charge! shows only for an army with Riders, Set Pikes only with spearmen, Ogre Crush! only with Ogres."]]},
	{"v": "Godot 0.43.1", "date": "December 22, 2026", "items": [
		["Battles", "Every soldier in a battle line has a health bar over his head: green, yellow below half, red below a quarter."]]},
	{"v": "Godot 0.43.0", "date": "December 22, 2026", "items": [
		["Combat overhaul", "Battles are fought soldier by soldier. Each side stands in a line 12 wide; every soldier strikes the enemy across from him, or one on a diagonal, and the rest wait in reserve to step into a gap. Archers, crossbowmen, slingers and Mages shoot from a back row at a random enemy in the front line; melee soldiers in the back deal nothing."],
		["Blows", "Critical blows (10% for every weapon, 15% for axes) land twice as hard. Armor stops 90% of what it used to. Swords parry (20%: half the blow). Shields block by the attacker's weapon tier (a Tower Shield 30% against Tier I down to 5% against Tier IV; 25% against arrows; never Mages). Thrusting swords with Crushing Blows riposte (5%): the attacker is stunned and struck back at once."],
		["Strength and prices", "Riders strike with 1.3 times their attack and cost 180 gold; Ogres 1.5 times, 200 gold; Champions 350 gold. Friesians and Bloodknuckle Ogres cost 75 gold, Percherons and Leviathans 100. Swampfeet Ogres run as fast as a Rouncey."],
		["New research", "Charge! (Realmlings, Military I, needs the Stable): Riders charge on the first round and every 10th, three times as hard. Set Pikes (everyone, Military I): spearmen strike a charging rider first, three times as hard. Ogre Crush! (Swamplings, Military I, needs the Ogre Cave): every 5th round each Ogre smashes three, 75% each. Each is a switch on the army's card. Enhanced Garrisons (Government II)."],
		["Garrisons", "A fort holds 1 soldier, the capital 2, each development 1 more (Enhanced Garrisons: 3 more in a fort, 4 in the capital), in your best gear. They fight in the front line in their province, and an enemy must beat them before taking it. One more joins every 6 paydays; occupation empties them. Shown on F of the fort's and capital's card."],
		["Fallen soldiers", "Soldiers who fall are downed: after a victory about half get up again (more with Rock Armor, fewer against a Curse or when outnumbered 2 to 1). A retreat saves everyone still standing and leaves the downed behind."],
		["Allies and bosses", "Allies fight in one line; a third nation at war with both waits and then fights the victor. Bosses fight by their own patterns (fire breath, stomps, swipes, swarms, raised dead, explosions); the Blue Dragon has 3,500 health and the Gold Dragon 4,000."],
		["Healing", "An army heals at a Barracks only within reach of it (one sent to rest walks there), and anywhere in its own fort's or capital's province at a quarter of the rate. Retrofits happen beside the Barracks."]]},
	{"v": "Godot 0.42.9", "date": "December 22, 2026", "items": [
		["Cooldowns", "A command on cooldown darkens, and a lit wedge sweeps round its icon until it is ready again, then flashes (in place of the orange bar). Every spell with a cooldown, Purchase Wood and Food, the Raids, the Spell Books' spells and the Winged Slippers."]]},
	{"v": "Godot 0.42.8", "date": "December 21, 2026", "items": [
		["Walls", "Woodling stone walls have towers again, in the Woodlings' white stone."]]},
	{"v": "Godot 0.42.7", "date": "December 21, 2026", "items": [
		["New art", "Take Shelter!, All Clear!, Purchase Wood and Food (Wood and Food Raids for Swamplings), Riptide, Axe Mastery, Swift Ogres, Advanced Warfare and the province limit have new pictures."],
		["Walls", "Woodlings build living-wood palisades and white stone walls with an arched gate; Swamplings build crooked log palisades and bone-spiked walls."],
		["Battles", "Archers, crossbowmen and slingers shoot arrows, bolts and stones; bosses breathe fire and frost, hurl fireballs, stomp and slash (stand-ins until their own art)."],
		["Effects", "Riptide crashes onto the wall as a great wave; Rock Armor's stones circle the whole army."],
		["Victory", "Each race has its own victory picture."],
		["Fallen soldiers", "Soldiers falling in battle keep their armor and their nation's colors."]]},
	{"v": "Godot 0.42.6", "date": "December 20, 2026", "items": [
		["Nation colors", "Swampling soldiers' vests and loincloths and Ogres' loincloths wear the nation's colors, under their armor."]]},
	{"v": "Godot 0.42.5", "date": "December 20, 2026", "items": [
		["Nation colors", "Every Mage's robe (and the Realmling Mage's hat) wears the nation's colors, walking and casting, the Swampling Warlock too; Realmling soldiers in mail get their own helmet colors; every nation color is now full strength over the art's shading."]]},
	{"v": "Godot 0.42.4", "date": "December 20, 2026", "items": [
		["Villagers", "Realmling, Swampling and Woodling villagers walk with new steps in between (four frames; the Swamplings had three)."],
		["Nation colors", "Woodling Mithril armor keeps its own color over the nation's colors."]]},
	{"v": "Godot 0.42.3", "date": "December 20, 2026", "items": [
		["Nation colors", "Armies wear their nation's colors: Realmling helmets and the Rider's helm, the Mage's hat, the Champion's cape, Woodling hair and leggings, the Woodling Mage's staff crystals, and Ogre and Swampling eyes, on the map, in battles, in the Armory and on unit buttons."],
		["Flags", "Four flag emblems redrawn without the glitchy white patches (claw, shield, tooth, spiral)."]]},
	{"v": "Godot 0.42.2", "date": "December 18, 2026", "items": [
		["Bug fix", "A rare roll of exactly 1 could pick past the end of a list (first seen sending a bandit gang to a patrol point that wasn't there, then an error every frame). Rolls now stay below 1."],
		["Difficult AI", "Builds its Forge right after its Barracks, weighs weapon and armor research higher and researches two military techs at a time when it can, so it reaches Tier II weapons sooner."],
		["Difficult AI", "Retrofits soldiers of older designs to its newest design of the same weapon family while the army waits at one of its Barracks, keeping a gold reserve (twice as much at war). Moving or fighting cancels it with a refund."]]},
	{"v": "Godot 0.42.1", "date": "December 17, 2026", "items": [
		["Bosses", "A boss in a battle no longer has a stray Realmling soldier fighting beside it: it fights as itself."]]},
	{"v": "Godot 0.42.0", "date": "December 17, 2026", "items": [
		["Bandits", "Bandit Gangs come as Realmlings (swords), Swamplings (axes) or Woodlings (their swords), a third each. They fight the same."],
		["Army Manager", "Recurring order: tick it and the order is placed again each time it finishes, as soon as you can afford it and your food income stays above 0 with the new soldiers (one recurring order at a time). Orders can also join an army instead of gathering in a province: the soldiers follow it and merge into it (only armies every Barracks can reach are offered; if it's gone, they stop where they are)."],
		["Advanced Warfare", "Military Tier III (400): declare war on any nation, bordering or not. Raid Reliquary takes every relic. New peace terms at +100 warscore: Take Treasury (all their gold, wood and food) and Disband Alliances (their alliances end, and they make none until the truce is over). Computer nations research it too."],
		["Wars", "No limit on how many nations can be at war with you, or with each other."],
		["Outliner", "Select Capital at the top of the Workers tab; free Masons (Wrights, Architects) out of all at the top of the Provinces tab."],
		["Country Breakdown", "Explored: provinces you have explored out of all."],
		["Marketplace", "Purchase Wood Surplus and Purchase Food Surplus (Government Tier II, 60 each, need the Marketplace): 300 gold for 100 wood or food, once a minute between them. Swamplings: Wood Raid and Food Raid at a Thug Den: 100 gold for each Thug inside, 50 back for each."],
		["Grand Elemental", "A bar over it drains through its 2 minutes (over a caster's mana in an army). On its own it can Riptide: crash into the wall toward a neighboring enemy province, breaking it whatever its health, and be gone."],
		["Take Shelter!", "Wayfinders and Masons standing in your own fort or capital can go inside: hidden and safe until All Clear! on its card lets everyone out. If the province is occupied they are killed; if it changes hands in a peace, they walk home."],
		["Research", "Each fully developed province takes one province off the count that makes research dearer (never below the base cost)."],
		["Sieges", "An army besieges at its full pace within 150 of the outpost, fort or capital; standing off farther away in the same province, it takes twice as long."]]},
	{"v": "Godot 0.41.2", "date": "December 17, 2026", "items": [
		["Barracks", "Pages of designs: Previous on I, Next on O, 10 designs a page. The unit in training is on U, with +1, +2... in its corner for each unit queued behind it. Ogre Caves, Mage Towers and Thug Dens show their queue the same way."]]},
	{"v": "Godot 0.41.1", "date": "December 17, 2026", "items": [
		["Quest Log", "Opens right under its button, the quest's page beside it at the same height."],
		["Spells", "The mana cost in each spell's corner is twice the size, with a bigger mana icon."]]},
	{"v": "Godot 0.41.0", "date": "December 17, 2026", "items": [
		["Diplomacy", "The directory stays at the left of the screen, so it no longer jumps when a nation's page opens. Each nation's row shows the time left on your truce."],
		["Quest Log", "Laid out like Diplomacy: the list of quests at the left; click one and its page (relics and texts) opens beside it."],
		["Masons", "Walls are listed by the neighbouring province's name. Roads are built from the Mason's command card only (no longer from the province screen)."],
		["Command cards", "A Forge's upgrade is on R. The Thug Den's places start on the second row. A Barracks (and an Ogre Cave) has an Army Manager button. Casters' cards have a mana key (the most mana among those selected), and every spell shows its mana cost in its corner."],
		["Roster", "Casters show their mana: a lone caster in blue on the right, an army's after its soldiers."],
		["Army Manager", "The Army Training Order is now the Army Manager."]]},
	{"v": "Godot 0.40.1", "date": "December 17, 2026", "items": [
		["Flags", "One War flag and one Peace flag at most: each lists all the news of its kind, and dismissing it clears them all."],
		["Tear down", "A Barracks, Mage Tower, Ogre Cave or Thug Den always has its Tear down button in the bottom-right corner (a full card could push it off); the queue there shows 3, with how many more."]]},
	{"v": "Godot 0.40.0", "date": "December 16, 2026", "items": [
		["Crops", "Each race grows its own again: Realmlings Corn, Wheat and Straw; Swamplings Oyster Mushrooms, Truffles and Fungal Threads; Woodlings Apples, Pomegranates and Willow. The Woodlings' Farm is an Orchard."],
		["Messages", "Other nations' armies no longer report that they can't retreat. A Wayfinder scared off by a monster says what it was. \"An Architect\" (and an Ogre, an Orchard)."],
		["Bandits", "A gang or monster that turns up in a province you have explored is marked there at once and seen moving about."],
		["Sieges", "A siege pauses while your besiegers are still there: an army coming to fight them no longer wipes the progress. Forts take 30% longer to occupy than outposts, capitals 50% longer than before."],
		["Walls", "Rebuild walls also repairs damaged walls to full health (wood for the damage, up to 50 a wall)."],
		["Underground Passage", "A tunnel shows the Underground Passage's icon on the map. Tunnels and forest paths open from any province the caster stands in."],
		["Development", "One province develops at a time."],
		["Buildings", "The Barracks, Mage Tower, Ogre Cave and Thug Den have a Tear down button; what they were training is paid back. Buildings going up stand on their platform again. The build menu on a plot updates every payday."],
		["Gates", "Gates open for nations you have a truce with."],
		["Victory", "Boss Rush lists each boss and the nation that slew it; one nation slaying all three wins an Ultimate Victory. Treasure Hunt: 3 of the 17 map pieces lie where the bosses stand, and the box shows the Leading Nation's count on its own line."],
		["Forts", "Every Conquered Capital you hold adds 1 to your fort limit."],
		["Casters", "A newly researched staff, wand, shield or skull is put on your casters: a staff over a staff, a wand over a wand. A lone caster's Shockwave is on F."],
		["Research", "Abandon Magic School is red and last in the list."],
		["Art", "Bastard Swords, Ogre Breeding, Ogre Training, Swift Ogres and the Swampling Tempered Armor have the right icons. Stray weapon pieces removed from 22 frames of the walk art. Notification flags hang still."]]},
	{"v": "Godot 0.39.0", "date": "December 16, 2026", "items": [
		["Crushing Blows", "The army button switches it on and off again (the order never reached the game)."],
		["Wayfinders", "A Wayfinder who walks into a boss's province is killed. One who runs into a monster or a bandit gang turns back and gets away."],
		["Capitals", "Computer nations (and other players) start on their race's home terrain whenever any is free (they needed 8 free provinces of it). When none is, the capital and the 3 provinces closest to it become home terrain; unique and boss provinces never change."],
		["Underground Passage", "Opens from a province you occupy or that nobody holds, as well as your own."],
		["Army Training Orders", "Swamplings' Ogre Caves train Ogres for orders, with or without a Barracks."],
		["Occupation", "When a province is occupied, everything its buildings were training is cancelled and refunded, and nothing is trained there until it is freed."],
		["Spiked Walls", "A Swampling wall grows spiked while it is built (it showed stone), and its messages say Spiked wall."],
		["Art", "Battles show soldiers in their hand-drawn art (standing, lunging with each blow). The Shockwave's rings are whole: each frame held parts of two. The Mason by the campfire no longer flickers at the elbow."]]},
	{"v": "Godot 0.38.3", "date": "December 16, 2026", "items": [
		["Leaders", "Every building a leader starts with costs no upkeep while you hold it (so does the Reliquary that Capture All Crowns and Treasure Hunt start you with). Leaders whose start ate more food than it grew get Farms: Paladomis and Cormac two, Marl, Zariel and Alathandrious one. Starting food: Paladomis +3, Cormac +5, Marl +3, Zariel +3, Alathandrious +4."]]},
	{"v": "Godot 0.38.2", "date": "December 16, 2026", "items": [
		["Armory", "Freak Man's Bone Regalia (Woodlings) is centered by its chest, not its outline: its right shoulder plate is drawn wider than the left, so 0.38.1 still left the chest off to the left."]]},
	{"v": "Godot 0.38.1", "date": "December 16, 2026", "items": [
		["Armory", "The Woodlings' Freak Man's Bone Regalia picture sits in the middle of its tile (it was drawn off to the left)."]]},
	{"v": "Godot 0.38.0", "date": "December 16, 2026", "items": [
		["War Exhaustion", "Only refusing a computer nation's demand for provinces starts it (another player's demand no longer does). It rises by 1 every payday up to 10, and each point costs a third of what that enemy occupies of yours (an outpost 1, a fort 5, your capital 10) in each of gold, wood and food every payday: a small nation with its capital, a fort and 3 outposts occupied pays 6 of each a point, up to 60. Fight their warscore back down to 0 and it is gone."],
		["Legendary armor", "Yenny's Beastleather, Freak Man's Bone Regalia and Siegebreaker Runeplate have gold tiles in the Armory, with their whole names on two lines."]]},
	{"v": "Godot 0.37.2", "date": "December 13, 2026", "items": [
		["Barter", "A picked relic's check mark is green with a dark outline, so it stands out from the card."]]},
	{"v": "Godot 0.37.1", "date": "December 13, 2026", "items": [
		["Builders' names", "The province panel, the plot menu and the building messages call a Swampling builder a Wright and a Woodling builder an Architect: \"No free Wright\", \"Wright on the way\", \"The Architect must stand next door\" and so on."],
		["Barter", "A picked relic's check mark sits inside its card again, no longer hidden under the card beside it."]]},
	{"v": "Godot 0.37.0", "date": "December 13, 2026", "items": [
		["Crushing Blows", "The Woodlings' One-Handed and Two-Handed grips are gone from the Armory. Instead every Woodling army has a Crushing Blows switch on its command card: on, it lands heavy blows every other round (125% damage over time). Champions can always fight this way; Protectors once Crushing Blows (the old Two-Handed Grip technology) is researched. Paladomis' bleeding works for Protectors using Crushing Blows."],
		["Allies", "Alliances with a human player have no limit: you can have as many allies as you like, and a computer nation that already has an ally can still ally with you."],
		["Diplomacy", "Diplomacy is a directory: each nation's flag, leader, name, its opinion of you (green or red) and an icon when you are allies, proclaimed enemies or at war. Click a nation and its panel opens to the right with everything you know and every action; click another nation to switch."],
		["Barter", "Barter can trade a province, one each way, picked from a list of the provinces that border the other nation (not a capital). The Barter screen and button show a stack of coins."],
		["Magical Barriers", "Two new Tier III technologies (400 points each): Magical Fort Barriers (Government) stops other nations' arcane Mages teleporting into your provinces with a Fort or your capital, and Magical Mage Tower Barriers (Magic; Grove or Warlock Tower Barriers for Woodlings and Swamplings) does the same for provinces with a magic tower. An occupied province has no barrier."],
		["Research", "The Marketplace (Bazaar, Thug Den) is on offer from the start and stays on offer until it is researched. Woodlings start with Ornate I armor; Ornate II and up are researched as before. Champion Weaponsmithing shows the Ancient Hammer and Wrathful Spear, Champion Ornate Weaponsmithing the Oblivion Blade."],
		["Interdimensional Trading", "The spell keeps its name and picture at every rank: the Stockmarket and the Planar Bazaar are its upgrades."],
		["Main menu", "The game fades in at start-up; the campfire no longer jumps up and down (its sparks still drift up); the volcano's lava glows; the version line is just the version. The Multiplayer page picks your profile (or makes a new one) where the name box was."],
		["Fixes", "A Scout's \"explore the land in between first\" message showed when the way in was blocked by bandits, a monster or a closed border: it now says which. The plot menu said \"No free Mason\" for Woodlings (now Architect). A fully upgraded building's upgrade button is simply empty. The province panel no longer jumps every second while the province develops. Champions are Heavy Infantry in the Army Training Order."]]},
	{"v": "Godot 0.36.1", "date": "December 13, 2026", "items": [
		["Loading screens", "The Realmling, Swampling and Woodling loading screens are new, sharper pictures."]]},
	{"v": "Godot 0.36.0", "date": "December 13, 2026", "items": [
		["Profiles", "No more Default profile: Single Player and Multiplayer ask you to make one first, and it keeps whatever you set on the main menu. The Profiles page is a list to pick from with Select and Delete (which asks first), and New Profile opens a window of its own."],
		["Multiplayer name", "Your multiplayer name is your profile's name."],
		["Train buttons", "A Barracks' and Stable's train buttons show each design in its own armor, weapon and shield."],
		["Riders", "Riders stand at full size in their armies, as tall as they were drawn."],
		["Main menu", "The version line sits lower, under a line for the game's maker."],
		["Spelling", "Color and armor are spelled the American way everywhere."]]},
	{"v": "Godot 0.35.2", "date": "December 13, 2026", "items": [
		["Fix", "Starting a game after switching or making a profile raised an error (\"Invalid assignment ... previously freed\")."]]},
	{"v": "Godot 0.35.0", "date": "December 13, 2026", "items": [
		["Woodling outposts", "A new look: a mossy stump watchtower with a lantern, the beginning of the tree fort it grows into."],
		["Fireshock", "The Swamplings' Warlocks hurl a real fireball: it arcs through the air, grows, bursts on the enemy and drifts off as smoke."],
		["New pictures", "Hidden Gold Deposits are marked with a pick over a seam of gold, mana with a blue star, and the Coins of the Fallen Masters are golden coins."],
		["Oasis and Heart of the Forest", "Drawn a little smaller."],
		["Codex", "Outposts, forts and capitals, mana, Hidden Gold Deposits and the Fireshock have entries, with their pictures."]]},
	{"v": "Godot 0.34.1", "date": "December 13, 2026", "items": [
		["Swampling axes", "Swamplings walking toward you now carry the right axe: the war axe is the great double-headed one, the battle axe the single-bladed one."]]},
	{"v": "Godot 0.34.0", "date": "December 13, 2026", "items": [
		["Hand-drawn soldiers", "Every soldier now walks in hand-drawn art: Realmlings, Riders, Swamplings, Ogres, Woodlings and Champions, in each armor, with every weapon and shield drawn into the walk instead of pasted on."],
		["Armor and mounts", "Chain and plate (and the other races' armors) are drawn suits, not recolored vests; each horse has its own look, and Bloodknuckle and Leviathan Ogres their red and blue skins."],
		["Shields", "Shields stay on the back when soldiers walk away, and weapons are always held in front of them."],
		["Bigger Riders", "Riders are a little larger, to stand out beside the infantry."]]},
	{"v": "Godot 0.33.3", "date": "December 10, 2026", "items": [
		["Main menu", "A gold arrow beside your profile's name changes profiles, in place of the word Change."]]},
	{"v": "Godot 0.33.2", "date": "December 10, 2026", "items": [
		["Main menu", "The main page's buttons stand straight on the picture, with no card behind them; the profile line and the version line are gold, and your profile's name is larger. The other pages keep their card."]]},
	{"v": "Godot 0.33.1", "date": "December 10, 2026", "items": [
		["Main menu", "Bold button text; the profile line is as big as the buttons, in capitals and bold; the card is narrower and has a plain gold border."]]},
	{"v": "Godot 0.33.0", "date": "December 10, 2026", "items": [
		["Main menu", "The main menu sits over a new picture: the four Realmlings at their campfire under Death Mountain, the fire flickering and its light dancing on them, while eyes blink in the dark woods."],
		["Logo", "The Realmlings crest and banner stand above the main menu in place of the written title, and the menu's buttons are in capitals."],
		["Start-up", "Realmlings opens on the picture alone; after a few seconds, press any key to bring in the menu."],
		["Menu sound", "The main menu plays a crackling campfire instead of the music (at the sound effects volume); the music comes in when a game starts."]]},
	{"v": "Godot 0.32.0", "date": "December 7, 2026", "items": [
		["Codex", "The in-game menu has a Codex: search any technology, building, unit, monster, boss, relic, artifact, school of magic, leader, terrain, unique place, resource or race, or a province you have explored, and see its picture and what it is in a sentence. Chips narrow it to one kind."],
		["Capture All Crowns", "Wars no longer end in white peace after 20 minutes: they go on until someone makes peace."]]},
	{"v": "Godot 0.31.0", "date": "December 7, 2026", "items": [
		["Join a war", "When your ally is at war, or your proclaimed enemy is at war, a banner tells you, and Diplomacy shows Join the war on that nation (your ally, or any nation fighting your enemy that hasn't proclaimed you its enemy). You fight the foe on their side, as an ally drawn in, until their war ends."]]},
	{"v": "Godot 0.30.0", "date": "December 7, 2026", "items": [
		["Barter", "Diplomacy's Barter button opens its own screen: Offer on the left with your leader, the relics in your Reliquary as cards and your gold, wood and food; Request on the right with theirs. Press cards to put relics in the deal, type the amounts, then Send Offer (or Exit). It says why an offer can't go yet. Offers you receive show their relics as icons."]]},
	{"v": "Godot 0.29.1", "date": "December 7, 2026", "items": [
		["Treasure Hunt", "A war won at 100 warscore lets you Raid Reliquary for every Treasure Map Piece they hold (computers raid too, and go to war for pieces), so the hunt can't stall with the pieces spread out."]]},
	{"v": "Godot 0.29.0", "date": "December 7, 2026", "items": [
		["Victory conditions", "Map Settings (Custom Game and multiplayer) has a Victory choice. Classic: no victory, as before. Timed Game: 1 hour, 90 minutes, then every 30 minutes up to 5 hours; when time runs out every player is ranked by provinces. Capture All Crowns: everyone starts with a Reliquary holding their own crown, anyone may declare war on anyone, and a war won at 100 warscore takes every crown the loser holds; hold most of your rivals' crowns to win (both with 3 players, your one rival with 2). Boss Rush: the game ends when all three bosses are slain; slay one and you win. Treasure Hunt: the only quest; 17 map pieces lie buried, 9 in your Reliquary show where the treasure is, and the first to dig it up wins."],
		["The ending", "Each ends with the campaign's Victory or Defeat card (a Timed Game shows your place and the ranking) and your stats. A box under the buttons on the left shows how the race stands."],
		["Computer nations", "They chase each goal too: crown wars, gathering their armies for a boss, digging for map pieces in their land and land no one holds."]]},
	{"v": "Godot 0.28.3", "date": "December 7, 2026", "items": [
		["Start screen", "A plainer title card on the left of the screen: the title, your profile and the buttons (music and sound are in Settings)."]]},
	{"v": "Godot 0.28.2", "date": "December 7, 2026", "items": [
		["Start screen", "Settings has its own button, and Recorded games are inside it. Load Game (a saved game file) is on the Single Player page. How to play is gone from the start screen (the Tutorial teaches the game)."]]},
	{"v": "Godot 0.28.1", "date": "December 7, 2026", "items": [
		["Start screen", "A Single Player button holds the Campaign, Custom Game (what New Game was), the Challenges and the Tutorial."]]},
	{"v": "Godot 0.28.0", "date": "December 7, 2026", "items": [
		["Campaign and Challenges", "Campaign and Challenges pages (they open once the first missions and challenges are in): pick a mission or a challenge, choose your leader and play. Campaign missions open one after another as you win them; each profile keeps its own wins and best times."]]},
	{"v": "Godot 0.27.0", "date": "December 7, 2026", "items": [
		["Behind the scenes", "Computer nations in a scenario can play by rule sets made for that scenario: how fast they think and grow, who they may go to war with and when, whom they hunt, and how big an army they keep."]]},
	{"v": "Godot 0.26.0", "date": "December 7, 2026", "items": [
		["Behind the scenes", "The scenario editor can reshape the island: move corners, split and merge provinces, make them bigger or smaller, sink land to the sea or into a lake, raise new land, resize the whole island, and draw or remove rivers, with a check that every shape still fits."]]},
	{"v": "Godot 0.25.0", "date": "December 7, 2026", "items": [
		["Behind the scenes", "Scenarios can have quests (main and side), triggers that watch what happens and answer with messages from a leader, spawned armies and buildings, gifts, research, timers, and a Victory or Defeat with the game's stats."]]},
	{"v": "Godot 0.24.0", "date": "December 7, 2026", "items": [
		["Behind the scenes", "The scenario editor can paint terrain and variants, open and close borders, name provinces, place the unique places, and set up the players, their starts, settlements, buildings, armies, research, stock, wars and alliances."]]},
	{"v": "Godot 0.23.0", "date": "December 7, 2026", "items": [
		["Behind the scenes", "A scenario editor for making the coming campaign and challenges (not part of the game you download)."]]},
	{"v": "Godot 0.22.0", "date": "December 6, 2026", "items": [
		["Scenarios (behind the scenes)", "The groundwork for the coming campaign and challenges: scenario files with their own island (20 to 199 provinces, with or without the unique places), starting nations, settlements, buildings, armies, stock, research, wars and alliances, locked province names, and switches for stars, quests, relics, bandit waves, monsters, the boss, ruins and computer diplomacy. A scenario's saved games keep its map."],
		["Computer nations", "Computer nations in a scenario can be told not to make offers or demands."]]},
	{"v": "Godot 0.21.0", "date": "December 6, 2026", "items": [
		["Profiles", "Profile on the start screen, with Change: make, rename, switch and delete profiles. Each keeps its own settings, saved games, recordings and (later) campaign progress; the window's size and full screen belong to the computer. Your files from before move into a profile called Default the first time."],
		["Each race remembers", "Switching race on New Game: Nation brings back what you called that race's nation last time, its leader, color, flag and capital, so a Swampling nation never starts with a Realmling name. A race you haven't played gets a name of its own."],
		["Name your capital", "A Capital box on New Game: Nation: your capital starts with that name (empty: the province keeps its own). In multiplayer each player names their own."],
		["Computer scouts", "Computer nations' Wayfinders keep away from monsters, Bandit Gangs and enemy armies, walk round them, run home when danger comes, and stay away for 5 minutes from where one of theirs was killed (they lost dozens an hour). They also look their own land over for buried relics as they go, not only last."],
		["Rules", "The web game is no longer the reference: every Godot rule change since 0.19 is simply the rule now."]]},
	{"v": "Godot 0.20.0", "date": "December 6, 2026", "items": [
		["Find a province", "A magnifying glass beside the minimap's toggles: type part of a province's name and pick it from the list (or press Enter) to look at it and select it. Only provinces you have explored are listed."],
		["Spy reports", "A spy mission's result opens a pop-up with the nation's flag and leader: what your spies found, or that they were caught."],
		["Falling stars", "A banner counts down the last 10 seconds before a star falls. Once it lands the banner says where; click it to look there (if you have explored it)."],
		["Heart of the Forest", "The Heart of the Forest is always a Fae Forest (Lumber Mills there harvest +3 wood)."],
		["Empires", "A computer nation with 50 or more provinces becomes domineering (Imperialism: −200 opinion of every nation), and every computer nation is Terrified (−200) of any nation, player or computer, with 50 or more."],
		["Retreat", "An army that retreats is locked for 5 seconds (was 10)."],
		["Arcane Scouts", "Arcane Scouts see over walls and through ruins into neighbouring provinces, but not through trees or mountains."],
		["Crossbowmen", "The Barracks trains Crossbowmen directly."],
		["Peace deals", "Choosing provinces on the map tucks the Diplomacy window away: a bar at the top counts your picks, with Take these and Back. Esc goes back to Diplomacy."],
		["Renaming units", "A unit type's new name sticks (it went back to the old one in multiplayer, and a Woodling player saw Realmling names)."],
		["Units", "Champions and Architects face the right way walking toward you. Bastard Swords and Great Swords are no longer held upside down. The computer nations' soldiers are drawn as soldiers (some were black dots)."],
		["Houses", "The houses' roof colors stay on their roofs (they spilled onto walls and trunks)."]]},
	{"v": "Godot 0.19.8", "date": "December 6, 2026", "items": [
		["Animated units", "Every unit is redrawn as pixel art that walks: 8 frames a step, facing down or up the map on the diagonals (the left-hand directions are the right-hand ones mirrored). Soldiers carry their own weapon in their fist: sword, spear, club, axe, bow, crossbow or two weapons for Berserkers; Rangers wear a lighter tunic and the Thug a darker one, with no weapon. Masons swing a hammer while they build, Mages raise their staff while they cast, and the Grand Elemental glides instead of walking. Armies' figures walk out of step with each other."],
		["Armor colors", "A soldier's vest shows his armor: Realmlings wear a blue vest for chain and grey for plate, Swamplings green for wyvernscale and white for dragonbone, Woodlings pale green for mithril and pale pink for ornate. Leather keeps the art's own colors."],
		["Finer ground", "The grass, forest, desert and swamp ground is redrawn with pixels three times smaller, to match the units, and calmer: forests and swamps are only greens and blues."],
		["Text", "Back to the game's own fonts (Alegreya and Cinzel Decorative): the pixel fonts are no longer used, even if they are in assets/fonts."],
		["Weapons in hand", "Soldiers carry the weapons of their Armory design: every weapon, an off-hand weapon (Berserkers and Ogres with two weapons wield both) and the Realmlings' shields. Slingers carry slings. The Bloodknuckle Ogre is red and the Leviathan Ogre blue, like their pictures."],
		["Units look round", "Units no longer bob up and down. One left standing for 5 seconds looks round now and then; given an order, it walks off."],
		["Masons walk to the plot", "A Mason walks to the plot before he starts building, wherever he stood in the province."],
		["Train or upgrade", "A Mage Tower, Grove or Warlock Tower can't train and be upgraded at the same time."],
		["Swamplings", "Swampstriders and Swampwrights are Striders and Wrights. The Warlocks' Shockwave is the Fireshock, with an orange icon. A Barracks always shows its Slinger (it could be pushed off a full card). The Warlock Tower and Warlock Spire showed each other's pictures."],
		["Map", "One thin gold selection ring for everything, and none over a battle. Townsfolk walk round buildings, not over them. Plot buildings stand behind the settlement. Death Mountain's ground is dark ash. Stone walls use the blocky pieces on level borders too. Scouts, Wayfinders and Striders stand as tall as a Mason."],
		["Interface", "The build buttons and menus show each building as it is on the map, and the Swamplings' and Woodlings' buttons the new pictures. Auto Survey and Auto Dig sit on E and R, with framed pictures (Auto Explore a boot); Join army, Detach, Thugs step out and the Grand Elemental have their own pictures. Leader portraits and the minimap have frames. A leader's likes speak his race's words (Ogres, not cavalry)."],
		["Sharper units", "Units are drawn from the art at its full size (it was halved before), so they keep all their detail when you zoom in; they shrink smoothly when you zoom out."],
		["Selection rings", "A selected building's ring lies on the ground behind it, and a selected army has a thin gold ring just round its soldiers (it was a big glowing one)."],
		["Army Training Order", "The window no longer grows off the screen as you add soldiers."],
		["Building pictures", "The build menus, the province panel and the lists show each building as it now looks on the map (they showed the old drawings)."],
		["Notification banners", "Back to the original painted banners."],
		["Building sites", "A building going up is a roped-off building site in its race's style (timber and stone for Realmlings, vines and logs for Woodlings, skulls and sacks for Swamplings), with its progress bar, until it is finished."],
		["Chests", "A chest lies where the Wayfinder who carried it fell. Any nation's Wayfinder, Scout or Strider within 120 of it (a battle's reach) opens it, in or out of that province, with a chime and a banner, and a banner for every quest of yours the relic helps."],
		["Rows", "An army's card has a Rows button again (as in the web game): see who stands in the front and back rows, and order the smaller unit types To front or To back (click the order again to clear it). Ranged soldiers keep the back unless ordered forward; the Mage always stands at the back."],
		["Thug Dens", "A Thug Den's card shows a slot for every place in the den: a Thug in each one taken (click him to let him out), empty slots for the rest. A banner says when a den has room (click it to go there), and with Highwaymen a golden number over a den on a border shows the extra gold its Thugs bring in."],
		["An army's spells", "An army with a Mage has a Spells button (the Mage mid-cast) that turns its card to the Mage's spells, and a Back button (a soldier) that turns it back. Shockwave (Fireshock) is on the same key on both. Spells no longer vanish under Rest, Inspect, Retrofit or Pillage."],
		["Forest paths and tunnels", "Open a path is on the card again: on a Mage's card, and on an army's spell page. Click it, then a neighbouring province across trees or mountains."],
		["Horse and Ogre Breeding", "Horse Breeding (Ogre Breeding, Champion Weaponsmithing) is offered once Building: Stable (or the Ogre Cave, the Hall of Champions) is researched, and Horse Training after it. A requirement in another research tree was never met."],
		["Peace deals", "Choose provinces… in a war's peace terms: pick which of their provinces to demand by clicking them on the map (outlined in red) or from an alphabetical list, with All and None. Each must join your capital through your land or the provinces already picked."],
		["Fort and administration caps", "No more than 11 Forts: Garrison Charters stops being offered there. Expand Administration stops at 8 levels."],
		["Roads", "Roads look like roads again: dirt, then gravel with Gravel Roads, then cobbles with Cobblestone Roads, laid along the road. (They had become a plain tan line.)"],
		["Eyes of the Forest", "An eye with a ring for the time left hangs over the tree border you are watching through."],
		["Bridges", "Bridge Building works: a Mason next to a river (Ctrl+right-click the province across it, or Bridge on his Advanced Buildings page) builds a wooden bridge for 150 gold and 200 wood in 90 s. Anyone may cross it; no wall can be built on it."],
		["Splitting armies", "Split on an army of several kinds asks: in half, or split off every soldier of one kind."],
		["Multiplayer Mages", "Fixed a multiplayer Mage's 3-second spells never finishing for any player but the host."],
		["Lost Armaments", "Once a Lost Armament's weapon or shield is dug up, the rest of its map pieces are gone: dig sites nobody found, chests, and what any nation kept or carried."],
		["Sneak", "Wayfinders, Scouts and Striders have their Sneak button (with Wayfinder Stealth researched): three times slower, hidden from enemy armies."],
		["Occupied provinces", "A province you occupy is in your sight."],
		["Taking provinces", "With +100 warscore and some of the enemy's provinces still unexplored, you take the explored ones (annexing every province needs them all explored). Before, nothing could be taken."],
		["Into the fog", "An army may march one province into unexplored land (next to land you know), such as beyond an enemy's walls that no Wayfinder can pass."],
		["Monsters", "Monsters and bosses show their health. Bosses show the red skull of the lairs instead of a power number, and bounce less (General Sherman least)."],
		["Marching round monsters", "Your armies walk round provinces where they have seen monsters or a Bandit Gang, unless sent there or there is no other way."],
		["Bandit waves", "The gangs that turn up from 30 minutes are 4 Footmen in Chain I armor, and from 60 minutes 6 in Plate I; they grow no bigger."],
		["Lists", "The Army Training Order's rally provinces are in alphabetical order. Retrofit and Split show each kind's picture."],
		["Champions", "Champions face the way they walk (they were mirrored)."],
		["Research finds", "A set piece's research tag shows the research bar's banner of its tree."],
		["Buildings", "Province buildings no longer stand on slabs: their ground lies flat on the map."],
		["Ogre Cave and Hall of Champions", "Their research shows the building (it showed a horse stable)."],
		["Casting", "A Mage in an army casts from where he stands in it, and a cast shows as a bar over the caster, in his school's color, above his mana (no round dial)."],
		["Pyres", "Scouting Pyres and Sacred Pyres are drawn in front of buildings."],
		["Desert Oasis and Heart of the Forest", "They stand above their province's middle, so an outpost fits in front of them, and no building plot falls on them."],
	]},
	{"v": "Godot 0.19.7", "date": "November 28, 2026", "items": [
		["Occupying provinces", "Taking a province now shows on the map, as in the web game: an Occupying (or Liberating) bar fills under the province in the taker's color while an army stands in it, and an occupied province is hatched in its occupier's color. Occupation itself worked before; nothing on the map showed it."],
		["Warscore on the main screen", "Every war you are in has its own panel under the Diplomacy button: the enemy's flag and name, your warscore and its bar (a Proxy War shows its exhaustion instead). Click one to open Diplomacy on that nation."],
		["Swampling capitals", "A capital moved onto its race's home terrain is that terrain for the rules too, not only on the map: Hot Springs can be built in a Swampling capital that started on other land, and Swamplings are faster there. The first player starts on their home terrain by the coast when there is any."],
		["Digging", "Dig sites, Fallen Stars included, are found by surveying a province, not by exploring it: each nation finds a site with its own survey and is told. Ctrl-right-click with a Wayfinder selected has Dig: it walks there and digs. Dig turns green with a DIGGING badge and a bar to the next roll while it digs, and the Auto switches turn green when on. A relic dug up for a quest you are already on says so, with the count. The Quest Log lists every dig site you have found, each with a Go to button."],
		["Meeting nations", "A Wayfinder who meets a new nation explores its provinces beside him, so you can see where they are."],
		["Diplomacy", "Each nation you haven't met yet shows as a shadowy row. A province of another nation shows its race and its flag; the flag opens Diplomacy on that nation."],
		["Armies", "A Barracks shows a bar while an army retrofits there. Berserkers with two weapons have their own portrait in the outliner and command card (they showed a Realmling Footman), and soldiers in a battle are drawn as their own race. A bandit gang you ran into stays in view where you saw it."],
		["Multiplayer", "Develop Province, Dismantle Fort and tearing down a building from the province panel now reach every player's game (they only changed your own copy and were undone). Multiplayer games start paused: any player starts them."],
		["Tooltips", "Tooltips show after 1.5 seconds (they waited 5)."],
		["Speed late in a game", "The townsfolk no longer slow the game down as it grows: each one asked, every frame, whether an enemy army stood in its province by going through every unit in the world. With a thousand townsfolk and a hundred armies that was most of each frame (5 frames a second at 45 minutes). Where danger is is now worked out once a frame. The selected units are checked by id."],
		["A freeze", "Fixed a freeze late in long games: the flowing highlights on rivers could get stuck in an endless loop on a rounding error. The highlights are gone for now (the rivers will be redrawn later), and the rivers are drawn only when the zoom changes."],
		["Rally points", "Rally points are back, as in the web game: the first cell (Q) on the card of a building that trains (your capital, a Barracks, a Mage Tower, and the Swamplings' Thug Den and Ogre Cave) is Set rally point. Click it, then click where new units should gather: soldiers trained there march to that spot as their own army and join any army already standing there; Wayfinders, Masons and Mages walk there. Click the building itself to clear it; right-click or Esc keeps the old one. The rules were ported before, but there was no way to set one."],
		["The map draws less", "What stands still on the map is now drawn once and kept, and drawn again only when it changes: roads (when one is paved), walls and gates (when one is built, hit, cracks or changes hands), Death Mountain and the other landmarks (when found or explored), the bandits' lair glow, province and nation names, the resource plaques and the set pieces' tags. The townsfolk, the lost travelers' cart and the landmarks are now pictures like the rest of the game's art (assets/art/townsfolk and assets/art/landmarks), made from their old drawings, so they look the same. Only what moves is drawn every frame: smoke, ripples, fireflies, glints and the people. On a test map with 60 walls and 60 roads the map's drawing went from about 35 ms a frame to about 2 ms, and its draw calls from about 9,000 to 500."],
		["Walls and multiplayer", "Drawing a damaged wall's health bar no longer writes the wall's health into the game (each player's screen could change it differently)."],
		["Tutorial", "The Basic Tutorial works again: the messages box beside the minimap lay over the tutorial's Back and Next buttons and took their clicks, so the tutorial never got past its first line."],
		["Pillage", "An army standing in an enemy province it has occupied can Pillage (on its command card). It takes a minute: if the army stays put, out of battle, and keeps the province occupied, one of the enemy's buildings there is torn down and your nation takes what it cost to build. Torches, embers and smoke show it at work, with a bar over the army. Any other order to the army stops it."],
		["War Exhaustion", "When a nation above 50 warscore demands provinces from you and you refuse, War Exhaustion starts: it rises by 1 every payday, up to 30, and every point costs 5 gold, 5 wood and 5 food each payday until peace (10 points: 50 of each; 30: 150 of each). It shows in the war's panel under Diplomacy. At 100 warscore the winner takes the provinces without asking. Between players, a demand for provinces below 100 warscore is now asked, and the other player may refuse (and pay for it)."],
		["Army Power", "Army Power counts each soldier as the square root of damage times survivability, so heavy armor and elite soldiers no longer count many times what they cost: a Plate IV Footman shows about 240 (was 890) and a Champion about 230 (was 840); a Short Sword Footman is still 65. The computer nations still plan their wars as before."],
		["Develop Province", "Developing a province takes 1 minute to level 1, 2 minutes to level 2 and 3 minutes to level 3 (it was 5 minutes each)."],
		["Prices", "A Lumber Mill costs 75 wood and 25 gold (was 100 wood). Training costs food: 10 for a Mason, 20 for infantry and ranged soldiers, 40 for cavalry, Ogres and Champions."],
		["Battles by distance", "Armies now fight when they come within 120 of each other (a boss: 240), not when they happen to share a province: on the march or standing, and across a border unless a standing wall is between them (break it, or go through its gate, first). The battle is fought in the province of the army that stood still, and the other army is drawn into it. Friends join a fight when they come within reach of it. Armies retreating aren't caught. An army sent to a province with an enemy in it marches at the nearest one; an army only passing through keeps walking (and is caught if it comes too close)."],
		["Monsters chase", "Monsters and Bandit Gangs still never leave their province, but they now chase any army, Wayfinder or Mason inside it until they catch it or it leaves. A boss chases only in its own province."],
		["Wayfinders and Masons", "A Wayfinder or Mason who comes within reach of an enemy army or a monster is killed (sneaking with Stealth still gets past)."],
		["Loading screens", "The loading screen shows pixel art of your race while the world is built: the Realmlings' castle, the Swamplings' stockade, the Woodlings' tree town."],
		["Pixel-art flags", "The flags are redrawn in pixel art: a waving cloth in your nation's color and 24 new emblems in your emblem color, shading and details kept."],
		["Pixel-art interface", "Windows, panels, buttons, tabs, bars, sliders, scroll bars, check boxes, text fields, tooltips, the command card and the small symbols are redrawn in pixel art, with new mouse pointers (a wand while aiming a spell, a boot with units selected)."],
		["Pixel-art icons", "382 icons are redrawn in pixel art: technologies, commands and build buttons, armory gear, relics, artifacts, diplomacy actions, prisoners, resources and the top-bar buttons. Armor, shield and weapon technologies use the same picture as the armory."],
		["Pixel-art map", "Trees, mountains, rocks, grass, flowers, puddles, ruins and stepping stones, the landmarks, every building of all three races (rising as they are built), the outposts, forts and capitals, and the village houses (roofs and leaves in their nation's colors) are redrawn in pixel art. Food is now an ear of corn."],
		["Pixel-art units", "Every soldier, worker, Mage and Thug of the three races and all the monsters are redrawn in pixel art, with a shadow under each; Mages glow in their school's color while casting. The Sealed Gates icon is redrawn, and the capitals, the Supply Cache, the Woodling Foundry and the Realmling houses get their finished pictures."],
		["Pixel-art ground, fog and effects", "The land is painted in pixel-art grass, forest, sand and swamp, dithered where terrains meet; the sea, shallows, lakes and rivers in pixel water. The fog of war is pixel clouds with a dithered edge. Villagers are pixel art, each with his own skin tone and clothes. Battles kick up pixel dust and slashes and spark where blows land, arrows fly as arrows, and flames, smoke and blasts (fire traps, the Fallen Star, Shockwave) are pixel art too."],
		["Pixel-art walls, roads and spells", "Walls and palisades are built from pixel-art pieces that follow the border (stone walls get round towers, cracked stone and rubble when battered; Spiked Walls their own stakes), and gates are pixel gatehouses with pennants in the holder's color. Roads are cobbled, rivers and beaches have their own textures, and Death Mountain is a pixel-art volcano with side peaks and pixel smoke. The battle marker, selection rings, lair skulls and occupation stripes are pixel art, and so are the casting circle, Shockwave, Earthquake, Stasis, Mending, Wall of Flame, the Fallen Star and Time Warp. The forest ground is calmer."],
		["Pixel-art fixes", "Soldiers walking away from you show their backs (some faced you on the diagonals). Death Mountain fills its province, with side peaks. The ground no longer shows its texture repeating. Flag emblems lost their white specks, the notification banners are pixel art, and the pixel fonts keep their shapes at every size (Pixel Operator is used for text when it is in assets/fonts)."],
		["Leader portraits", "All 24 leaders have new pixel-art portraits: on the New Game leader cards, the Country window, Diplomacy, and when you meet a nation."],
		["Digging", "A digging Wayfinder shows a bar over its head filling to each roll. Dig is always in a Wayfinder's Ctrl-right-click menu (greyed, with the reason, where there is no dig site you know of)."],
	]},
	{"v": "Godot 0.19.6", "date": "November 27, 2026", "items": [
		["Battles in multiplayer", "The strength bar over a battle changed the game itself on the screen of every player who could see the fight, so their copy fell out of step and the whole game was sent to them again every few seconds: the stutter during battles. The bar is only drawn now."],
	]},
	{"v": "Godot 0.19.5", "date": "November 27, 2026", "items": [
		["Automatic Wayfinders", "Automated Scouting now unlocks three switches on each Wayfinder: Auto Explore, Auto Survey and Auto Dig, all off until you turn one on (one at a time). An idle Wayfinder looks outward from where it stands, nearest first and only where it may walk: Explore goes to an unexplored province beside explored land, Survey surveys its own province or the nearest one not yet surveyed, Dig digs at the nearest dig site you can see. With nothing to do it looks again every payday. Any order you give it switches it off. This also ends the slowdown late in a game with the whole map known."],
		["Hosting online", "The lobby shows the server's address with a Copy button, to send to your friends. Leaving a game from the menu ends it on the server at once (a dropped connection still has 30 seconds to come back), and the server opens a fresh lobby in a few seconds instead of restarting. When no port is free, the message says how many servers answered."],
	]},
	{"v": "Godot 0.19.4", "date": "November 27, 2026", "items": [
		["Map ranges and lakes", "Peninsulas, coves, trees and the new lakes (0 to 5, each 2 to 3 provinces) each have a Min and a Max on the Map Settings page, in New Game and in the lobby: the island gets a value between them, drawn from its seed (the same seed and settings always make the same island). Every setting reads None, Few, Some, Normal, More or Lots; trees go Normal, More (a fifth of the ruin borders become tree lines) or Lots (a fifth of the ruin and a fifth of the mountain borders)."],
	]},
	{"v": "Godot 0.19.3", "date": "November 27, 2026", "items": [
		["Loading screen", "While a game is being built, every menu goes away and the world tells you what it is up to (shaping your world, sculpting mountains, growing trees, adding secrets, populating with enemies) with the percentage under it."],
		["Host locally or online", "The Multiplayer menu has Host locally (your computer runs the game) and Host online: it asks the server which of its games nobody is in yet and hosts a random one of them for you (friends join the address and port it shows). When every game is taken it says: No ports available. Try hosting locally."],
		["Watching a game", "Watch, beside Join (and beside every game on your network), joins as an observer: you play no nation and give no orders, but see the whole map, the minimap and its toggles, and zoom as you like. A window you can drag and fold away lists every player in their nation's color with their ping, resources, army power and provinces. Observers can join in the lobby or a game under way, and never hold it up."],
		["Servers", "End the game for everyone is gone: a game with no player left in it is over (after 30 seconds, in case someone's connection only dropped for a moment). The server keeps a last save of it and opens a fresh lobby, ready for the next game."],
		["Quests", "Picking up a relic starts its quest at once, whether it goes into a Reliquary or a Wayfinder carries it, and no quest waits for a Mage Tower any more. The new quest's pop-up shows the relic that started it, and the Quest Log shows an icon for every relic each quest needs, with a check mark once it is in a Reliquary (a little bag while a Wayfinder carries it)."],
		["Starting positions", "The Start position choice (Center, Edge, Random) is gone. The first player starts on or next to the coast; every capital keeps 40 provinces (itself and the nearest 39) free of other capitals, and the next nation starts anywhere outside them. Spawn near players (in the lobby's Map Settings, with 3 or more computer nations): each player starts as near the first player as that allows, and no computer nation starts between two players."],
		["A random game", "Random beside the races on the Nation page: a random race and leader, with a nation name and flag of that race, drawn when the game starts (in a lobby, when you press Done). Your color stays yours."],
		["Dungeons and buttons", "The Dungeon can be built in any multiplayer game, even one you started alone. Join and Watch are plain buttons now, not switches."],
	]},
	{"v": "Godot 0.19.2", "date": "November 27, 2026", "items": [
		["No more late-game stalls", "A Wayfinder with Automatic Scouting chose its next survey by working out a path to every explored province: with the whole map known that took seconds and froze the game for everyone. It makes the same choice in a fraction of the time."],
		["Servers", "A server whose players have all left goes back to a fresh lobby after 3 minutes, offering to carry the game on. A player who rejoins a game on a server can end it from the menu. One server can run several games at once on different ports."],
		["Lobbies", "Each new lobby you host starts on a new random island. You can start a game alone, hosting or on a server. Host a game is now Host on this computer."],
	]},
	{"v": "Godot 0.19.1", "date": "November 26, 2026", "items": [
		["Multiplayer stays in step", "Players on Windows and a server on Linux now calculate everything exactly alike (the game has its own maths), and a lost band of travelers no longer splits a player's game from the server's. Both caused lag spikes, a stuttering clock and lost selections."],
		["Woodling homes", "The tree houses are back: isometric hollow trees with doors. Two of a building's three homes wear the nation's color on their leaves, the third its accent color, so they stand out from the forest."],
		["Dig site banners", "A banner tells you when your scouts find a dig site or a star falls where you've been: click it to look there."],
		["Computer nations and relics", "Computer nations build a Reliquary as soon as they know of a relic in their land, look over their own provinces for dig sites, and dig them."],
		["Fixes", "A new outpost's hamlet no longer pops up huge before it shrinks; town houses redraw when a building changes; the Wayfinder's surveyed trail shows again."],
	]},
	{"v": "Godot 0.19", "date": "November 23, 2026", "items": [
		["Quests and relics", "Every full map hides the relics of six quests: rebuild a lost library, honor a forgotten war, answer a Mage's request, reclaim legendary battlegear, recover a Spell Book or a Lost Armament. Surveys uncover dig sites; Wayfinders dig; Reliquaries keep what they find; the Quest Log (L) keeps the story. Fallen Stars fall from 30 minutes in."],
		["Dedicated server", "Run the game on a rented server (docs/SERVER.md): the first player to join hosts, chooses the island, starts, saves and decides about drop-outs; the server keeps going when players leave, saves every minute, offers an interrupted game again after a restart, and stops when the game ends."],
		["Multiplayer saves and passwords", "The host saves a multiplayer game from the in-game menu and loads it in the lobby, where each player picks a nation from the save. The host may set a password for joining, and remove a player from the lobby."],
		["Debug in multiplayer", "The host's Allows Debug in the lobby lets every player use Settings → Debug: revealing the map and +2000 resources go to every player. Every technology now lets you choose your Magic school first."],
		["Digging failsafe", "A Wayfinder that keeps digging gets better odds: at least 10% a cycle after 3 minutes, 20% after 4, 30% after 5, 50% after 6, and the relic is certain after 7 minutes."],
		["Rewards", "Research every cycle for good, three Tier V armors, Jagkara's Cutlass, the Freak Man's Axe, the Maul of Greed, the Shield of Sham, the Triune Staff, Wall of Flame and Time Warp. Primal beasts roam when their hides are wanted."],
		["Multiplayer quests", "Dungeons, the Captured Royal Lady, captured envoys, generals, nobles, merchants and apprentices, ransom wars, Jailbreak, trading relics and prisoners, and Raid Reliquary and Free Prisoners at 50% warscore."],
		["Mason and armor", "The Mason's card shows the buildings that need no research; Advanced Buildings (U) opens the rest. Every armor costs 10% less."],
		["Multiplayer lobby", "Everyone but the host has a Ready button, and the host can't start until every player is ready. The host's island and computer nations show for everyone, and changing them asks everyone to be ready again. The lobby no longer redraws itself every time a ping arrives, so it stops flickering when someone joins. Two players with the same name are told apart (the second becomes \"Player 2\"), since the game keeps each nation by its player's name."],
		["Joining a game under way", "You can join a multiplayer game that has already started and choose your nation: one whose player is away, or one a player had before it was handed to the computer. Coming back under your old name still takes your own nation straight back, even before the host has noticed you were gone (that used to leave the game frozen), and once everyone who dropped out is back the game carries on by itself."],
		["Staying connected", "A player is only counted as dropped after 15 seconds without a word (it was 5), and the connection itself waits up to a minute before giving up, so a busy computer or a wobbly connection no longer throws people out. Every join, refusal, drop-out and resync is written to a multiplayer log (mp_log.txt) on each computer, and the lobby's Connection trouble? link explains what to check."],
		["Diplomacy", "Request Share Contacts: a nation that likes you shows you every nation it knows (a player is asked, and chooses). Each nation's title shows its opinion of you beside its difficulty. Meeting a new nation plays a fanfare, and its flag in the pop-up is half the size."],
		["Roads", "Press Road, click the province where the road starts and then the one where it ends: both must be yours, joined by your own land. The Mason walks the way and paves every border along it, one after another. A start that isn't yours, an end that isn't yours, or no way through your land is refused with a sound (a wrong end keeps your start); Esc, right-click or Cancel stops it. A road now speeds up anyone walking within three times its width of it (it looks the same), and every kind is 25% faster again (Dirt roads +50%)."],
		["Windows", "Diplomacy, the Armory, Research and the Players box can be dragged by their titles and stay where you leave them. The Players box can be turned off in Settings. Research closes once every tree with something on offer is researching (in multiplayer too), shows the icon of what each tree is researching, and the research circles in the banner fill properly."],
		["Bug reports", "A bug button sits top right in the game. Write what happened and press Submit: a screenshot and your text go to GitHub (paste a GitHub token under Settings › Bug reports), or are saved on your computer without one. Cancel clears the box and folds it away."],
		["Buildings and sounds", "Ordering a building, an outpost or an upgrade gives a confirming knock. The progress bar hangs over the building going up (an outpost shows its staked-out site), not over the Mason. Clicking the upgrade flag goes from building to building, selecting each one. Outposts and forts have houses of their own now, not only the capital's buildings."],
		["Units", "Chain and plate (Wyvern-Scaled and Dragonbone, Mithril and Ornate) show on your soldiers, on the map, in battle and in the Armory. Bandits and monsters show their army's power. Zombies look like Zombies in battle (they were drawn as infantry; they are half a Footman each, which is why they hit softly). Dragons and other monsters heave and sway as they move, and dragons beat their wings into the air."],
		["Fixes and smaller things", "A saved game no longer comes back with ruins under every gate in your walls. The Lost Travelers ask whichever player reaches them first, not only the host. The main menu's Exit is now Quit. Every island is a full island (the Practice island choice is gone). Aithne no longer starts with Automating Wayfinders. Tooltips show gold, wood and food as their icons."]]},
	{"v": "Godot 0.18", "date": "November 22, 2026", "items": [
		["New Game in two pages", "New Game: Nation (name, race, leader, color, flag and emblem color, then Continue) and New Game: Map Settings (seed, start position, island, peninsulas, coves, trees and opponents, then Start Game; Back returns to your nation). The main menu has an Exit button."],
		["New terrain", "A tenth of each terrain is something special. Drylands: golden grass swaying over the sand, 1 gold, 1 food and 1 wood, never beside a forest or mountains. Meadows: full of flowers, 2 gold, 3 food and 3 wood (a quarter of them one more of something), and each Farm there gives 3 more food. Fae Forests: darker and thicker, 1 gold, 3 food and 5 wood (a quarter one more), and each Lumber Mill there harvests 3 more wood. Bogs: pale with wide pools and mangroves, 2 of each; everyone but Swamplings wades through at half speed, defenders fight 30% harder, and buildings cost double (Swamplings: half)."],
		["Multiplayer lobby", "Change your name, choose Your Nation (anyone) and the Map Settings (the host) on the same pages as New Game, set each computer nation's difficulty and race, and press plain Leave and Start Game buttons. Two nations can't share a color or a leader: ones already taken are grayed out, and the game won't start while two match. The lobby no longer jumps when someone joins."],
		["Multiplayer rules", "The chat is gone (talk through Diplomacy). Swamplings growl and the others flirt, each once every 10 minutes per nation. Players may be at war with as many nations as they like. Bosses no longer show a count."],
		["Woodlings and flags", "Woodling villages have their own stump cottages. Swamplings and Woodlings no longer fly the Crown, Shield, Crossed swords or Eagle. A nation of another race is liked less (-100), so a Realmling allied with Woodlings isn't everyone's friend."],
		["Smaller things", "The messages box is fully see-through and a fifth shorter. Command card tooltips show after one second. Clicking a news flag no longer repeats it in the messages. A new minimap toggle hides the provinces nobody has claimed, and the country-color toggle's icon stays inside its square."],
		["Faster", "The map's little pictures (grass, rocks, flowers, trees, stepping stones) now share one texture and are drawn in a handful of batches; the swaying trees move in a shader instead of being redrawn 20 times a second; settlements, houses, villagers and units off the screen are skipped. On a full island the draw calls fall from about 2,000 to about 700."]]},
	{"v": "Godot 0.17", "date": "November 22, 2026", "items": [
		["Messages box", "Every message now goes to a see-through box beside the minimap. It keeps the last 48, shows 8 at a time, and has a scroll bar."],
		["Camera and mouse", "The game opens on your capital. Move the mouse to the edge of the screen to scroll. Only the middle mouse drags the map now, so right-click drags never get in the way of orders. Tooltips wait until the mouse has rested for 5 seconds."],
		["Mages join armies", "Select a Mage, Warlock or Druid standing with one of your armies and press Join army; Detach takes him out again."],
		["Allies and Death Mountain", "Allies share their sight with you. Death Mountain shows as soon as you see a province beside it."],
		["Swamplings and Woodlings", "Random nation names fit your race, tooltips use your race's words (Swampwright, Ogres...), the Ogre Cave and Barracks describe what they really do, Ogre Caves appear in the army outliner, and Swift and Hardy Ogres have Ogre-head icons."],
		["Screens", "The New Game page fits the screen, event choices are stacked and centered, meeting a nation shows its flag and leader, research options fold away once you pick one, the research strip shows each tree's banner, and the Army Training Order is smaller and sits under the Paused sign. The minimap draws one border around each nation, filled with its second color."],
		["Faster", "The map now draws far less each frame (about a seventh of the draw calls on a full island), and its waves and trees stop moving while the game is paused."]]},
	{"v": "Godot 0.16", "date": "November 22, 2026", "items": [
		["Diplomacy between players", "Other players appear in Diplomacy. Players have no opinion of each other, so Flirt and Growl just let them know, and there is no Bribe. Offering access is up to you; asking for access, an alliance (any race may ally any other), a Trade Network, Organized Crime or a white peace is up to them, with 30 seconds to answer. Proclaiming an enemy is heard by every player who has met you."],
		["Messages, proclamations and barter", "Send a message to one player (50 gold, up to 80 letters), issue a proclamation to every player you have met (100 gold), or barter any gold, wood and food for any in return: the other player has 30 seconds to accept. They arrive as flags."]]},
	{"v": "Godot 0.15", "date": "November 22, 2026", "items": [
		["Multiplayer", "Play together over your network or the internet. On the Multiplayer page, host a game, let your friends join, choose the island's seed and how many computer nations join you, and start. Everyone plays their own nation, with the race, leader and flag from their New Game page. New Game stays a single-player game."],
		["In the game", "A Players panel shows who is playing, their nation and connection, and a chat (press Enter). Anyone can pause; only the host or whoever paused can go on, and the banner says who paused."],
		["Drop-outs", "If a player drops out, the game pauses and everyone is told. The host can wait (the player joins again with the same name and takes their nation back) or hand the nation to the computer. If the host leaves, everyone keeps the game, and the host can continue it from the Multiplayer page."],
		["Staying in step", "Every copy of the game checks every few seconds that it matches the host's, and a copy that drifts is quietly sent the host's game again."]]},
	{"v": "Godot 0.14", "date": "November 22, 2026", "items": [
		["Several players in one game", "Under the hood, a game can now hold several human nations, each with its own treasury, research, fog of war, armies and orders, side by side with computer nations. A player who leaves can be handed to the computer mid-game. Every order you give now goes through one door, the same one a multiplayer game will send across the network. Playing together over the network comes next."]]},
	{"v": "Godot 0.13", "date": "November 21, 2026", "items": [
		["Multiplayer lobby", "Host a game or join one by address, and games on your own network show up by themselves. Up to 8 players see each other's nation and flag, chat, and see their connection speed. The host's game tries to open its port on the router by itself. Playing together comes next: for now the lobby lets you and your friends test your connections."],
		["Under the hood", "The game can now run in fixed steps and take a fingerprint of its whole state, and a new test proves that copies of a game stay exactly in step: the groundwork for playing together."]]},
	{"v": "Godot 0.12", "date": "November 21, 2026", "items": [
		["Flags", "Every race has its own flags. All keep the Crown, Shield, Crossed swords and Eagle. Realmlings add the Fleur-de-lis, Clenched fist, Heart and Rose; Swamplings the Flame, Bleeding eye, Beetle, Claw, Tooth, Skull, Crossed axes and Upside-down pyramid; Woodlings the Triskelion, Trinity knot, Celtic spiral, Great tree, Celtic knot, Shamrock, Dara knot and Shield knot. The Dragon, Horse, Snake and Lion are gone. Computer nations fly their race's flags too."],
		["Emblem color (0.12.1)", "Choose the color of your flag's emblem, on top of your nation's color: eight hues from light to deep, from white to a dark gray (no black). Computer nations get their own. The Tooth is now a set of fanged jaws, the Triskelion curls more and fits the flag, and the Flame and Bleeding eye take the emblem color like the rest."]]},
	{"v": "Godot 0.11", "date": "November 21, 2026", "items": [
		["Leaders", "Every Swampling and Woodling leader's bonus now works: Phlyo's free Sacred Pyres, Aarg's burning traps, Nihaarg's stronger curses, Sariel's Mending, Eliwen's weakening, Naobrien's Grand Elemental, Paladomis's bleeding blows, and cheaper Forges for Finn, Glurg and Alathandrious."],
		["Warlock skulls", "A Swampling Warlock with a wand holds a skull in the other hand: more attack, and a faster Fireball. Choose it in the Armory."],
		["Organized Crime", "Swampling nations can agree on Organized Crime: every Thug Den of both holds one more Thug. Swamplings form no Trade Networks."],
		["Computer nations", "Computer Pyromancers count their Sacred Pyres, and the counter designs Swampling and Woodling nations train are their own Berserkers and Protectors."],
		["Villages", "Houses grow around your buildings and developed settlements, and townsfolk walk between them, running indoors when danger comes. Realmlings, Swamplings and Woodlings each have their own, and two houses in three wear their nation's color on the roof (0.11.1)."],
		["Casting and dual wielding", "Mages, Warlocks and Druids raise their staff in their school's lightning while casting, and Berserkers with Dual Wielding carry both weapons on the map and in the Armory."]]},
	{"v": "Godot 0.10", "date": "November 21, 2026", "items": [
		["Grand Elemental", "Woodling Druids with the School of the Elements can call up a Grand Elemental: a towering man of living water who joins the army for 2 minutes."],
		["Lost travelers", "Swamplings capture lost travelers for food. Woodlings show them the way home for 30 research: Government with a Scout, Military with soldiers, Magic with a Druid."],
		["Growl", "Swampling leaders can growl at other nations: a Swampling nation may like it or not, anyone else takes it as a threat. Nobody flirts with a Swampling."],
		["Fire and stone on the map", "Scouting Pyres and Sacred Pyres burn, your fire traps smoulder along the province border and burst when sprung, Path of Fire licks at an army's heels, Fiery Weapons flare with ×2, Rock Armor circles an army with its stone bar, Whispering Rocks stand on the mountains, and Town Portals and the Grand Elemental splash."],
		["Animation", "Every settlement now smokes and waves its flags; Swampling and Woodling buildings animate like the Realmlings'; Swampstriders scurry on all fours and Ogres gallop."],
		["Type", "The interface is set in Alegreya, with titles in Cinzel Decorative."],
		["Minimap", "The minimap stays dark until you explore: no outline of the island or its coasts."]]},
	{"v": "Godot 0.9", "date": "November 21, 2026", "items": [
		["Swamplings", "Play as the Swamplings: start in a swamp with three Axe Berserkers, fight 20% harder and move 20% faster there, and tax your swamp settlements. Swampwrights, Swampstriders and Warlocks; Ogre Caves (mountain borders), Thug Dens with Thugs who earn gold, Supply Caches and Hot Springs; no Granaries, Storehouses or roads. Mushroom Farming from the start, Spiked Walls, the Fireball."],
		["Swampling war and magic", "Axes, Staghide, Wyvern-Scaled and Dragonbone armor, dual wielding (the off hand hits for half), and Ogres in five breeds. Pyromancy: Fiery Weapons, Scouting Pyres, fire traps, Path of Fire and Sacred Pyres."],
		["Woodlings", "Play as the Woodlings: start in a forest, 20% tougher and 10% quicker there; Scouts slip through borders of trees. Architects, Druids, Groves, Bazaars with Community, Shrines and the Hall of Champions; no shields or roads. Protectors with thrusting swords and a two-handed grip, Champions, Spiritweave, Mithril and Ornate armor."],
		["Woodling magic", "The School of the Elements: Rock Armor, Whispering Rocks, Town Portal and the Forest Spirit."],
		["New Game", "Choose your race; the leaders follow it, with all eight Swampling and eight Woodling leaders and their starts and bonuses. Each opponent can be a Realmling, Swampling, Woodling or a random race, with their own names, designs and schools."],
		["Look", "Swampling mud huts and Woodling tree houses, their buildings, soldiers, workers, townsfolk, icons and leader portraits; the Armory shows your race's gear."]]},
	{"v": "Godot 0.8", "date": "November 21, 2026", "items": [
		["Orders", "Drag a box to select several units, Shift-click to add or remove one. Right-click sends them all, spread out around the spot; hold Shift to queue orders. Ctrl+right-click opens the survey and build menu (or turn on Quick queue in Settings). Drag with the right mouse to move the map."],
		["On the map", "A golden mark where you sent units, numbered markers for queued surveys and moves, the survey's loop and stakes, rally points, and the provinces of your selected units."],
		["Battles and spells", "Battles show the melee, each side's strength, the blows and the fallen. Forts with Arrowslits now shoot invaders. Casting circles, Shockwaves, Earthquakes, forest paths and tunnels are drawn."],
		["Animation", "Units pop in, breathe, hop as they walk and throw sparks as they build; buildings smoke, wave their flags and turn their wheels, and the Mage Tower's crystals circle."],
		["Sound", "Music and every sound effect of the web game, with their switches and volumes; M turns the music on or off."]]},
	{"v": "Godot 0.7", "date": "November 21, 2026", "items": [
		["Armory", "Laid out as the web game’s: your designs with portraits and stats, a spinning preview, stat bars, and the gear as picture buttons under Weapons, Armor and Horses tabs. Equip every Mage with staves, wands and shields, and retrofit your armies from the Armory."],
		["Magic", "Choose your school of magic when your first Mage Tower stands. Abandon Magic School now works: the school and its spells are forgotten and you choose again."],
		["Country Breakdown", "Click your flag and name, top left: your leader, land, where your resources come from and go, your artifacts and your wars."],
		["Diplomacy", "One section per nation you have met, with its leader’s portrait and likes, what you know of it, the agreements between you, the war and its peace terms, and the diplomatic actions as picture buttons. Hover a nation to see its opinion of you."]]},
	{"v": "Godot 0.6", "date": "November 21, 2026", "items": [
		["Start screen", "The web game’s title card: a parade of your folk, Continue, New Game, Tutorial, Multiplayer, Patch Notes, Load a save file, Recorded games, Settings and How to play, over a drifting island."],
		["New Game", "Choose your seed and nation name (with dice), leader from portrait cards, color, flag, start position, the island’s shape with peninsulas, coves and trees, and each of the seven opponent slots. Your choices are remembered."],
		["Saves", "Export a game to a file and load it again, from the menu and the in-game menu."],
		["Renaming", "Rename provinces and your units with the ✎ buttons."],
		["Main screen", "The icon command card, the outliner’s tabs, the province menu with its plots, resource badges and names on the map, the minimap’s toggles, crops on Farms, and the hidden landmarks: Death Mountain, the Oasis, the Heart of the Forest, set pieces, ruins, treasure and travelers."]]},
	{"v": "Godot 0.5", "date": "November 20, 2026", "items": [
		["Flags", "Notification flags hang above the command card: idle research, Army Exhaustion, open plots, upgrades, quakes, truces ending, warscore at 100, white peace coming, spells ready, requests waiting, war news and the province limit. Left-click deals with one, right-click dismisses it."],
		["Tooltips", "Every command, training and building button explains what it does, what it costs and why it can’t be used yet. The resource bar shows what comes in and what upkeep takes."],
		["Settings", "A Settings window: interface size, full screen, Calm map, Record games, and debug switches. Settings are remembered."],
		["Recordings", "Turn on Record games to keep a recording of each full-map game, then watch it back from the start screen: the map as it changed, with every nation’s growth."],
		["Windows", "A Windows build, with its own icon and version number. Saved games carry a version so newer builds still load them."]]},
	{"v": "Godot 0.4", "date": "November 20, 2026", "items": [
		["Diplomacy", "Flirt, gifts, alliances asked and offered, military access, Trade Networks, spies and bribes, each with the reason it isn’t possible yet. Requests from other nations wait in a box with a timer. Gift vaults and war news."]]},
	{"v": "Godot 0.3", "date": "November 20, 2026", "items": [
		["Sieges", "Armies batter walls down; forts and capitals rebuild them."],
		["Magic", "Shockwave and Earthquake, for you and the computer nations."],
		["Bosses", "Boss fights and the nine artifacts, Winged Slippers included. Intact Ruins give a technology."]]},
	{"v": "Godot 0.2", "date": "November 20, 2026", "items": [
		["Full maps", "Full-size worlds with up to six computer nations that build, research, train and go to war."],
		["Wars", "Wars, warscore, peace terms, truces, alliances, opinion and Proclaim Enemy, in a Diplomacy window (Y)."]]},
	{"v": "Godot 0.1", "date": "November 19–20, 2026", "items": [
		["The Practice island", "The web game’s map generator, economy, building, surveying, research, training, the Armory, magic, battles, roads, walls, development, saving and the Basic Tutorial."]]},
]

var win: Dictionary
var box: VBoxContainer
var open_v := {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	win = UiKit.window("Patch Notes", 760, func(): close())
	add_child(win.panel)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(740, 560)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	win.body.add_child(scroll)
	box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)
	open_v[PORT_NOTES[0].v] = true
	win.panel.hide()


func all_notes() -> Array:
	var out := PORT_NOTES.duplicate()
	for P in GameData.c("PATCH_NOTES"):
		out.append({"v": "Web game " + str(P.v), "date": P.date, "items": P.items})
	return out


func open() -> void:
	_fill()
	win.panel.show()
	UiKit.center.call_deferred(win.panel)


func close() -> void:
	win.panel.hide()


func _fill() -> void:
	UiKit.clear(box)
	for P in all_notes():
		var on: bool = open_v.has(P.v)
		var head := UiKit.button("%s %s   ·   %s" % ["▾" if on else "▸", P.v, P.date], 19)
		head.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var v: String = P.v
		head.pressed.connect(func():
			if open_v.has(v):
				open_v.erase(v)
			else:
				open_v[v] = true
			_fill())
		box.add_child(head)
		if on:
			var r := UiKit.rich(17, 700)
			r.text = "\n".join(P.items.map(func(it): return "• [b]%s.[/b] %s" % [it[0], it[1]]))
			box.add_child(r)
