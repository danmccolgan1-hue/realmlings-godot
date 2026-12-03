# The "Units v2" tab: one sheet per body (down-right + up-right, standing + 8-frame walk), weapons as separate stills.
import openpyxl, shutil, os
from openpyxl.styles import Alignment

STYLE = ('16-bit pixel art for a cozy fantasy grand-strategy game, seen from slightly above (3/4 top-down view), crisp 1-pixel '
         'dark outline (#1d1a22), soft light from the top-left, use only the colours of the attached palette, no anti-aliasing, '
         'no blur, transparent background, no text, no ground shadow.')
WALK = ('frame 1 standing still, frames 2-9 an 8-frame walk cycle in place that loops smoothly (right foot forward and down, '
        'weight on it, passing, rising, left foot forward and down, weight on it, passing, rising)')
SOLDIER_HANDS = ('No weapon and nothing in his hands: both hands are clear, closed fists, as if gripping a pole. His right fist stays '
                 'at his hip at the same height in every frame (it will hold a weapon); his left arm swings naturally while walking, '
                 'its fist closed too.')


def sheet(desc, w, h, hands, extra_row=None):
    rows = 3 if extra_row else 2
    p = (f'{desc} A sprite sheet of this one character: {rows} rows of 9 frames, each frame exactly {w}×{h} pixels, the whole sheet '
         f'{9 * w}×{rows * h} pixels; one art pixel per image pixel. '
         f'Row 1: facing down and to the right (three-quarters toward the viewer, turned to the right): {WALK}. '
         f'Row 2: the same character facing up and to the right (three-quarters away from the viewer: we see the back of the head, '
         f'the back and the right shoulder, no face): {WALK}. ')
    if extra_row:
        p += f'Row 3: {extra_row} '
    p += (f'{hands} Same character, size, proportions and colours in every frame and every row; feet on the same baseline in every '
          f'frame; the character stays centred and does not move across the frame. {STYLE}')
    return p, f'{9 * w}×{rows * h} ({rows} rows × 9 frames of {w}×{h})'


