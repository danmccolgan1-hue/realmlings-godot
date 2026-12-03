# Per-race palettes for Retro Diffusion: the distinct colours of the current unit art (greedy, most-used first,
# skipping any colour too close to one already kept), outline #1d1a22 first.
import glob, sys
from PIL import Image
sys.argv = ['x']
exec(open('/home/claude/scripts/palette_match.py').read().split("if __name__")[0])   # lab
OUT = '/home/claude/v2/palettes'


def make(name, files, n=40, minD=9.0):
    cnt = {}
    for f in files:
        for c in Image.open(f).convert('RGBA').get_flattened_data():
            if c[3] > 128:
                cnt[c[:3]] = cnt.get(c[:3], 0) + 1
    kept = [(29, 26, 34)]
    kl = [lab(kept[0])]
    for d in (minD, minD * 0.7, minD * 0.5):
        for c, k in sorted(cnt.items(), key=lambda t: -t[1]):
            if k < 3 or len(kept) >= n or c in kept:
                continue
            L = lab(c)
            if all(sum((a - b) ** 2 for a, b in zip(L, m)) ** 0.5 >= d for m in kl):
                kept.append(c)
                kl.append(L)
    cols = [kept[0]] + sorted(kept[1:], key=lambda c: lab(c)[0])
    sw = Image.new('RGB', (len(cols) * 8, 8))
    for i, c in enumerate(cols):
        sw.paste(c, (i * 8, 0, i * 8 + 8, 8))
    sw.save(f'{OUT}/{name}_palette.png')
    open(f'{OUT}/{name}_palette.hex', 'w').write('\n'.join('%02x%02x%02x' % c for c in cols) + '\n')
    print(name, len(cols))


R = '/home/claude/realmlings-godot/docs/art_refs/units/'
make('realmlings', glob.glob(R + 'realm_*.png'))
make('swamplings', glob.glob(R + 'swamp_*.png'))
make('woodlings', glob.glob(R + 'wood_*.png'))
make('weapons', glob.glob(R + 'realm_d_*.png') + glob.glob(R + 'swamp_d_*.png') + glob.glob(R + 'wood_d_*.png')
     + [R + 'realm_rng_realm.png', R + 'wood_rng_wood.png'], 24)
