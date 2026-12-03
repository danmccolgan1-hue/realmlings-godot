# "Units v2" tab, rewritten for Retro Diffusion's "Animate this image" workflow:
# per unit: 1 still (normal generator) -> 2 Rotate -> 3 Walking down-right -> 4 Walking up-right (-> 5 hammering, masons).
# Retro Diffusion fills only ~82% of the height on a diagonal pose, so canvases are asked ~1/0.82 taller.
import openpyxl
from openpyxl.styles import Alignment

STYLE = ('16-bit pixel art for a cozy fantasy grand-strategy game, seen from slightly above (3/4 top-down view), a clean, unbroken '
         '1-pixel dark outline (#1d1a22) all around the figure, no stray pixels, soft light from the top-left, use only the colours of the attached palette, no anti-aliasing, '
         'no blur, transparent background, no text, no ground shadow.')
R, S, W = 'Realmlings', 'Swamplings', 'Woodlings'
F = {R: 'realm', S: 'swamp', W: 'wood'}
PAL = {R: 'realmlings_palette.png', S: 'swamplings_palette.png', W: 'woodlings_palette.png'}
FISTS = ('No weapon, nothing in his hands: both hands are clear, closed fists; his right fist held at his hip as if gripping a pole, '
         'his left arm relaxed at his side.')

# (race, name, key, width, height, expected height, description, hands, kind)
U = [
    (R, 'Soldier', 'soldier', 48, 73, 60, 'A medieval fantasy Realmling soldier standing still: a short, stocky cartoon human man with a round friendly face, wearing a medieval Norman nasal helmet: a conical steel cap rising to a point, with a riveted band around the rim and a straight nose guard down over his nose, no brim, no chin strap, '
     'a brown leather vest over a cream shirt, dark brown trousers and brown boots.', FISTS, 'soldier'),
    (S, 'Soldier (Berserker)', 'soldier', 48, 73, 60, 'A Swampling berserker standing still: a short, hunched cartoon swamp goblin with green skin, big pointed ears, '
     'red eyes and a toothy grin, a ragged brown leather vest, a brown loincloth and bare green feet.', FISTS, 'soldier'),
    (W, 'Soldier', 'soldier', 48, 73, 60, 'A Woodling soldier standing still: a slender, tall cartoon forest elf with dusky purple skin and pointed ears, wearing a deep green '
     'hood over his head and shoulders (long dark purple hair showing at the front), a white sleeveless tunic, green trousers and dark boots.', FISTS, 'soldier'),
    (R, 'Mason', 'mason', 48, 73, 60, 'A Realmling mason standing still: a short, stocky cheerful cartoon human with a flat grey cap, a tan shirt with rolled sleeves '
     'and a brown leather apron.', 'He holds a mason\'s hammer in his right hand, head down, at his side; his left arm relaxed.', 'mason'),
    (S, 'Mason', 'mason', 48, 73, 60, 'A Swampling mason standing still: a short, stocky cartoon goblin with blue-grey skin, red eyes and an iron helmet, in a brown '
     'leather apron.', 'He holds a mason\'s hammer in his right hand, head down, at his side; his left arm relaxed.', 'mason'),
    (W, 'Mason', 'mason', 48, 73, 60, 'A Woodling mason standing still: a slender cartoon forest elf with dusky purple skin and long dark hair, in a blue tunic, '
     'dark trousers and boots.', 'He holds a mason\'s hammer in his right hand, head down, at his side; his left arm relaxed.', 'mason'),
    (R, 'Mage', 'mage', 48, 88, 72, 'An old Realmling wizard standing still: a short cartoon human with a long white beard, a tall floppy blue pointed hat, a blue robe '
     'with small gold stars and a rope belt.', 'He holds a tall wooden staff with a carved top upright in his right hand; his left arm relaxed.', 'other'),
    (S, 'Warlock', 'mage', 48, 88, 72, 'A Swampling warlock standing still: a short cartoon swamp goblin with green skin, big pointed ears and red eyes, in a dark red '
     'hooded robe with a silver pendant.', 'He holds a tall black staff topped with a glowing blue orb upright in his left hand; his right arm relaxed.', 'other'),
    (W, 'Druid', 'mage', 48, 88, 72, 'A Woodling druid standing still: a slender cartoon forest elf with pale lilac skin, long white hair and small white antlers, in a '
     'flowing pale mint-green robe.', 'She holds a thin silver staff topped with a pale crystal upright in her right hand; her left arm relaxed.', 'other'),
    (R, 'Pioneer', 'pioneer', 48, 73, 60, 'A Realmling pioneer standing still: a short, stocky cartoon human with a round face in a long dark green hooded cloak, a brown '
     'belt and satchel.', 'He holds a small lit lantern in his left hand; his right arm relaxed.', 'other'),
    (S, 'Pioneer', 'pioneer', 48, 73, 60, 'A Swampling pioneer standing still: a short cartoon swamp goblin with green skin and red eyes in a green hooded cloak, with '
     'a brown satchel.', 'He holds a small lit lantern in his right hand; his left arm relaxed.', 'other'),
    (W, 'Pioneer', 'pioneer', 48, 73, 60, 'A Woodling pioneer standing still: a slender cartoon forest elf with dusky purple skin and dark purple hair in a long dark '
     'green hooded cloak.', 'Hands empty, arms relaxed.', 'other'),
    (R, 'Rider', 'rider', 80, 110, 90, 'A Realmling rider standing still: the Realmling soldier (a short stocky human, a pointed steel nasal helmet with a nose guard, brown leather vest, cream '
     'shirt) sitting on a chestnut horse with a cream mane and tail and a brown saddle.',
     'The rider has no weapon: his right hand is a clear closed fist held at his side (it will hold a weapon); his left hand holds the reins.', 'rider'),
    (S, 'Ogre', 'ogre', 96, 110, 90, 'A Swampling ogre standing still: a huge, hunched cartoon ogre with olive-green skin, small tusks, a heavy brow and a brown loincloth.',
     'He holds a huge wooden club in his right hand, its head resting on the ground; his left arm hangs.', 'other'),
    (W, 'Champion', 'champion', 64, 128, 105, 'A Woodling champion standing still: a tall, slender elf knight in lilac and silver plate armour, a helmet with tall '
     'branching antlers and a long purple cape.', 'He holds a huge greatsword upright in front of him with both hands.', 'other'),
    (W, 'Grand Elemental', 'elemental', 64, 110, 90, 'A Woodling grand elemental standing still: a tall, muscular humanoid made entirely of clear light-blue water '
     'with glossy white highlights.', 'Arms relaxed at its sides.', 'other'),
]
ROT = 'Turns in place, standing still, keeping exactly the same pose, size and colours.'
WALK_DR = ('Walks in place without moving across the frame, facing down and to the right as in frame one. {arms} Feet stay on the same line. '
           'Same size and colours as frame one.')
