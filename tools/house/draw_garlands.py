"""벽 줄 장식(깃발 줄·꼬마전구)을 코드로 그린다 -> assets/house/wall/dec_bunting.png, dec_lights.png

12-29: 예전 깃발 줄은 양 끝에 초록 기둥이 그려져 있어 이어 걸면 벽 중간마다 기둥이 섰고, 둘 다 줄여 그려
도트가 뭉개졌다. 앱이 한 장을 폭 62·높이 26으로 이어 붙이므로(house_stage _Garland) 그 크기 그대로 도트 1배로 그린다.
양 끝 높이가 같아 이어 붙여도 줄이 끊기지 않는다.
"""
import os
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), '../../assets/house/wall')
W, H = 62, 26


def hexa(s):
    return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def sag(x, top, depth):
    t = (x - (W - 1) / 2) / ((W - 1) / 2)
    return round(top + depth * (1 - t * t))


def rope(im, top, depth, dark, light):
    for x in range(W):
        y, n = sag(x, top, depth), sag(min(x + 1, W - 1), top, depth)
        for yy in range(min(y, n), max(y, n) + 1):
            im.putpixel((x, yy), light)
            im.putpixel((x, yy + 1), dark)


def bunting():
    im = Image.new('RGBA', (W, H))
    line = hexa('5a3b32')
    cols = [('f08a94', 'c9606f'), ('f7c873', 'd99a45'), ('8cc9dd', '5b9dba'), ('a9d48a', '78ad5e'), ('f4efe2', 'd3c6ae'), ('c3a6e0', '9478b8')]
    for i, (a, b) in enumerate(cols):
        x0 = 1 + i * 10  # 깃발 폭 9, 사이 1
        cy = sag(x0 + 4, 2, 7) + 1
        for r in range(11):
            half = 4 - (r * 4) // 10
            for dx in range(-half, half + 1):
                edge = abs(dx) == half or r == 10
                c = line if edge else hexa(b if dx > half // 2 or r < 2 else a)
                im.putpixel((x0 + 4 + dx, cy + r), c)
    rope(im, 2, 7, line, hexa('a87c5c'))
    return im


def lights():
    im = Image.new('RGBA', (W, H))
    rope(im, 2, 9, hexa('2b2a3a'), hexa('4c4b62'))
    bulb = ['.ccc.', '.ccc.', 'oyyyo', 'ywwyo', 'ywyyo', 'oyyoo', '.ooo.']
    pal = {'c': hexa('6b4a34'), 'o': hexa('d9822b'), 'y': hexa('ffd257'), 'w': hexa('fff6cf')}
    for i in range(5):
        cx = 6 + round(i * 12.4)
        y = sag(cx, 2, 9) + 2
        for r, row in enumerate(bulb):
            for k, ch in enumerate(row):
                if ch != '.':
                    im.putpixel((cx - 2 + k, y + r), pal[ch])
    return im


bunting().save(os.path.join(OUT, 'dec_bunting.png'))
lights().save(os.path.join(OUT, 'dec_lights.png'))
