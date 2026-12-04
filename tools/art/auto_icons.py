"""2026-12-04: the Wayfinder's automatic switches: Auto Explore = the move cursor's boot, Auto Survey = the Survey
picture, Auto Dig = the Dig shovel, each in a gold frame (icons/common/cmd_auto_<mode>.png, 88x88)."""
import os
from PIL import Image, ImageDraw
A = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'art')
INK, GOLD, LIGHT = (29, 26, 34, 255), (232, 197, 71, 255), (255, 236, 150, 255)


def framed(src, size=88):
    im = Image.open(src).convert('RGBA'); im = im.crop(im.getbbox())
    inner = size - 22
    k = min(inner / im.width, inner / im.height)
    k = max(1, int(k)) if k >= 1 else k     # (whole-number enlargement keeps the pixels square)
    im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.NEAREST)
    out = Image.new('RGBA', (size, size), (0, 0, 0, 0)); d = ImageDraw.Draw(out)
    d.rounded_rectangle((1, 1, size - 2, size - 2), 10, fill=(58, 46, 30, 235), outline=INK, width=3)
    d.rounded_rectangle((4, 4, size - 5, size - 5), 8, outline=GOLD, width=3)
    d.rounded_rectangle((7, 7, size - 8, size - 8), 6, outline=LIGHT, width=1)
    out.alpha_composite(im, ((size - im.width) // 2, (size - im.height) // 2))
    return out


for mode, src in (('explore', os.path.join(A, 'ui', 'cursor_move.png')), ('survey', os.path.join(A, 'icons', 'common', 'cmd_survey.png')),
                  ('dig', os.path.join(A, 'icons', 'common', 'cmd_dig.png'))):
    framed(src).save(os.path.join(A, 'icons', 'common', f'cmd_auto_{mode}.png'))
print('ok')
