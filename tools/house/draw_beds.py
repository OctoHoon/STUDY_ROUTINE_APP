"""침대 그림(12-27 사용자: 다른 가구처럼 비스듬히 내려다본 모습으로). python3 tools/house/draw_beds.py
세로(머리판이 뒤) = tools/house/beds/<이름>.png 를 다듬어 bed_<이름>_front.png,
가로(머리가 왼쪽) = 바탕 그림 beds/side_base.png(둥근 머리판·폭신한 베개)에 세로 그림의 이불 무늬·색을 입혀 bed_<이름>.png.
색 맞추기(tone.py)까지 여기서 한다. 그린 뒤 shadow_shapes.py 와 furniture_sizes.py 를 다시 돌린다. 바구니(bed_basket)는 방향이 하나라 여기 없다."""
import math, os
from PIL import Image, ImageDraw
from tone import tone
HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, '..', '..', 'assets', 'house', 'furniture')
EDGE = 49   # 가로 침대 이불 윗면이 앞으로 꺾이는 줄


def hx(s): return tuple(int(s[i:i+2], 16) for i in (0, 2, 4)) + (255,)


def mul(c, k): return tuple(min(255, int(v*k)) for v in c[:3]) + (255,)


# wood=(바탕, 어두운 결, 밝은 모서리), cap=머리판 꼭대기 장식, cloth=(베개, 베개 그늘), fold=(이불깃, 그늘),
# tex=세로 그림에서 이불 무늬를 뜰 자리, turn=무늬를 돌려야 하는가(줄무늬), deco=베개 위 장식 자리.
BEDS = {
    'quilt':  dict(line='000000', wood=('7a4811', '59310a', 'a3641c'), cloth=('f6dfb6', 'dcb888'), fold=('9ecde5', '70a0b6'), tex=(23, 57, 47, 81)),
    'cloud':  dict(line='5f5482', end='cloud', wood=('d9d3e8', 'b9aed2', 'ffffff'), cloth=('ffffff', 'd5d2e4'), fold=('ffffff', 'cfc9e2'), tex=(20, 60, 58, 80), deco=(29, 28, 51, 47)),
    'canopy': dict(line='2a0716', wood=('ea6da6', 'c23f7d', 'ffa3cc'), cloth=('f6b7dc', 'd884b4'), fold=('ffffff', 'dcd3dc'), tex=(22, 63, 56, 95), deco=(29, 29, 51, 48), bow=(5, 6, 19, 19)),
    'farm':   dict(line='000000', wood=('4a2a14', '321a0b', '6b4122'), cloth=('f3e3bb', 'cdb888'), fold=('f3e3bb', 'cdb888'), tex=(8, 52, 44, 86)),
    'wizard': dict(line='000000', wood=('6b2d12', '481a08', '96482a'), cap='ball', cloth=('f0f0f0', 'bfbfc4'), fold=('f0f0f0', 'c4c4ca'), tex=(12, 54, 66, 88)),
    'luxury': dict(line='000000', wood=('4a2a0c', '2e1805', 'e0a53c'), cap='gold', cloth=('fbf3cf', 'd8c795'), fold=('5e0f18', '40060e'), trim='e8ad3e', tex=(14, 58, 68, 90)),
    'beach':  dict(line='000000', wood=('b9782a', '8a5316', 'dca255'), cloth=('f4f4f6', 'c5cbdc'), fold=('f4f4f6', 'c5cbdc'), tex=(20, 58, 60, 88), turn=True, deco=(26, 17, 54, 40)),
    'clam':   dict(line='2c0a14', end='clam', wood=('ec8fa0', 'c4566e', 'ffd0d6'), cloth=('ffc6d0', 'e08c9e'), fold=('ffb0bf', 'dd8496'), tex=(20, 64, 58, 81), pearl=True),
    'log':    dict(line='000000', wood=('6b3d17', '4a270c', '94602c'), cloth=('95602f', '6b3d17'), fold=('f0dfc0', 'c8b48e'), tex=(14, 50, 66, 84)),
    'wings':  dict(line='000000', wood=('d99a14', 'a56c06', 'ffd968'), cloth=('ffffff', 'cfd8ec'), fold=('ffffff', 'cfd8ec'), tex=(18, 64, 62, 82), wing=(2, 3, 21, 33)),
}


