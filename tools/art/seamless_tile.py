"""Make a flat pixel-art ground texture seamless (2026-12-04): the most common colour is the ground; every patch of
other colours that doesn't touch the picture's edge is put back where it was, and copies of them shifted by half the
tile fill the bare strips along the edges. Patches never wrap across an edge cut, so no straight seams.
Usage: seamless_tile.py in.png out.png [size] [largest patch kept, in pixels]"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage


def seamless(im, size, max_area=None):
    a = np.asarray(im.convert('RGB'))
    white = a.sum(2) > 740                             # (a white frame round the picture is not ground)
    if white.any():
        ys, xs = np.where(~white)
        a = a[ys.min() + 2:ys.max() - 1, xs.min() + 2:xs.max() - 1]
    cols, counts = np.unique(a.reshape(-1, 3), axis=0, return_counts=True)
    base = cols[counts.argmax()]
    mask = np.any(a != base, axis=2)
    lab, n = ndimage.label(mask, structure=np.ones((3, 3)))
    H, W = mask.shape
    out = np.empty((size, size, 3), np.uint8); out[:] = base
    used = np.zeros((size, size), bool)
    patches = []
    for i, sl in enumerate(ndimage.find_objects(lab), 1):
        ys, xs = sl
        if ys.start == 0 or xs.start == 0 or ys.stop == H or xs.stop == W:
            continue
        pm = lab[sl] == i
        if max_area and pm.sum() > max_area:      # (a big lone patch shows the tile repeating)
            continue
        patches.append((ys.start, xs.start, pm, a[sl]))

    def put(y0, x0, pm, px, only_free):
        yy, xx = np.nonzero(pm)
        ty, tx = (yy + y0) % size, (xx + x0) % size
        if only_free:      # (a copy goes only where it touches nothing already placed, with a 2-px margin)
            for dy in (-2, 0, 2):
                for dx in (-2, 0, 2):
                    if used[(ty + dy) % size, (tx + dx) % size].any():
                        return
        out[ty, tx] = px[yy, xx]; used[ty, tx] = True

    for y0, x0, pm, px in patches:
        put(y0, x0, pm, px, False)
    for y0, x0, pm, px in patches:
        put(y0 + size // 2, x0 + size // 2, pm, px, True)
    return Image.fromarray(out)


if __name__ == '__main__':
    size = int(sys.argv[3]) if len(sys.argv) > 3 else 192
    big = int(sys.argv[4]) if len(sys.argv) > 4 else None
    seamless(Image.open(sys.argv[1]), size, big).save(sys.argv[2])