WALK_UR = ('Walks in place without moving across the frame, facing up and to the right (away from the viewer) as in frame one. {arms} Feet stay '
           'on the same line. Same size and colours as frame one.')
ARMS = {'soldier': 'His right fist stays closed at his hip the whole time; his left arm swings, fist closed.',
        'mason': 'He keeps the hammer in his right hand; his left arm swings.',
        'rider': 'The horse walks; the rider bobs gently with it, his right fist stays closed at his side.',
        'other': 'He keeps holding what he holds; the free arm swings.'}
HAMMER = ('Hammering in place, facing down and to the right as in frame one: he raises the hammer high and strikes down onto the ground in '
          'front of him, a few small stone chips fly on the strike; a smooth loop. Feet stay planted. Same size and colours as frame one.')
WEAPONS = [
    ('Sword', 'sword', 16, 40, 'A short steel sword pointing straight up: grey steel blade, small brown crossguard, brown leather grip, round pommel at the bottom.'),
    ('Spear', 'spear', 16, 80, 'A spear standing straight up: a long brown wooden shaft with a leaf-shaped steel spearhead at the top.'),
    ('Club', 'club', 16, 40, 'A wooden club standing straight up: a thin brown handle at the bottom widening into a thick knobbly head at the top.'),
    ('Axe', 'axe', 24, 40, 'A one-handed axe standing straight up: a brown wooden handle with a steel axe head at the top, the blade facing right.'),
    ('Bow', 'bow', 24, 48, 'A wooden longbow held upright: a curved brown bow, its string on the left side, no arrow.'),
    ('Crossbow', 'crossbow', 40, 24, 'A crossbow lying level and pointing right: a brown wooden stock on the left, a steel bow across the front on the right, no bolt.'),
    ('Sling', 'sling', 16, 32, 'A leather sling hanging straight down: two thin cords from a knot at the top, a small leather pouch holding a grey stone at the bottom.'),
]

rows = []


def add(done, order, name, step, tool, prompt, pal, size, file, notes, batch=None):
    rows.append([done, order, name, step, tool, prompt, pal, batch, size, file, notes])


