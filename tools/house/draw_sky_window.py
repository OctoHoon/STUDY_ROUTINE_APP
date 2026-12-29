"""구름 창문(낮·밤)을 코드로 그린다 -> assets/house/wall/win_sky.png, win_sky_night.png

12-29 사용자: 비스듬해 보이니 정면으로. 예전 그림은 창살과 구름이 오른쪽으로 기울어 있었다.
구름은 좌우가 같은 동그라미 묶음, 창살은 반듯한 네모로 그린다. 도트 1배(52x52).
"""
import os
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), '../../assets/house/wall')
S = 52
LINE, WHITE, SHADE, SHADE2 = (89, 44, 17, 255), (255, 255, 255, 255), (238, 225, 214, 255), (222, 206, 194, 255)
CIRCLES = [(25.5, 11.4, 11.2), (12.6, 13.6, 9.8), (38.4, 13.6, 9.8), (9.4, 27, 9.2), (41.6, 27, 9.2),
           (13, 39.6, 9.8), (38, 39.6, 9.8), (25.5, 41.2, 10.2)]


def cloud(x, y):
    if 12 <= x <= 39 and 12 <= y <= 40:
        return True
    return any((x - a) ** 2 + (y - b) ** 2 <= r * r for a, b, r in CIRCLES)


def draw(night):
    im = Image.new('RGBA', (S, S))
    p = im.load()
    ins = lambda x, y: 0 <= x < S and 0 <= y < S and cloud(x, y)
    for y in range(S):
        for x in range(S):
            if not ins(x, y):
                continue
            if not all(ins(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                p[x, y] = LINE
            elif not (ins(x, y + 2) and ins(x, y + 3)):
                p[x, y] = SHADE2
            elif not (ins(x, y + 4) and ins(x, y + 5) and ins(x + 2, y + 2)):
                p[x, y] = SHADE
            else:
                p[x, y] = WHITE
    # 창틀: 바깥 그늘 → 갈색 테두리 → 크림 살 → 유리 네 장.
    box = lambda x0, y0, x1, y1, c: [p.__setitem__((x, y), c) for y in range(y0, y1 + 1) for x in range(x0, x1 + 1)]
    box(12, 13, 39, 41, SHADE)
    box(13, 13, 38, 40, LINE)
    box(14, 14, 37, 39, (255, 250, 238, 255))
    box(14, 39, 37, 39, (231, 217, 203, 255))
    for gx in (16, 27):
        for gy in (16, 28):
            box(gx - 1, gy - 1, gx + 9, gy + 10, (130, 101, 77, 255))
            for y in range(gy, gy + 10):
                t = (y - 15) / 24
                a, b = ((36, 46, 112), (26, 32, 82)) if night else ((139, 192, 235), (165, 209, 238))
                box(gx, y, gx + 8, y, tuple(round(m + (n - m) * t) for m, n in zip(a, b)) + (255,))
    if night:
        for i, q in enumerate(((17, 18), (22, 23), (30, 22), (34, 18), (19, 35), (23, 30), (29, 36), (34, 31))):
            p[q] = (255, 232, 150, 255) if i % 2 else (225, 235, 255, 255)
    else:
        for x0, y0, n in ((18, 22, 4), (30, 21, 3), (18, 35, 3), (29, 35, 4)):
            for k in range(n):
                p[x0 + k, y0 - k] = p[x0 + k + 1, y0 - k] = (222, 240, 251, 255)
    for x, y in ((13, 9), (38, 9), (25, 6), (6, 24), (45, 24), (8, 32), (43, 32), (12, 43), (39, 43), (25, 45)):
        for a, b, c in ((0, 0, (255, 226, 122)), (0, -1, (255, 212, 40)), (-1, 0, (247, 190, 46)), (1, 0, (255, 212, 40)), (0, 1, (240, 165, 38))):
            p[x + a, y + b] = c + (255,)
    return im


draw(False).save(os.path.join(OUT, 'win_sky.png'))
draw(True).save(os.path.join(OUT, 'win_sky_night.png'))
