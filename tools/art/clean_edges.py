# Clean up a generated sprite: halve a 2x picture, drop stray pixels, and give the silhouette a solid 1-px outline.
import sys
from PIL import Image

OUT = (29, 26, 34, 255)


def halve_if_2x(im):
    px = im.load(); W, H = im.size
    if W % 2 == 0 and H % 2 == 0 and all(px[x, y] == px[x - x % 2, y - y % 2] for y in range(H) for x in range(W)):
        return im.resize((W // 2, H // 2), Image.NEAREST)
    return im


def dark(c):
    return c[3] > 128 and sum(c[:3]) < 150


def clean(im):
    im = im.convert('RGBA'); im = halve_if_2x(im)
    px = im.load(); W, H = im.size
    op = lambda x, y: 0 <= x < W and 0 <= y < H and px[x, y][3] > 128
    N4 = ((1, 0), (-1, 0), (0, 1), (0, -1))
    # 1) stray pixels: opaque with at most one opaque neighbour; light specks on the edge
    for _ in range(2):
        kill = [(x, y) for y in range(H) for x in range(W) if op(x, y) and sum(op(x + dx, y + dy) for dx, dy in N4) <= 1]
        for x, y in kill: px[x, y] = (0, 0, 0, 0)
    # 2) holes: transparent pixels enclosed on 3+ sides become outline
    for y in range(H):
        for x in range(W):
            if not op(x, y) and sum(op(x + dx, y + dy) for dx, dy in N4) >= 3:
                px[x, y] = OUT
    # 3) solid outline: every opaque pixel touching transparency becomes the outline colour,
    #    unless it is already dark (keeps the artist's own dark outline shapes)
    edge = [(x, y) for y in range(H) for x in range(W) if op(x, y) and not dark(px[x, y])
            and any(not op(x + dx, y + dy) for dx, dy in N4)]
    for x, y in edge: px[x, y] = OUT
    # 4) the existing near-black outline pixels unified to the outline colour
    for y in range(H):
        for x in range(W):
            if dark(px[x, y]) and any(not op(x + dx, y + dy) for dx, dy in N4): px[x, y] = OUT
    return im


if __name__ == '__main__':
    clean(Image.open(sys.argv[1])).save(sys.argv[2])