for race, nm, key, w, h, exp, desc, hands, kind in U:
    test = 'Test' if (race, key) == (R, 'soldier') else ''
    title = f'{nm} ({race})'
    base = f'units/{F[race]}/{key}'
    still = (f'{desc} Facing down and to the right (three-quarters toward the viewer, turned to the right). {hands} {STYLE} '
             f'Exact size: {2*w}×{2*h} pixels, feet near the bottom edge; one art pixel per image pixel.')
    extra = ' Soldiers: archers, crossbowmen and slingers get a lighter tunic, the Thug a darker one, in code; weapons are added by me.' if kind == 'soldier' else ''
    add(False, test, title, '1. Still picture', 'Normal image generator', still, 'realm_soldier_palette.png' if (race, key) == (R, 'soldier') else PAL[race], f'{2*w}×{2*h} (about {2*exp} tall; I halve it to about {exp})',
        base + '_still.png', 'Facing down-right. Pick the best; every later step starts from it.' + extra
        + ' Asked at double size: Retro Diffusion draws cleaner edges big; I halve it.')
    add(False, test, title, '2. Rotate', 'Animate: Rotate, 8 frames', ROT, '', 'same as step 1', base + '_rotate.png',
        'On the step 1 picture. Save all 8 frames: I use the one facing up and to the right (away from you).')
    add(False, test, title, '3. Walk down-right', 'Animate: Walking, 8 frames', WALK_DR.format(arms=ARMS[kind]), '', 'same as step 1',
        base + '_walk_downright.png', 'On the step 1 picture. Mirrored for down-left.')
    add(False, test, title, '4. Walk up-right', 'Animate: Walking, 8 frames', WALK_UR.format(arms=ARMS[kind]), '', 'same as step 1',
        base + '_walk_upright.png', 'On the up-right frame from step 2. Mirrored for up-left.')
    if kind == 'mason':
        add(False, test, title, '5. Hammering', 'Animate: Custom Action, 8 frames', HAMMER, '', 'same as step 1', base + '_hammer.png',
            'On the step 1 picture. Shown while he builds a road, wall or building.')
    if test:
        for wn, wk, ww, wh, d in WEAPONS:
            add(False, 'Test', f'Weapon: {wn}', 'Still picture', 'Normal image generator',
                f'{d} The weapon alone, no hand. 16-bit pixel art game item for a cozy fantasy grand-strategy game, crisp 1-pixel dark outline (#1d1a22), '
                f'soft light from the top-left, use only the colours of the attached palette, no anti-aliasing, no blur, transparent background, no text. '
                f'Exact size: {ww}×{wh} pixels, the weapon filling the height; one art pixel per image pixel.',
                'weapons_palette.png', f'{ww}×{wh}', f'units/common/weapon_{wk}.png', 'Shared by all three races. I place it in the fist, flip it and swing it in code.', 22)

wb = openpyxl.Workbook()
ws = wb.active
ws.title = 'Units v2'
ws.append(['Done', 'Order', 'Unit', 'Step', 'Tool', 'Prompt / motion text', 'Palette (attach)', 'Batch', 'Size', 'File name', 'Notes'])
for r in rows:
    ws.append(r)
n = len(rows)
ws.append([])
for t in ['How it works (Retro Diffusion, "Animate this image"): 1) make a still picture facing down-right with the normal generator; 2) Rotate it (8 frames) to get him facing up-right; '
          '3) Walking (8 frames) on the still; 4) Walking (8 frames) on the up-right frame from the rotation. Keep "Remove background" on. The animations copy the still, so the unit stays the same.',
          'Sizes: still pictures are asked at double size (cleaner edges); I halve them. On a diagonal pose Retro Diffusion fills only about 82% of the height, so the canvas is taller than the unit (96×146 gives about 120, halved to about 60). Any height is fine: the game sizes each unit from its own picture.',
          'Downloads saved at double size are fine: I halve them back. Attach the palette in column G to every still picture.',
          'Soldiers have empty fists: I add the weapons (batch 22) in code. Archers, crossbowmen and slingers get a lighter tunic, the Thug (Berserker, no weapon) a darker one, in code.',
          'Do the Test rows first (the Realmling soldier and the weapons) and send them to me; I put them in the game to check before the rest. Save into Realmlings pixel art\\Units v2.']:
    ws.append([t])
for c, wdt in zip('ABCDEFGHIJK', [7, 7, 26, 18, 26, 100, 24, 8, 26, 34, 50]):
    ws.column_dimensions[c].width = wdt
for row in ws.iter_rows(min_row=2, max_row=n + 1):
    for c in row:
        c.alignment = Alignment(wrap_text=c.column_letter in 'FK', vertical='top')
ws.freeze_panes = 'A2'
wb.save('/home/claude/UnitsV2c.xlsx')
print(n)
for i, r in enumerate(rows, start=2):
    print(i, r[0], r[1], r[2], '|', r[3], '|', r[8])
