# Make a solid background transparent: flood fill from every cell edge (so white inside the figure stays).
import sys
from PIL import Image
from collections import deque
def clear(im, cells_x, cells_y, tol=24):
    im = im.convert('RGBA'); px = im.load(); W, H = im.size; bg = px[0, 0][:3]
    cw, ch = W // cells_x, H // cells_y; seen = set(); q = deque()
    for cx in range(cells_x):
        for cy in range(cells_y):
            x0, y0 = cx * cw, cy * ch
            for x in range(x0, x0 + cw): q += [(x, y0), (x, y0 + ch - 1)]
            for y in range(y0, y0 + ch): q += [(x0, y), (x0 + cw - 1, y)]
    near = lambda c: all(abs(a - b) <= tol for a, b in zip(c[:3], bg))
    while q:
        x, y = q.popleft()
        if (x, y) in seen or not (0 <= x < W and 0 <= y < H): continue
        seen.add((x, y))
        if not near(px[x, y]): continue
        px[x, y] = (0, 0, 0, 0)
        q += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    return im
if __name__ == '__main__':
    clear(Image.open(sys.argv[1]), int(sys.argv[3]), int(sys.argv[4])).save(sys.argv[2])
