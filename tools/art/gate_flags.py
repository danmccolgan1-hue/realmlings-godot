"""0.47.17: Daniel's gates with flags (<folder>/{common,wood}/gate_*_1.png.pxo): the magenta becomes <gate>_flag.png (white, tinted in
the gate holder's color by the game); the rest of the flag layer (poles, outlines) goes into <gate>.png. A canvas he made larger
moves the manifest's anchor with it. python3 tools/art/gate_flags.py <his walls folder>"""
import zipfile, json, re, sys, glob, os
from PIL import Image
OUT = os.path.join(os.path.dirname(__file__), '../../assets/art/walls/')
v = lambda s: tuple(int(x) for x in re.findall(r'-?\d+', s.split('(')[-1]))
for f in sorted(glob.glob(sys.argv[1] + '/*/gate_*_1.png.pxo')):
    folder, name = f.replace('\\', '/').split('/')[-2:]; name = name[:-len('_1.png.pxo')]
    z = zipfile.ZipFile(f); d = json.loads(z.read('data.json')); size = (d['size_x'], d['size_y']); L = []
    for i, c in enumerate(d['frames'][0]['cels']):
        im = Image.new('RGBA', size); im.paste(Image.frombytes('RGBA', v(c['image_size']), z.read(f'image_data/frames/1/layer_{i + 1}')), v(c['offset'])); L.append(im)
    flag = Image.new('RGBA', size); top = L[1].copy(); a, b = top.load(), flag.load()
    for y in range(size[1]):
        for x in range(size[0]):
            if a[x, y] == (255, 0, 255, 255): b[x, y] = (255, 255, 255, 255); a[x, y] = (0, 0, 0, 0)
    base = L[0].copy(); base.alpha_composite(top)
    if (folder, name) == ('wood', 'gate_stone_front'):   # its right flag has no edge at the canvas's end: the left one's
        for y in range(size[1]):
            if flag.getpixel((58, y))[3] and not base.getpixel((59, y))[3]: base.putpixel((59, y), base.getpixel((22, y)))
    p = OUT + folder + '/'; old = Image.open(p + name + '.png').convert('RGBA'); m = json.load(open(p + 'manifest.json')); K = m['sprites'] if 'sprites' in m else m[[k for k in m if isinstance(m[k], dict)][0]]
    e = K[name + '.png']; ob, nb = old.getbbox(), L[0].getbbox()
    if old.size != size: e['ax'] += nb[0] - ob[0]; e['ay'] += nb[1] - ob[1]; e['w'], e['h'] = size   # (run it on the pictures from before)
    if folder == 'wood': e['scale'] = 1.6   # (was 2.9: under half the other gates' size, its flags too small to see)
    K[name + '_flag.png'] = dict(e); base.save(p + name + '.png'); flag.save(p + name + '_flag.png')
    json.dump(m, open(p + 'manifest.json', 'w'), indent=2 if folder == 'common' else 1); print(folder, name, size, e)