R, S, W = 'Realmlings', 'Swamplings', 'Woodlings'
PAL = {R: 'realmlings_palette.png', S: 'swamplings_palette.png', W: 'woodlings_palette.png'}
SOLDIER = {
    R: ('A Realmling soldier: a short, stocky cartoon human man with a round friendly face, a round steel helmet with no nose guard, '
        'a brown leather vest over a cream shirt, dark brown trousers and brown boots.', 'realm_d_sword'),
    S: ('A Swampling berserker: a short, hunched cartoon swamp goblin with green skin, big pointed ears, red eyes and a toothy grin, '
        'a ragged brown leather vest, a brown loincloth and bare green feet.', 'swamp_d_sw_axe'),
    W: ('A Woodling soldier: a slender, tall cartoon forest elf with dusky purple skin, long dark purple hair and pointed ears, '
        'a white sleeveless tunic, green trousers and dark boots.', 'wood_d_wd_sword'),
}
OTHER = [
    (R, 'Mage', 'mage', 48, 80, 'realm_mage_a', 'An old Realmling wizard: a short cartoon human with a long white beard, a tall floppy blue pointed hat, '
     'a blue robe with small gold stars and a rope belt.', 'He holds a tall wooden staff with a carved top in his right hand in every frame; his left arm swings.'),
    (S, 'Warlock', 'mage', 48, 80, 'swamp_mage_a', 'A Swampling warlock: a short cartoon swamp goblin with green skin, big pointed ears and red eyes, '
     'in a dark red hooded robe with a silver pendant.', 'He holds a tall black staff topped with a glowing blue orb in his left hand in every frame; his right arm swings.'),
    (W, 'Druid', 'mage', 48, 80, 'wood_mage_a', 'A Woodling druid: a slender cartoon forest elf with pale lilac skin, long white hair and small white antlers, '
     'in a flowing pale mint-green robe.', 'She holds a thin silver staff topped with a pale crystal in her right hand in every frame; her left arm swings.'),
    (R, 'Pioneer', 'pioneer', 48, 64, 'realm_pioneer_b', 'A Realmling pioneer: a short, stocky cartoon human with a round face in a long dark green hooded cloak, '
     'a brown belt and satchel.', 'He carries a small lit lantern in his left hand in every frame; his right arm swings.'),
    (S, 'Pioneer', 'pioneer', 48, 64, 'swamp_pioneer_b', 'A Swampling pioneer: a short cartoon swamp goblin with green skin and red eyes in a green hooded cloak, '
     'with a brown satchel.', 'He carries a small lit lantern in his right hand in every frame; his left arm swings.'),
    (W, 'Pioneer', 'pioneer', 48, 64, 'wood_pioneer_b', 'A Woodling pioneer: a slender cartoon forest elf with dusky purple skin and dark purple hair in a long '
     'dark green hooded cloak.', 'Both arms swing gently; hands empty.'),
    (R, 'Rider', 'rider', 80, 96, 'realm_d_rider', 'A Realmling rider: the Realmling soldier (short stocky human, round steel helmet, brown leather vest, '
     'cream shirt) riding a chestnut horse with a cream mane and tail and a brown saddle.',
     'The rider has no weapon: his right hand is a clear closed fist held at his side at the same height in every frame (it will hold a weapon); his left hand holds the reins. '
     'Instead of walking, the horse trots: the 8 frames are a smooth trot cycle in place.'),
    (S, 'Ogre', 'ogre', 96, 96, 'swamp_d_sw_ogre', 'A Swampling ogre: a huge, hunched cartoon ogre with olive-green skin, small tusks, a heavy brow and '
     'a brown loincloth.', 'He drags a huge wooden club in his right hand in every frame; a heavy, lumbering walk; his left arm swings.'),
    (W, 'Champion', 'champion', 64, 112, 'wood_d_wd_champ', 'A Woodling champion: a tall, slender elf knight in lilac and silver plate armour, a helmet '
     'with tall branching antlers and a long purple cape.', 'He holds a huge greatsword upright in front of him with both hands in every frame; a proud, steady walk.'),
    (W, 'Grand Elemental', 'elemental', 64, 96, 'wood_wd_elem', 'A Woodling grand elemental: a tall, muscular humanoid made entirely of clear light-blue '
     'water with glossy white highlights.', 'Both arms swing; a few small water drops splash from its feet.'),
]
MASON = {
    R: ('A Realmling mason: a short, stocky cheerful cartoon human with a flat grey cap, a tan shirt with rolled sleeves and a brown leather apron.', 'realm_mason_a'),
    S: ('A Swampling mason: a short, stocky cartoon goblin with blue-grey skin, red eyes and an iron helmet, in a brown leather apron.', 'swamp_mason_a'),
    W: ('A Woodling mason: a slender cartoon forest elf with dusky purple skin and long dark hair, in a blue tunic, dark trousers and boots.', 'wood_mason_a'),
}
HAMMER = ('facing down and to the right, the character hammering on the spot: frame 1 standing still with the hammer, frames 2-9 an '
          '8-frame loop of raising a hammer high and striking down onto the ground in front of him (raise, raise, top, swing, swing, '
          'strike with a few small stone chips, recoil, lower); feet stay planted.')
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
order = 1


def add(done, test, name, kind, prompt, palette, size, ref, file, notes, batch=None):
    rows.append([done, test, name, kind, prompt, palette, ref, batch, size, file, notes])


p, sz = sheet(SOLDIER[R][0], 48, 64, SOLDIER_HANDS)
add(False, 'Test', 'Soldier (Realmlings)', 'Animation sheet', p, PAL[R], sz, SOLDIER[R][1] + '.png', 'units/realm/soldier.png',
    'All Realmling foot soldiers: sword, spear, club, axe, bow, crossbow and sling are added by me. Archers, crossbowmen and slingers get a lighter tunic (in code).')
for nm, key, w, h, d in WEAPONS:
    add(False, 'Test', f'Weapon: {nm}', 'Still picture', f'{d} The weapon alone, no hand. 16-bit pixel art game item for a cozy fantasy grand-strategy game, '
        f'crisp 1-pixel dark outline (#1d1a22), soft light from the top-left, use only the colours of the attached palette, no anti-aliasing, no blur, '
        f'transparent background, no text. Exact size: {w}×{h} pixels, the weapon filling the height; one art pixel per image pixel.',
        'weapons_palette.png', f'{w}×{h}', None, f'units/common/weapon_{key}.png', 'Shared by all three races. I place it in the fist, flip it and swing it in code.', 22)
p, sz = sheet(SOLDIER[S][0], 48, 64, SOLDIER_HANDS)
add(False, '', 'Soldier: Berserker (Swamplings)', 'Animation sheet', p, PAL[S], sz, SOLDIER[S][1] + '.png', 'units/swamp/soldier.png',
    'All Swampling foot soldiers, the two-weapon Berserkers (a weapon in each fist) and the Thug (no weapon, darker tunic in code). Ranged units get a lighter tunic (in code).')
