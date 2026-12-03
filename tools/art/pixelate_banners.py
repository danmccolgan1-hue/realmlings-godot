"""0.19.7: the notification banners (assets/art/flags/common) in pixel art: each drawn at a third of its size,
its colours cut to 24, its outline kept dark, then shown at 3x with hard pixels. Run once on the smooth originals
(git show <commit before 0.19.7 pixel art>:assets/art/flags/common/...)."""
import glob, os, sys
from PIL import Image
D = sys.argv[1] if len(sys.argv) > 1 else 'assets/art/flags/common'
for f in sorted(glob.glob(os.path.join(D, '*.png'))):
    a = Image.open(f).convert('RGBA')
    s = a.resize((a.width // 3, a.height // 3), Image.BOX)
    al = s.getchannel('A').point(lambda v: 255 if v > 110 else 0)
    q = s.convert('RGB').quantize(24, method=Image.Quantize.MEDIANCUT).convert('RGBA')
    q.putalpha(al)
    px = q.load()   # the outline: an opaque pixel next to a clear one is drawn in the ink colour
    w, h = q.size
    edge = [(x, y) for y in range(h) for x in range(w) if px[x, y][3] and any(
        not (0 <= x + dx < w and 0 <= y + dy < h) or px[x + dx, y + dy][3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
    for x, y in edge:
        r, g, b, _ = px[x, y]
        if r + g + b > 150:
            px[x, y] = (29, 26, 34, 255)
    q.resize(a.size, Image.NEAREST).save(f)
    print(os.path.basename(f))
