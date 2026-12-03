# Normalise animation sheets into 4-frame strips: palette matched, feet on one baseline, frames centred in equal cells.
import sys, os
from PIL import Image
sys.argv = ['x']
exec(open('/home/claude/scripts/split_grid.py').read().split("if __name__")[0])      # grid()
exec(open('/home/claude/scripts/palette_match.py').read().split("if __name__")[0])   # lab, palette, snap
OUT = '/home/claude/anim_out/units'
def shift_snap(src, ref):
    pal = palette(ref); pl = [(c, lab(c)) for c in pal]
    def st(im):
        ls = [lab(c[:3]) for c in im.getdata() if c[3] > 128]; return [sum(v[i] for v in ls) / len(ls) for i in range(3)]
    mr, ms = st(ref), st(src); d = [mr[i] - ms[i] for i in range(3)]
    out = src.copy(); px = out.load(); cache = {}
    for y in range(src.height):
        for x in range(src.width):
            r, g, b, a = px[x, y]
            if a < 128: px[x, y] = (0, 0, 0, 0); continue
            k = (r, g, b)
            if k not in cache:
                L = lab(k); L = (L[0] + d[0], L[1] + d[1], L[2] + d[2])
                cache[k] = min(pl, key=lambda p: (L[0]-p[1][0])**2 + 1.5*((L[1]-p[1][1])**2 + (L[2]-p[1][2])**2))[0]
            px[x, y] = cache[k] + (255,)
    return out
def strip(frames):
    # frames are equal cells as the art tool laid them out: keep x, put every frame's lowest pixel on one baseline
    bbs = [f.getbbox() for f in frames]
    x0 = min(b[0] for b in bbs); x1 = max(b[2] for b in bbs)
    top = min(b[1] - b[3] for b in bbs)                      # tallest above its feet (negative)
    W = x1 - x0 + 4; H = -top + 2
    s = Image.new('RGBA', (W * len(frames), H), (0, 0, 0, 0))
    for i, (f, b) in enumerate(zip(frames, bbs)):
        s.alpha_composite(f.crop((x0, b[1], x1, b[3])), (i * W + 2, H - 1 - (b[3] - b[1])))
    return s
def cells(path, row=None, layout='rows4'):
    im = Image.open(path).convert('RGBA')
    if layout == 'rows4':
        cw, ch = im.width // 4, im.height // 2
        return [im.crop((c*cw, row*ch, (c+1)*cw, (row+1)*ch)) for c in range(4)]
    cw, ch = im.width // 2, im.height // 2
    return [im.crop((c*cw, r*ch, (c+1)*cw, (r+1)*ch)) for r in range(2) for c in range(2)]
def save(name, frames, ref):
    os.makedirs(os.path.dirname(f'{OUT}/{name}'), exist_ok=True)
    s = shift_snap(strip(frames), ref); s.save(f'{OUT}/{name}'); print(name, s.size); return s
U = '/mnt/user-data/uploads/'; V = '/home/claude/realmlings-godot/docs/art_refs/units/views/'
ref_sw = Image.open(V + 'realm_d_sword_threequarter.png').convert('RGBA')
ref_sp = Image.open(V + 'realm_d_spear_threequarter.png').convert('RGBA')
sw_dr = save('realm/d_sword_walk_downright.png', cells(U + 'b5a7e90f-image.png', 1), ref_sw)
sw_ur = save('realm/d_sword_walk_upright.png', cells(U + '51ab933e-image.png', 1), sw_dr)
sp_dr = save('realm/d_spear_walk_downright.png', cells(U + '3232cdf0-image.png', layout='grid'), ref_sp)
sp_ur = save('realm/d_spear_walk_upright.png', cells(U + '10152d90-image.png', layout='grid'), sp_dr)