p, sz = sheet(SOLDIER[W][0], 48, 64, SOLDIER_HANDS)
add(False, '', 'Soldier (Woodlings)', 'Animation sheet', p, PAL[W], sz, SOLDIER[W][1] + '.png', 'units/wood/soldier.png',
    'All Woodling foot soldiers. Ranged units get a lighter tunic (in code).')
for race in (R, S, W):
    d, ref = MASON[race]
    p, sz = sheet(d, 48, 64, 'He carries a mason\'s hammer in his right hand in every frame; his left arm swings while walking.', HAMMER)
    add(False, '', f'Mason ({race})', 'Animation sheet', p, PAL[race], sz, ref + '.png', f'units/{race[:5].lower().replace("realm", "realm")}/mason.png',
        'Row 3 is shown while he builds a road, wall or building.')
for race, nm, key, w, h, ref, d, hands in OTHER:
    p, sz = sheet(d, w, h, hands)
    folder = {R: 'realm', S: 'swamp', W: 'wood'}[race]
    note = {'rider': 'The rider\'s weapon is added by me, like the soldiers\'.', 'ogre': 'Bigger frames: the ogre is a big unit.',
            'champion': 'Bigger frames: the champion is a tall unit.', 'elemental': 'Bigger frames.',
            'mage': 'Spell glows are added in code.', 'pioneer': ''}[key]
    add(False, '', f'{nm} ({race})', 'Animation sheet', p, PAL[race], sz, ref + '.png', f'units/{folder}/{key}.png', note)
for r in rows:
    if r[9].startswith('units/swamp') is False and 'mason' in r[9]:
        pass
# fix mason folder names
for r in rows:
    if r[2].startswith('Mason ('):
        r[9] = 'units/' + {R: 'realm', S: 'swamp', W: 'wood'}[r[2][7:-1]] + '/mason.png'

wb = openpyxl.Workbook()
ws = wb.active
ws.title = 'Units v2'
ws.append(['Done', 'Order', 'Name', 'Kind', 'Prompt', 'Palette (attach)', 'Look reference (attach)', 'Batch', 'Size', 'File name', 'Notes'])
for r in rows:
    ws.append(r)
n = len(rows)
ws.append([])
for t in ['New units (2026-12-03): each body is one sheet made in one prompt: row 1 facing down-right, row 2 facing up-right, each a standing frame and an 8-frame walk. I mirror them for down-left and up-left.',
          'Attach the palette in column F to every prompt (Retro Diffusion keeps to its colours). The look reference in column G is optional: it only guides the design. Both are in Realmlings pixel art\\Units v2.',
          'Soldiers have empty fists: I add the weapons (sword, spear, club, axe, bow, crossbow, sling) in code, so one Realmling soldier covers every Realmling foot soldier. Archers, crossbowmen and slingers get a lighter tunic, the Thug a darker one, in code.',
          'Do the Test rows first (the Realmling soldier and the weapons, batch 22). Send them to me and I will put them in the game to check before the rest.',
          'Save into Realmlings pixel art\\Units v2. The current units stay in the game until each new sheet replaces them.']:
    ws.append([t])
for c, wdt in zip('ABCDEFGHIJK', [7, 7, 30, 16, 100, 24, 26, 8, 30, 30, 50]):
    ws.column_dimensions[c].width = wdt
for row in ws.iter_rows(min_row=2, max_row=n + 1):
    for c in row:
        c.alignment = Alignment(wrap_text=c.column_letter in 'EK', vertical='top')
ws.freeze_panes = 'A2'
wb.save('/home/claude/UnitsV2.xlsx')
print(n)
for r in rows:
    print(r[1], '|', r[2], '|', r[8], '|', r[9], '|', r[6])

# files for the PC: palettes + look references
out = '/home/claude/v2/out'
os.makedirs(out, exist_ok=True)
for f in os.listdir('/home/claude/v2/palettes'):
    if f.endswith('.png'):
        shutil.copy('/home/claude/v2/palettes/' + f, out + '/' + f)
V = '/home/claude/realmlings-godot/docs/art_refs/units/views/'
for r in rows:
    if r[6]:
        shutil.copy(V + r[6].replace('.png', '_threequarter.png'), out + '/' + r[6])
print(sorted(os.listdir(out)))
print(rows[0][4])
