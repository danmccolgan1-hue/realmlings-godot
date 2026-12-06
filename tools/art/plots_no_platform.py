"""2026-12-06: the province buildings without the slab they stood on (like Death Mountain, tools/art/death_no_platform.py):
the slab's side faces and outline under its top face are cut away, so each building's ground lies flat on the map.
The slab's thickness is measured at its left and right corners (each column there is the side plus a sliver of the top
face that grows a pixel a column); that many pixels go from the bottom of every column. Reads the original pictures
from git (SRC_REV, the last commit before this), so it can be run again."""
import io, os, subprocess
import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
SRC_REV = 'ab95b3f'


def strip(im, T=None):
    a = np.asarray(im.convert('RGBA')).copy()
    op = a[..., 3] > 0
    cols = np.where(op.any(0))[0]
    if len(cols) < 12:
        return Image.fromarray(a), 0

    def run(x):
        ys = np.where(op[:, x])[0]
        if len(ys) == 0:
            return None
        b = ys.max(); y = b
        while y - 1 >= 0 and op[y - 1, x]:
            y -= 1
        return y, b

    def side(xs):
        v = [run(x)[1] - run(x)[0] + 1 - d for d, x in xs if run(x)]
        return int(np.median(v)) if v else 99
    if T is None:
        T = max(0, min(side([(d, cols[0] + d) for d in range(3, 8)]), side([(d, cols[-1] - d) for d in range(3, 8)])))
    for x in cols:
        y = np.where(op[:, x])[0].max(); n = 0
        while y >= 0 and op[y, x] and n < T:
            a[y, x, 3] = 0; y -= 1; n += 1
    return Image.fromarray(a), T


if __name__ == '__main__':
    done = 0
    for race in ('realm', 'swamp', 'wood'):
        d = os.path.join('assets', 'art', 'buildings', race)
        for f in sorted(os.listdir(os.path.join(ROOT, d))):
            if not f.endswith('.png'):
                continue
            raw = subprocess.check_output(['git', '-C', ROOT, 'show', f'{SRC_REV}:{d}/{f}'])
            T = None
            if '_rise' in f:   # (a building going up is cut off at the top: its slab is the finished one's)
                full = f.split('_rise')[0] + '.png'
                fraw = subprocess.check_output(['git', '-C', ROOT, 'show', f'{SRC_REV}:{d}/{full}'])
                T = strip(Image.open(io.BytesIO(fraw)))[1]
            im, T = strip(Image.open(io.BytesIO(raw)), T)
            im.save(os.path.join(ROOT, d, f))
            done += 1
    print('ok', done)
