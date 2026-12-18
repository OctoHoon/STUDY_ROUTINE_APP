"""방 테마(벽지·바닥) 그림을 코드로 그린다(기본 집 compose.py 와 같은 굵은 선 도트 결).
집 전체 크기 그림 assets/house/themes/<테마>.png 에 방마다 벽지 띠(3칸: 몰딩·벽지·징두리)와 바닥을 깐다.
앱은 테마를 고른 방 영역만 잘라 덮는다(문 통로는 이 그림의 바닥을 3칸 아래서 잘라 잇는다).
python3 tools/house/compose_themes.py
예전 PixelLab 타일판(tools/house/theme_tiles)은 무늬가 어수선해 12-18에 코드 그림으로 바꿈."""
import os, random, json, math
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__))
L = json.load(open(os.path.join(HERE, 'layout.json')))
T = L['tile']; WP = L['wall']; W, H = L['w'] * T, L['h'] * T
OUT = os.path.join(HERE, '..', '..', 'assets', 'house', 'themes')


def hx(s):
    s = s.lstrip('#'); return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def shade(c, k):
    """k<1 어둡게, k>1 밝게."""
    if k <= 1:
        return tuple(int(v * k) for v in c[:3]) + (255,)
    return tuple(int(v + (255 - v) * (k - 1)) for v in c[:3]) + (255,)


# ---------------------------------------------------------------- 벽지 무늬
def pat_stripes(d, px, box, c, wide=8, gap=8, soft=None):
    x0, y0, x1, y1 = box
    for x in range(x0, x1, wide + gap):
        d.rectangle((x, y0, min(x + wide - 1, x1 - 1), y1 - 1), fill=c)
        if soft: d.line((x, y0, x, y1 - 1), fill=soft)