def cut(v, box):
    """베개 위 장식만 오려 낸다(붉거나 노란 점)."""
    c = v.crop(box); p = c.load()
    for y in range(c.height):
        for x in range(c.width):
            r, g, b, a = p[x, y]
            if not (a > 128 and r - b > 55): p[x, y] = (0, 0, 0, 0)
    seen, best = set(), []   # 가장 큰 덩어리만
    for y in range(c.height):
        for x in range(c.width):
            if (x, y) in seen or not p[x, y][3]: continue
            q, g = [(x, y)], []; seen.add((x, y))
            while q:
                a, b = q.pop(); g.append((a, b))
                for n in ((a+1, b), (a-1, b), (a, b+1), (a, b-1)):
                    if 0 <= n[0] < c.width and 0 <= n[1] < c.height and n not in seen and p[n][3]: seen.add(n); q.append(n)
            if len(g) > len(best): best = g
    o = Image.new('RGBA', c.size); [o.putpixel(q, p[q]) for q in best]
    return o.crop(o.getbbox())


def lum(p): return (p[0]*3 + p[1]*6 + p[2]) / 10


def region(p, x, y):
    """가로 침대 바탕(beds/side_base.png)의 점이 어느 부분인지."""
    r, g, b, a = p
    if a < 128: return None
    if max(r, g, b) < 30 or (lum(p) < 50 and 20 <= y < 49 and 9 < x < 70 and r > g >= b and r < 85): return 'line'
    if b > r+20: return 'quilt'
    if r-b > 62 or lum(p) < 95: return 'wood'
    if x >= 34 + max(0, (43-y)*.92): return 'fold'
    return 'pillow' if y < 46 else 'sheet'


def ramp(cs, t):
    t = max(0, min(.999, t)) * (len(cs)-1); i = int(t); f = t-i
    return tuple(round(cs[i][k]*(1-f) + cs[i+1][k]*f) for k in range(3)) + (255,)


def bumps(im, pts, s, r):
    """구름: 둥근 덩어리를 이어 붙인다(테두리 → 속 → 밝은 윗면)."""
    k, (w, dk, lt) = s['K'], s['wd']; d = ImageDraw.Draw(im)
    for x, y in pts: d.ellipse((x-r-1, y-r-1, x+r+1, y+r+1), fill=k)
    for x, y in pts: d.ellipse((x-r, y-r, x+r, y+r), fill=dk)
    for x, y in pts: d.ellipse((x-r, y-r, x+r-1, y+r-2), fill=w)
    for x, y in pts: d.ellipse((x-r+1, y-r, x+r-3, y+r-5), fill=lt)


def shell(im, src, box, pts, cx, cy, s):
    """조개: 둥근 판에 부챗살 골을 내고 가장자리를 올록볼록하게. src 의 box 안 판 모양을 그대로 쓴다."""
    k, (w, dk, lt) = s['K'], s['wd']; d = ImageDraw.Draw(im); p, q = im.load(), src.load()
    for x, y in pts: d.ellipse((x-5, y-5, x+5, y+5), fill=k)
    for x, y in pts: d.ellipse((x-4, y-4, x+4, y+4), fill=w); d.line((x-2, y-2, x, y-3), fill=lt)
    for y in range(box[1], box[3]):
        for x in range(box[0], box[2]):
            if not q[x, y][3]: continue
            f = (math.atan2(cy-y, x-cx) / math.pi * 9) % 1
            p[x, y] = dk if f < .2 or math.hypot(x-cx, y-cy) < 5 else lt if .5 < f < .8 else w
    a = im.getchannel('A').load()
    for y in range(box[1], box[3]):
        for x in range(box[0], box[2]):
            if a[x, y] and any(not (0 <= i < im.width and j < im.height) or (j >= 0 and not a[i, j]) for i, j in ((x-1, y), (x+1, y), (x, y-1), (x, y+1))): p[x, y] = k