def pat_dots(d, px, box, c, step=12, r=1, hi=None):
    x0, y0, x1, y1 = box
    for j, y in enumerate(range(y0 + 6, y1 - 3, step)):
        for x in range(x0 + 6 + (j % 2) * step // 2, x1 - 3, step):
            d.rectangle((x - r, y - r, x + r, y + r), fill=c)
            if hi: px[x - r, y - r] = hi


def pat_gingham(d, px, box, light, dark, s=8):
    x0, y0, x1, y1 = box
    for y in range(y0, y1):
        for x in range(x0, x1):
            a = ((x - x0) // s) % 2 == 0; b = ((y - y0) // s) % 2 == 0
            if a and b: px[x, y] = dark
            elif a or b: px[x, y] = light


def pat_diamonds(d, px, box, c, c2, step=16):
    x0, y0, x1, y1 = box
    for j, y in enumerate(range(y0 + 8, y1 - 4, step)):
        for x in range(x0 + 8 + (j % 2) * step // 2, x1 - 4, step):
            for dx, dy in ((0, -3), (-3, 0), (3, 0), (0, 3), (0, -2), (-2, 0), (2, 0), (0, 2)): px[x + dx, y + dy] = c
            px[x, y] = c2


def pat_lattice(d, px, box, line, dot):
    """금빛 사선 격자 + 교차점 장식(저택)."""
    x0, y0, x1, y1 = box
    s = 16
    for y in range(y0, y1):
        for x in range(x0, x1):
            u = (x - x0 + y - y0) % s; v = (x - x0 - (y - y0)) % s
            if u == 0 or v == 0: px[x, y] = line
    for y in range(y0 + s // 2, y1, s):
        for x in range(x0 + (((y - y0) // (s // 2)) % 2) * (s // 2), x1, s):
            if x0 + 1 < x < x1 - 2 and y0 + 1 < y < y1 - 2:
                for dx, dy in ((0, 0), (1, 0), (0, 1), (-1, 0), (0, -1)): px[x + dx, y + dy] = dot


def star(px, x, y, c, big=False):
    pts = [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)]
    if big: pts += [(2, 0), (-2, 0), (0, 2), (0, -2)]
    for dx, dy in pts: px[x + dx, y + dy] = c


def pat_stars(d, px, box, c, c2, rnd):
    x0, y0, x1, y1 = box
    for j, y in enumerate(range(y0 + 8, y1 - 4, 14)):
        for x in range(x0 + 8 + (j % 2) * 10, x1 - 6, 20):
            jx = x + rnd.randint(-2, 2); jy = y + rnd.randint(-2, 2)
            if rnd.random() < 0.18:   # 초승달
                d.ellipse((jx - 3, jy - 3, jx + 3, jy + 3), fill=c2)
                d.ellipse((jx - 1, jy - 4, jx + 4, jy + 2), fill=None)
                for yy in range(jy - 4, jy + 3):
                    for xx in range(jx - 1, jx + 5):
                        if (xx - jx - 1.5) ** 2 + (yy - jy + 1) ** 2 < 9: px[xx, yy] = BG[0]
            else:
                star(px, jx, jy, c if rnd.random() < 0.7 else c2, big=rnd.random() < 0.3)


def leaf(px, x, y, c, c2, flip=False):
    """작은 잎(약 8×5px): 잎몸 + 가운데 잎맥 + 꼭지."""
    rows = {-2: range(3, 6), -1: range(1, 7), 0: range(0, 8), 1: range(1, 7), 2: range(3, 6)}
    for dy, xs in rows.items():
        for dx in xs:
            px[x - dx if flip else x + dx, y + dy] = c
    for dx in range(0, 7): px[x - dx if flip else x + dx, y] = c2
    px[x + 1 if flip else x - 1, y + 1] = c2


def pat_leaves(d, px, box, c, c2, rnd):
    x0, y0, x1, y1 = box
    for j, y in enumerate(range(y0 + 9, y1 - 5, 16)):
        for x in range(x0 + 10 + (j % 2) * 12, x1 - 10, 24):
            leaf(px, x, y + rnd.randint(-1, 1), c, c2, flip=(j + x // 24) % 2 == 0)


def pat_scales(d, px, box, c, edge, hi):
    """물고기 비늘(인어)."""
    x0, y0, x1, y1 = box
    s = 12
    for j, y in enumerate(range(y0 - s // 2, y1 + s, s // 2)):
        off = (j % 2) * s // 2
        for x in range(x0 - s + off, x1 + s, s):
            for yy in range(y, y + s // 2 + 1):
                for xx in range(x, x + s):
                    if not (x0 <= xx < x1 and y0 <= yy < y1): continue
                    rr = (xx - x - s / 2 + 0.5) ** 2 + (yy - y) ** 2
                    if rr <= (s / 2) ** 2:
                        px[xx, yy] = edge if rr > (s / 2 - 1.2) ** 2 else (hi if rr < 4 else c)


def cloud(d, x, y, c, edge):
    for (cx, cy, r) in ((0, 0, 5), (6, -2, 6), (12, 0, 5), (6, 2, 5)):
        d.ellipse((x + cx - r, y + cy - r, x + cx + r, y + cy + r), fill=edge)
    for (cx, cy, r) in ((0, 0, 4), (6, -2, 5), (12, 0, 4), (6, 2, 4)):
        d.ellipse((x + cx - r, y + cy - r, x + cx + r, y + cy + r), fill=c)


def pat_clouds(d, px, box, c, edge, rnd):
    x0, y0, x1, y1 = box
    for j, y in enumerate(range(y0 + 12, y1 - 8, 24)):
        for x in range(x0 + 8 + (j % 2) * 22, x1 - 20, 44):
            cloud(d, x + rnd.randint(-3, 3), y + rnd.randint(-2, 2), c, edge)
    pat_dots(d, px, box, shade(c, 0.97), step=22, r=0)


def flake(px, x, y, c):
    for k in range(-3, 4):
        px[x + k, y] = c; px[x, y + k] = c
        if abs(k) <= 2: px[x + k, y + k] = c; px[x + k, y - k] = c


def pat_snow(d, px, box, c, c2, rnd):
    x0, y0, x1, y1 = box
    for j, y in enumerate(range(y0 + 9, y1 - 5, 15)):
        for x in range(x0 + 9 + (j % 2) * 12, x1 - 6, 24):
            flake(px, x, y, c)
            px[x + 12 - (j % 2) * 24 if x + 12 < x1 - 2 else x, y + 7 if y + 7 < y1 - 1 else y] = c2


def sakura(px, x, y, petal, center):
    """다섯 잎 벚꽃(지름 약 9px)."""
    edge = shade(petal, 0.82)
    for a in range(5):
        ang = -math.pi / 2 + a * 2 * math.pi / 5
        cx, cy = x + 3 * math.cos(ang), y + 3 * math.sin(ang)
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                if abs(dx) + abs(dy) < 2: px[int(round(cx + dx)), int(round(cy + dy))] = petal
        px[int(round(x + 4.6 * math.cos(ang))), int(round(y + 4.6 * math.sin(ang)))] = edge
    for dx, dy in ((0, 0), (1, 0), (0, 1), (-1, 0), (0, -1)): px[x + dx, y + dy] = shade(petal, 1.25)
    px[x, y] = center


def pat_sakura(d, px, box, petal, center, petal2, rnd):
    x0, y0, x1, y1 = box
    for j, y in enumerate(range(y0 + 10, y1 - 6, 18)):
        for x in range(x0 + 10 + (j % 2) * 14, x1 - 8, 28):
            sakura(px, x + rnd.randint(-2, 2), y + rnd.randint(-1, 1), petal if rnd.random() < 0.7 else petal2, center)
            if rnd.random() < 0.6:   # 흩날리는 꽃잎
                fx, fy = x + 12, y + 7
                if fx + 1 < x1 and fy + 1 < y1:
                    px[fx, fy] = petal2; px[fx + 1, fy] = petal2; px[fx, fy + 1] = petal


def pat_neon(d, px, box, c1, c2, rnd):
    """오락실: 진한 바탕에 네온 지그재그 두 줄 + 작은 별빛."""
    x0, y0, x1, y1 = box
    for (yy, c) in ((y0 + 14, c1), (y0 + 40, c2)):
        if yy + 6 >= y1: continue
        for x in range(x0, x1):
            k = (x - x0) % 12
            y = yy + (k if k < 6 else 12 - k)
            px[x, y] = c; px[x, y + 1] = c
    for _ in range((x1 - x0) // 10):
        x = rnd.randrange(x0 + 2, x1 - 2); y = rnd.randrange(y0 + 2, y1 - 2)
        if px[x, y] == BG[0]: px[x, y] = (255, 255, 255, 255)


def pat_candy(d, px, box, c, c2):
    pat_dots(d, px, box, c, step=12, r=1, hi=c2)


# ---------------------------------------------------------------- 징두리(아래 한 칸)
def wains_panel(d, px, box, c, line, dark):
    x0, y0, x1, y1 = box
    d.rectangle(box[:2] + (x1 - 1, y1 - 1), fill=c)
    for x in range(x0, x1, 16): d.line((x, y0 + 4, x, y1 - 1), fill=line)
    d.rectangle((x0, y0, x1 - 1, y0 + 3), fill=line); d.line((x0, y0, x1 - 1, y0), fill=dark)


def wains_bead(d, px, box, c, line, dark):
    x0, y0, x1, y1 = box
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=c)
    for x in range(x0 + 3, x1, 6): d.line((x, y0 + 4, x, y1 - 1), fill=line)
    d.rectangle((x0, y0, x1 - 1, y0 + 3), fill=shade(c, 1.15)); d.line((x0, y0 + 3, x1 - 1, y0 + 3), fill=dark)
    d.line((x0, y0, x1 - 1, y0), fill=dark)


def wains_tiles(d, px, box, c, line, dark, s=8):
    x0, y0, x1, y1 = box
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=c)
    for x in range(x0, x1, s): d.line((x, y0, x, y1 - 1), fill=line)
    for y in range(y0, y1, s): d.line((x0, y, x1 - 1, y), fill=line)
    for y in range(y0 + 1, y1, s):
        for x in range(x0 + 1, x1, s): px[x, y] = shade(c, 1.2)
    d.line((x0, y0, x1 - 1, y0), fill=dark)


def wains_stone(d, px, box, c, line, dark):
    x0, y0, x1, y1 = box
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=c)
    for j, y in enumerate(range(y0, y1, 9)):
        d.line((x0, y, x1 - 1, y), fill=line)
        for x in range(x0 + (j % 2) * 10, x1, 20): d.line((x, y, x, min(y + 8, y1 - 1)), fill=line)
        d.line((x0, y + 1, x1 - 1, y + 1), fill=shade(c, 1.12))
    d.line((x0, y0, x1 - 1, y0), fill=dark)


def wains_candy(d, px, box, c, c2, dark):
    x0, y0, x1, y1 = box
    for y in range(y0, y1):
        for x in range(x0, x1):
            px[x, y] = c if ((x - x0) + (y - y0)) // 6 % 2 == 0 else c2
    d.rectangle((x0, y0, x1 - 1, y0 + 2), fill=shade(c2, 1.1)); d.line((x0, y0 + 3, x1 - 1, y0 + 3), fill=dark)


def wains_log(d, px, box, c, line, dark):
    x0, y0, x1, y1 = box
    for j, y in enumerate(range(y0, y1, 10)):
        h = min(10, y1 - y)
        d.rectangle((x0, y, x1 - 1, y + h - 1), fill=c)
        d.line((x0, y, x1 - 1, y), fill=shade(c, 1.18))
        d.line((x0, y + h - 1, x1 - 1, y + h - 1), fill=line)
        for x in range(x0 + 7 + j * 5 % 13, x1, 23): d.line((x, y + 4, x + 4, y + 4), fill=line)
    d.line((x0, y0, x1 - 1, y0), fill=dark)


def wains_neon(d, px, box, c, line, dark):
    x0, y0, x1, y1 = box
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=c)
    for x in range(x0, x1, 16): d.rectangle((x + 2, y0 + 7, x + 13, y1 - 6), outline=line)
    d.line((x0, y0 + 2, x1 - 1, y0 + 2), fill=line); d.line((x0, y0, x1 - 1, y0), fill=dark)


# ---------------------------------------------------------------- 바닥
def fl_planks(px, rnd, box, cols, seam, hi, sh, ph=14):
    x0, y0, x1, y1 = box
    y = y0
    while y < y1:
        h = min(ph, y1 - y); x = x0 - rnd.randint(0, 80)
        while x < x1:
            Lp = rnd.randint(60, 120); c = rnd.choice(cols)
            for yy in range(y, y + h):
                for xx in range(max(x, x0), min(x + Lp, x1)):
                    px[xx, yy] = hi if yy == y else (sh if yy >= y + h - 3 else c)
            for _ in range(rnd.randint(1, 3)):
                gy = y + rnd.randint(4, max(4, h - 5)); gx = x + rnd.randint(4, max(5, Lp - 20)); gl = rnd.randint(6, 16)
                for xx in range(max(gx, x0), min(gx + gl, x1, x + Lp - 1)): px[xx, gy] = sh
            if x0 <= x + Lp - 1 < x1:
                for yy in range(y, y + h): px[x + Lp - 1, yy] = seam
            x += Lp
        for xx in range(x0, x1): px[xx, y + h - 1] = seam
        y += h


def fl_check(px, box, a, b, s, grout=None, hi=None):
    x0, y0, x1, y1 = box
    for yy in range(y0, y1):
        for xx in range(x0, x1):
            i = ((xx - x0) // s + (yy - y0) // s) % 2
            c = a if i == 0 else b
            if hi and ((xx - x0) % s == 1 and (yy - y0) % s < s - 2 or (yy - y0) % s == 1 and (xx - x0) % s < s - 2): c = shade(c, hi)
            if grout and ((xx - x0) % s == 0 or (yy - y0) % s == 0): c = grout
            px[xx, yy] = c


def fl_herring(px, box, a, b, line):
    """헤링본 마루(저택)."""
    x0, y0, x1, y1 = box
    L, Wd = 16, 4
    for yy in range(y0, y1):
        for xx in range(x0, x1):
            u = xx - x0; v = yy - y0
            blk = (u // L + v // L) % 2
            if blk == 0:
                k = (u + (v // L) * 3) % Wd; edge = (v % L == 0)
            else:
                k = (v + (u // L) * 3) % Wd; edge = (u % L == 0)
            c = a if ((u // Wd if blk else v // Wd) + (u // L)) % 2 == 0 else b
            if k == 0 or edge: c = line
            px[xx, yy] = c


def fl_flag(px, rnd, box, cols, grout, hi):
    """크고 작은 돌판(마법사)."""
    x0, y0, x1, y1 = box
    for yy in range(y0, y1):
        for xx in range(x0, x1): px[xx, yy] = grout
    y = y0
    row = 0
    while y < y1:
        h = 24 if row % 2 == 0 else 20
        x = x0 - (row % 2) * 14
        while x < x1:
            w = rnd.choice((24, 28, 32))
            c = rnd.choice(cols)
            for yy in range(y + 1, min(y + h - 1, y1)):
                for xx in range(max(x + 1, x0), min(x + w - 1, x1)):
                    px[xx, yy] = hi if yy == y + 1 or xx == x + 1 else c
            x += w
        y += h; row += 1


def fl_carpet(px, rnd, box, base, dots, border=None):
    x0, y0, x1, y1 = box
    for yy in range(y0, y1):
        for xx in range(x0, x1):
            px[xx, yy] = base
    for j, yy in enumerate(range(y0 + 6, y1 - 2, 14)):
        for xx in range(x0 + 6 + (j % 2) * 9, x1 - 2, 18):
            c = dots[(xx // 12 + j) % len(dots)]
            for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)) if (xx + j) % 3 else ((0, 0), (1, 1), (2, 0), (0, 2)):
                if xx + dx < x1 and yy + dy < y1: px[xx + dx, yy + dy] = c


def fl_waffle(px, box, a, line, hi):
    x0, y0, x1, y1 = box
    for yy in range(y0, y1):
        for xx in range(x0, x1):
            u = (xx - x0) % 16; v = (yy - y0) % 16
            c = a
            if u < 3 or v < 3: c = line
            elif u == 3 or v == 3: c = hi
            px[xx, yy] = c


def fl_marble(px, rnd, box, a, b, grout, vein):
    """크림·회색 대리석 체크(저택)."""
    x0, y0, x1, y1 = box
    s = 32
    for yy in range(y0, y1):
        for xx in range(x0, x1):
            i = ((xx - x0) // s + (yy - y0) // s) % 2
            c = a if i == 0 else b
            u, v = (xx - x0) % s, (yy - y0) % s
            if u == 1 or v == 1: c = shade(c, 1.06)
            if u == 0 or v == 0: c = grout
            px[xx, yy] = c
    for _ in range((x1 - x0) * (y1 - y0) // 900):
        x = rnd.randrange(x0 + 2, x1 - 2); y = rnd.randrange(y0 + 2, y1 - 2)
        for k in range(rnd.randint(4, 9)):
            if x0 < x < x1 - 1 and y0 < y < y1 - 1 and px[x, y] != grout: px[x, y] = vein
            x += rnd.choice((1, 1, 0)); y += rnd.choice((1, 0, -1))


def fl_tatami(px, box, a, b, line):
    x0, y0, x1, y1 = box
    for yy in range(y0, y1):
        for xx in range(x0, x1):
            u = xx - x0; v = yy - y0
            vert = ((u // 32) + (v // 64)) % 2 == 0
            c = a if (u if vert else v) % 3 else b
            if (vert and u % 32 == 0) or (not vert and v % 32 == 0) or (v % 64 == 0): c = line
            px[xx, yy] = c


# ---------------------------------------------------------------- 테마 설계
BG = [None]
THEMES = {
    # 농장 오두막: 노란 체크 벽지 + 흰 판자 징두리, 꿀색 넓은 마루
    'farm': dict(bg='#f6e4a8', pattern=lambda d, px, b, r: pat_gingham(d, px, b, hx('#f0d48a'), hx('#e7c06c')),
                 mold=('#c8553d', '#8c2f22'), wains=('bead', '#f4efe2', '#d6cdb7', '#8a7d64'),
                 floor=('planks', ['#d79a4e', '#cf9046', '#dea458', '#c98a42'], '#8a5626', '#e8b46c', '#b97c3a')),
    # 마법사의 탑: 남색 별·달 벽지 + 돌 징두리, 보랏빛 돌판 바닥
    'wizard': dict(bg='#2f2a5e', pattern=lambda d, px, b, r: pat_stars(d, px, b, hx('#ffd96a'), hx('#c9c2ff'), r),
                   mold=('#c9a640', '#6a5418'), wains=('panel', '#5b3f63', '#432c4a', '#241629'),
                   floor=('flag', ['#8c86a8', '#837d9e', '#9690b1', '#7d7798'], '#5b5674', '#a8a2c4')),
    # 럭셔리 저택: 크림 바탕 금빛 격자 + 흰 패널 징두리, 호두색 헤링본
    'luxury': dict(bg='#f7efdc', pattern=lambda d, px, b, r: pat_lattice(d, px, b, hx('#e2cf9c'), hx('#c9a447')),
                   mold=('#c9a447', '#7c6020'), wains=('panel', '#fbf7ee', '#d8cfb8', '#a8935e'),
                   floor=('marble', '#f6f1e7', '#ddd6ca', '#c9a447', '#cfc6b6')),
    # 바닷가 집: 하늘색·흰 세로 줄 + 흰 판자, 바랜 모래빛 마루
    'beach': dict(bg='#bfe6ef', pattern=lambda d, px, b, r: pat_stripes(d, px, b, hx('#f3fbfc'), wide=10, gap=10),
                  mold=('#f6f1e4', '#8fb7c2'), wains=('bead', '#ffffff', '#d5e6ea', '#7fa8b3'),
                  floor=('planks', ['#e8d2a8', '#e2caa0', '#eddab4', '#dcc296'], '#a98d62', '#f6e6c4', '#ccb084')),
    # 숲속 요정 나무집: 세이지 잎 무늬 + 통나무 징두리, 짙은 나무 마루
    'forest': dict(bg='#cfe2b8', pattern=lambda d, px, b, r: pat_leaves(d, px, b, hx('#8fbf6a'), hx('#5f9a48'), r),
                   mold=('#7a5a3a', '#4a3222'), wains=('log', '#9a6a42', '#6a4428', '#3e2818'),
                   floor=('planks', ['#a8744a', '#9e6c44', '#b27c50', '#96663e'], '#5e3a22', '#c08a5c', '#8a5a36')),
    # 인어 왕국: 산호빛 비늘 벽지 + 진주 타일, 청록 체크 타일
    'mermaid': dict(bg='#ffd9d2', pattern=lambda d, px, b, r: pat_scales(d, px, b, hx('#ffc4bb'), hx('#f29c93'), hx('#fff0ea')),
                    mold=('#f7f2ff', '#9b8fc0'), wains=('tiles', '#e9e4fb', '#c9c0ea', '#8d83b4'),
                    floor=('check', '#6cc7c2', '#5ab8b5', 16, '#3f9896', 1.15)),
    # 하늘섬: 하늘색 구름 벽지 + 흰 판자, 연보라 바닥 타일
    'sky': dict(bg='#a9d8f5', pattern=lambda d, px, b, r: pat_clouds(d, px, b, hx('#ffffff'), hx('#d8eefc'), r),
                mold=('#ffffff', '#8bb8d6'), wains=('bead', '#ffffff', '#dceaf5', '#8bb8d6'),
                floor=('check', '#ece8fb', '#e1dcf6', 32, '#c6bfe6', 1.04)),
    # 달콤 과자집: 딸기우유 물방울 + 사탕 줄무늬, 와플 바닥
    'candy': dict(bg='#ffc8d8', pattern=lambda d, px, b, r: pat_candy(d, px, b, hx('#ffffff'), hx('#fff4f7')),
                  mold=('#8a4a2a', '#5a2c18'), wains=('candy', '#ffffff', '#f06c8c', '#b23a58'),
                  floor=('waffle', '#e7b46e', '#c98b45', '#f2cb8c')),
    # 눈꽃 오두막: 얼음빛 눈송이 + 통나무, 따뜻한 마루
    'snow': dict(bg='#d6ebf7', pattern=lambda d, px, b, r: pat_snow(d, px, b, hx('#ffffff'), hx('#b8d8ec'), r),
                 mold=('#ffffff', '#8fb3c9'), wains=('log', '#a8764c', '#74492c', '#4a2c1a'),
                 floor=('planks', ['#c78d58', '#bd8350', '#d09862', '#b67c4a'], '#7a4a2a', '#dcaa72', '#a86e40')),
    # 벚꽃 정원: 연분홍 벚꽃 + 밝은 나무 징두리, 다다미 바닥
    'blossom': dict(bg='#fff0f2', pattern=lambda d, px, b, r: pat_sakura(d, px, b, hx('#f9b3c6'), hx('#e8607e'), hx('#fdd3de'), r),
                    mold=('#d9a77a', '#8c6440'), wains=('panel', '#e8c9a2', '#c9a47a', '#8c6440'),
                    floor=('tatami', '#d9d79a', '#cfcc8c', '#8f8b52')),
    # 반짝 오락실: 남색 네온 지그재그 + 네온 테 징두리, 별무늬 카펫
    'arcade': dict(bg='#232046', pattern=lambda d, px, b, r: pat_neon(d, px, b, hx('#4fe3e8'), hx('#ff6fd0'), r),
                   mold=('#ff6fd0', '#7a2a66'), wains=('neon', '#1a1836', '#4fe3e8', '#0e0c20'),
                   floor=('carpet', '#2c2a5c', ['#ffd35a', '#4fe3e8', '#ff6fd0', '#8f7bff'])),
}


def paper(img, d, px, x0, y0, w, h, sp, rnd):
    bg = hx(sp['bg']); BG[0] = bg
    mold, molddark = hx(sp['mold'][0]), hx(sp['mold'][1])
    wy = y0 + h - T + 2
    d.rectangle((x0, y0, x0 + w - 1, y0 + h - 1), fill=bg)
    sp['pattern'](d, px, (x0, y0 + 6, x0 + w, wy - 1), rnd)
    # 천장 몰딩
    d.rectangle((x0, y0, x0 + w - 1, y0 + 4), fill=mold)
    d.line((x0, y0 + 1, x0 + w - 1, y0 + 1), fill=shade(mold, 1.2))
    d.line((x0, y0 + 5, x0 + w - 1, y0 + 5), fill=molddark)
    kind, c, line, dark = sp['wains']
    c, line, dark = hx(c), hx(line), hx(dark)
    box = (x0, wy, x0 + w, y0 + h - 5)
    {'panel': wains_panel, 'bead': wains_bead, 'tiles': wains_tiles, 'stone': wains_stone,
     'candy': wains_candy, 'log': wains_log, 'neon': wains_neon}[kind](d, px, box, c, line, dark)
    # 걸레받이
    d.rectangle((x0, y0 + h - 5, x0 + w - 1, y0 + h - 1), fill=dark)
    d.line((x0, y0 + h - 5, x0 + w - 1, y0 + h - 5), fill=shade(dark, 1.4))


def floor(px, rnd, box, f):
    k = f[0]
    if k == 'planks': fl_planks(px, rnd, box, [hx(c) for c in f[1]], hx(f[2]), hx(f[3]), hx(f[4]))
    elif k == 'check': fl_check(px, box, hx(f[1]), hx(f[2]), f[3], hx(f[4]), f[5])
    elif k == 'marble': fl_marble(px, rnd, box, hx(f[1]), hx(f[2]), hx(f[3]), hx(f[4]))
    elif k == 'herring': fl_herring(px, box, hx(f[1]), hx(f[2]), hx(f[3]))
    elif k == 'flag': fl_flag(px, rnd, box, [hx(c) for c in f[1]], hx(f[2]), hx(f[3]))
    elif k == 'carpet': fl_carpet(px, rnd, box, hx(f[1]), [hx(c) for c in f[2]])
    elif k == 'waffle': fl_waffle(px, box, hx(f[1]), hx(f[2]), hx(f[3]))
    elif k == 'tatami': fl_tatami(px, box, hx(f[1]), hx(f[2]), hx(f[3]))


def dark_rows(px, x0, y0, w, rows):
    for k, a in enumerate(rows):
        for xx in range(x0, x0 + w):
            p = px[xx, y0 + k]; px[xx, y0 + k] = (p[0] * (255 - a) // 255, p[1] * (255 - a) // 255, p[2] * (255 - a) // 255, 255)


def build(th, sp):
    rnd = random.Random(11)
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(img); px = img.load()
    for r in L['rooms']:
        if r.get('kind') in ('yard', 'green'): continue
        x, y, w, h = r['x'] * T, r['y'] * T, r['w'] * T, r['h'] * T
        paper(img, d, px, x, y, w, WP * T, sp, rnd)
        floor(px, rnd, (x, y + WP * T, x + w, y + h), sp['floor'])
        dark_rows(px, x, y + WP * T, w, (70, 60, 45, 30, 18))
    return img


if __name__ == '__main__':
    import sys
    os.makedirs(OUT, exist_ok=True)
    only = sys.argv[1:]
    for th, sp in THEMES.items():
        if only and th not in only: continue
        img = build(th, sp)
        img.save(os.path.join(OUT, f'{th}.png'), optimize=True)
        print(th, os.path.getsize(os.path.join(OUT, f'{th}.png')) // 1024, 'KB')
    # 상점 카드 그림: 거실 벽지+바닥 일부(6×4칸).
    r = [x for x in L['rooms'] if x['id'] == 6][0]
    box = (r['x'] * T + 2 * T, r['y'] * T, (r['x'] + 8) * T, (r['y'] + 4) * T)
    for th in ['basic', *THEMES]:
        src = os.path.join(HERE, '..', '..', 'assets', 'house', 'house_0.png') if th == 'basic' else os.path.join(OUT, f'{th}.png')
        Image.open(src).convert('RGBA').crop(box).save(os.path.join(OUT, f'{th}_thumb.png'))