def side(name, v):
    s = dict(BEDS[name]); k = s['K'] = hx(s['line']); w, dk, lt = s['wd'] = tuple(map(hx, s['wood']))
    cl = tuple(map(hx, s['cloth'])); fo = tuple(map(hx, s['fold']))
    sheet = {'log': (hx('f0dfc0'), hx('c8b48e')), 'canopy': (hx('fff6f8'), hx('dccbd4')), 'clam': (hx('fff6f8'), hx('dccbd4'))}.get(name, cl)
    c = v.crop(s['tex']); c = c.rotate(90, expand=True) if s.get('turn') else c
    if name in ('cloud', 'clam', 'luxury', 'wings', 'beach'):   # 이음새가 안 보이게 거울로 잇는다
        m = Image.new('RGBA', (c.width*2, c.height)); m.paste(c, (0, 0)); m.paste(c.transpose(Image.FLIP_LEFT_RIGHT), (c.width, 0)); c = m
    base = Image.open(os.path.join(HERE, 'beds', 'side_base.png')).convert('RGBA')
    b, C = base.load(), c.load()
    im = Image.new('RGBA', base.size); head = Image.new('RGBA', base.size); p, hp = im.load(), head.load()
    end = s.get('end')
    for y in range(base.height):
        for x in range(base.width):
            q = b[x, y]; g = region(q, x, y); t = lum(q)
            if g is None: continue
            if g == 'line': r = k
            elif g == 'wood': r = ramp([mul(dk, .6), dk, w, hx(s['trim']) if s.get('trim') else lt], (t-20)/115)
            elif g == 'quilt':
                top = y < EDGE
                if top: r = C[round(x - (EDGE-y)*.9) % c.width, int((y-34)/.7) % c.height]
                else: r = C[x % c.width, (int((EDGE-34)/.7) + y-EDGE) % c.height]
                f = 1.0
                if y in (EDGE-1, EDGE): f = 1.13                    # 둥근 모서리에 빛
                elif not top:
                    f = .92 - .006*(y-EDGE)                            # 아래로 갈수록 그늘
                    w1 = (x + (y-EDGE)//9 - 57) % 14                  # 늘어진 주름
                    if y > EDGE+6: f *= .86 if w1 == 0 else .93 if w1 == 1 else 1.07 if w1 == 3 else 1
                r = mul(r, f)
                if top and b[x, y-1][3] < 128: r = k
                if s.get('trim') and not top and any(region(b[x, min(base.height-1, y+j)], x, y+j) in (None, 'line') for j in (1, 2)): r = hx(s['trim'])
            else:
                a, z = {'pillow': cl, 'sheet': sheet, 'fold': fo}[g]; r = ramp([mul(z, .85), z, a, mul(a, 1.05)], (t-150)/100)
                if s.get('trim') and g == 'fold' and any(region(b[x+j, y], x+j, y) in ('quilt', 'line') for j in (2, 3)): r = hx(s['trim'])
            # 머리판은 따로 두었다가 베개 뒤에 깐다
            (hp if g in ('wood', 'line') and x < 31 and y < 48 and not (g == 'line' and x > 9 and y > 20) else p)[x, y] = r
    back = Image.new('RGBA', base.size)
    if s.get('wing'):
        wg = v.crop(s['wing']).copy(); q = wg.load()
        for y in range(wg.height):
            for x in range(wg.width):
                r, g, bb, al = q[x, y]
                if al and r-bb > 40: q[x, y] = (0, 0, 0, 0)
    if end:
        foot = [(x, y) for y in range(base.height) for x in range(95, base.width) if region(b[x, y], x, y) in ('wood', 'line')]
        part = Image.new('RGBA', base.size)
        for x, y in foot: part.putpixel((x, y), p[x, y]); p[x, y] = (0, 0, 0, 0)
        for y in range(20, 48):                                       # 베개 테두리가 아닌 머리판 선은 지운다
            for x in range(10, 31):
                if region(b[x, y], x, y) == 'line' and not any(region(b[x+i, y+j], x+i, y+j) == 'pillow' for i in (-2, -1, 0, 1, 2) for j in (-2, -1, 0, 1, 2)): p[x, y] = (0, 0, 0, 0)
        for y in range(48, base.height):
            for x in range(0, 9): p[x, y] = (0, 0, 0, 0)
        d = ImageDraw.Draw(im)
        for y in range(34, 77):                                       # 발판 뒤 빈틈을 이불로 잇는다
            for x in range(94, 106):
                if not p[x, y][3]: p[x, y] = p[93, y]
        if end == 'cloud':
            head = Image.new('RGBA', base.size)
            bumps(head, [(25, 24), (17, 36), (17, 24), (24, 13), (16, 8), (8, 14), (7, 25), (7, 36), (8, 47), (16, 46)], s, 7)
            bumps(im, [(7, 56), (8, 66), (8, 75)], s, 7)
            bumps(im, [(113, 40), (104, 47), (115, 51), (103, 59), (114, 63), (104, 71), (114, 74)], s, 8)
        else:
            o = Image.new('RGBA', base.size)
            shell(o, head, (0, 0, 31, 48), [(6, 25), (6, 16), (10, 9), (18, 6), (26, 9), (28, 17), (28, 26)], 16, 52, s); head = o
            d.rounded_rectangle((0, 46, 9, 82), 3, fill=w, outline=k); d.line((2, 49, 2, 79), fill=lt); d.line((7, 49, 7, 79), fill=dk)
            ImageDraw.Draw(part).rectangle((98, 66, 119, 81), fill=w)   # 다리 사이를 메워 부채 모양으로
            shell(im, part, (96, 32, 124, 84), [(100, 76), (99, 67), (99, 58), (101, 49), (106, 41), (113, 39), (118, 46), (118, 55), (118, 65), (117, 74)], 109, 84, s)
            for y in (82, 83):
                for x in range(95, 124): p[x, y] = (0, 0, 0, 0)
            for x in range(97, 122): p[x, 81] = k if p[x, 81][3] else p[x, 81]
    back.alpha_composite(head); back.alpha_composite(im); im = back; d = ImageDraw.Draw(im)
    if end:   # 머리판과 베개 사이에 남은 작은 구멍을 메운다
        o = Image.new('L', (im.width+2, im.height+2)); o.paste(im.getchannel('A'), (1, 1)); ImageDraw.floodfill(o, (0, 0), 255)
        for y in range(im.height):
            for x in range(im.width):
                if not o.getpixel((x+1, y+1)): im.putpixel((x, y), dk)
    if s.get('wing'):
        o = Image.new('RGBA', base.size)                                 # 날개 자리만큼 이불을 줄여 길이를 맞춘다
        o.paste(im.crop((0, 0, 72, 84)), (13, 0)); o.paste(im.crop((85, 0, 124, 84)), (85, 0)); o.alpha_composite(wg, (0, 8)); im = o
    # 앞 베개 위 장식
    if s.get('deco'):
        o = cut(v, s['deco']); im.alpha_composite(o, (25-o.width//2, 34-o.height//2))
    if s.get('pearl'):
        d.ellipse((21, 30, 28, 37), fill=hx('f4f4fa'), outline=hx('a08a98')); d.rectangle((23, 32, 24, 33), fill=hx('ffffff')); d.line((24, 36, 26, 36), fill=hx('cfc8d8'))
    if s.get('cap') in ('ball', 'gold'):
        col = w if s['cap'] == 'ball' else hx('e0a53c')
        for x, y in ((19, 3), (113, 34)):
            d.ellipse((x-4, y-3, x+4, y+5), fill=col, outline=k); d.line((x-2, y, x-1, y-1), fill=mul(col, 1.45))
    if s.get('bow'):
        o = v.crop(s['bow']); q = o.load()
        for y in range(o.height):
            for x in range(o.width):
                r, g, bb, al = q[x, y]
                if al and r-g > 60: q[x, y] = (0, 0, 0, 0)
        for x, y in ((0, 14), (94, 46)): im.alpha_composite(o, (x, y))
    return im.crop(im.getbbox())


def front(name, v):
    v = v.crop(v.getbbox())
    if name == 'quilt':   # 베개와 요를 따뜻한 크림색으로
        m = {'e7e0af': 'f6dfb6', 'd3c185': 'dcb888', 'd7c688': 'dfbd8e', 'cbb671': 'cba377', 'd0bd7f': 'd3ad80'}
        m = {hx(a): hx(b) for a, b in m.items()}; p = v.load()
        for y in range(v.height):
            for x in range(v.width): p[x, y] = m.get(p[x, y], p[x, y])
    return v


def main(out=ART):
    for n in BEDS:
        v = Image.open(os.path.join(HERE, 'beds', n+'.png')).convert('RGBA')
        tone(side(n, v)).save(os.path.join(out, f'bed_{n}.png')); tone(front(n, v)).save(os.path.join(out, f'bed_{n}_front.png'))


if __name__ == '__main__': main()
