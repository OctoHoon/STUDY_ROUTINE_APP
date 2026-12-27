"""침대 그림(12-27 사용자: 다른 가구처럼 비스듬히 내려다본 모습으로). python3 tools/house/draw_beds.py
세로(머리판이 뒤) = tools/house/beds/<이름>.png 를 다듬어 bed_<이름>_front.png,
가로(머리가 왼쪽) = 세로 그림의 이불 무늬·색을 가져와 여기서 그려 bed_<이름>.png.
색 맞추기(tone.py)까지 여기서 한다. 그린 뒤 shadow_shapes.py 와 furniture_sizes.py 를 다시 돌린다. 바구니(bed_basket)는 방향이 하나라 여기 없다."""
import os
from PIL import Image, ImageDraw
from tone import tone
HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, '..', '..', 'assets', 'house', 'furniture')
N = Image.NEAREST
W, H = 122, 80
TOP, EDGE, HEM, FLOOR = 15, 49, 64, 79   # 윗면 뒤 끝, 윗면 앞 모서리, 이불 끝, 바닥


def hx(s): return tuple(int(s[i:i+2], 16) for i in (0, 2, 4)) + (255,)


def dark(im, k):
    r, g, b, a = im.split()
    return Image.merge('RGBA', [c.point(lambda v: int(v*k)) for c in (r, g, b)] + [a])


def shade(im):
    """늘어진 앞면 그늘: 회색으로 죽지 않게 빨강·초록을 더 누른다."""
    r, g, b, a = im.split()
    return Image.merge('RGBA', [c.point(lambda v, q=q: int(v*q)) for c, q in ((r, .78), (g, .74), (b, .84))] + [a])


def mul(c, k): return tuple(min(255, int(v*k)) for v in c[:3]) + (255,)


# wood=(바탕, 어두운 결, 밝은 모서리), cap=기둥 머리, cloth=(베개, 베개 그늘), fold=(이불깃, 그늘),
# tex=세로 그림에서 이불 무늬를 뜰 자리, turn=무늬를 돌려야 하는가(줄무늬), deco=베개 위 장식 자리.
BEDS = {
    'quilt':  dict(line='000000', wood=('7a4811', '59310a', 'a3641c'), cloth=('f6dfb6', 'dcb888'), fold=('9ecde5', '70a0b6'), tex=(23, 57, 47, 81), pillows=2),
    'cloud':  dict(line='5f5482', end='cloud', wood=('d9d3e8', 'b9aed2', 'ffffff'), cloth=('ffffff', 'd5d2e4'), fold=('ffffff', 'cfc9e2'), tex=(20, 60, 58, 80), pillows=1, deco=(29, 28, 51, 47)),
    'canopy': dict(line='2a0716', wood=('ea6da6', 'c23f7d', 'ffa3cc'), cloth=('f6b7dc', 'd884b4'), fold=('ffffff', 'dcd3dc'), tex=(22, 63, 56, 95), pillows=2, first=('e5484c', 'b3202f'), deco=(29, 29, 51, 48), bow=(5, 6, 19, 19)),
    'farm':   dict(line='000000', wood=('4a2a14', '321a0b', '6b4122'), cloth=('f3e3bb', 'cdb888'), fold=('f3e3bb', 'cdb888'), tex=(8, 52, 44, 86), pillows=1),
    'wizard': dict(line='000000', wood=('6b2d12', '481a08', '96482a'), cap='ball', cloth=('f0f0f0', 'bfbfc4'), fold=('f0f0f0', 'c4c4ca'), squash=1, tex=(12, 54, 66, 88), pillows=1),
    'luxury': dict(line='000000', wood=('4a2a0c', '2e1805', 'e0a53c'), cap='gold', cloth=('fbf3cf', 'd8c795'), fold=('5e0f18', '40060e'), trim='e8ad3e', tex=(14, 58, 68, 90), pillows=2),
    'beach':  dict(line='000000', wood=('b9782a', '8a5316', 'dca255'), cloth=('f4f4f6', 'c5cbdc'), fold=('f4f4f6', 'c5cbdc'), tex=(20, 58, 60, 88), turn=True, pillows=1, deco=(26, 17, 54, 40)),
    'clam':   dict(line='2c0a14', end='clam', wood=('ec8fa0', 'c4566e', 'ffd0d6'), cloth=('ffc6d0', 'e08c9e'), fold=('ffb0bf', 'dd8496'), tex=(20, 64, 58, 81), pillows=1, pearl=True),
    'log':    dict(line='000000', wood=('6b3d17', '4a270c', '94602c'), cap='log', cloth=('95602f', '6b3d17'), fold=('f0dfc0', 'c8b48e'), tex=(14, 50, 66, 84), pillows=1),
    'wings':  dict(line='000000', wood=('d99a14', 'a56c06', 'ffd968'), cloth=('ffffff', 'cfd8ec'), fold=('ffffff', 'cfd8ec'), tex=(18, 64, 62, 82), pillows=2, wing=(2, 3, 21, 33)),
}


def post(d, x, y0, y1, s, wd=9):
    k, (w, dk, lt) = s['K'], s['wd']
    d.rounded_rectangle((x, y0, x+wd-1, y1), 2, fill=w, outline=k)
    d.line((x+1, y0+2, x+1, y1-2), fill=lt)
    d.line((x+wd-2, y0+2, x+wd-2, y1-2), fill=dk)
    d.line((x+wd-3, y0+6, x+wd-3, y1-3), fill=dk)
    if y1-y0 > 18: d.line((x+4, y0+8, x+4, y1-6), fill=mul(w, .88))
    d.line((x+1, y0+4, x+wd-2, y0+4), fill=dk)


def cap(d, x, y, s, wd=9):
    kind = s.get('cap')
    if kind in ('ball', 'gold'):
        c = s['wd'][0] if kind == 'ball' else hx('e0a53c')
        d.ellipse((x, y-6, x+wd-1, y+2), fill=c, outline=s['K'])
        d.line((x+2, y-4, x+3, y-4), fill=mul(c, 1.45)); d.line((x+3, y+1, x+wd-3, y+1), fill=mul(c, .7))
    elif kind == 'log':
        d.ellipse((x, y-3, x+wd-1, y+3), fill=hx('e2c48a'), outline=s['K']); d.ellipse((x+3, y-1, x+wd-4, y+1), outline=hx('b98d4e'))


def boards(im, x, back, front, s, wd=9):
    """옆에서 본 머리판·발판: 뒤 기둥에서 앞 기둥까지 이어진 두께, 앞 기둥은 바닥까지."""
    d = ImageDraw.Draw(im); k, (w, dk, lt) = s['K'], s['wd']
    post(d, x, back, front+6, s, wd); cap(d, x, back, s, wd)
    d.rectangle((x+1, back+8, x+wd-2, front+4), fill=w)
    d.line((x+2, back+8, x+2, front), fill=lt); d.line((x+wd-2, back+8, x+wd-2, front), fill=dk)
    d.line((x, back+7, x+wd-1, back+7), fill=mul(dk, .6)); d.line((x+5, back+10, x+5, front-2), fill=dk)
    post(d, x, front, FLOOR, s, wd); cap(d, x, front, s, wd)


def puffs(im, x, back, s, wd=14):
    """구름 머리판·발판: 뒤에서 앞으로 몽글몽글."""
    k, (w, dk, lt) = s['K'], s['wd']
    n = max(3, round((FLOOR-back)/14)); step = (FLOOR-13-back)/(n-1)
    cs = [(x + (0 if i % 2 else 2), round(back + step*i)) for i in range(n)]
    d = ImageDraw.Draw(im)
    for cx, cy in cs: d.ellipse((cx-1, cy-1, cx+wd, cy+14), fill=k)
    for cx, cy in cs: d.ellipse((cx, cy, cx+wd-1, cy+13), fill=w)
    for cx, cy in cs:
        d.ellipse((cx, cy, cx+wd-3, cy+9), fill=lt)
        d.arc((cx, cy, cx+wd-1, cy+13), 30, 130, fill=dk)


def shell(im, x, back, s, wd=11):
    """조개 머리판·발판을 옆에서 본 모습: 골이 진 두툼한 판."""
    k, (w, dk, lt) = s['K'], s['wd']; d = ImageDraw.Draw(im)
    ys = list(range(back, FLOOR-9, 8)); n = len(ys)
    box = lambda i: (x + (3 if i == 0 else 1 if i == 1 else 0), ys[i], x+wd-1 - (2 if i == 0 else 0), min(ys[i]+11, FLOOR))
    for i in range(n): a, b, c, e = box(i); d.rounded_rectangle((a, b, c, e), 4, fill=k)
    for i in range(n): a, b, c, e = box(i); d.rounded_rectangle((a+1, b+1, c-1, e-1), 3, fill=w)
    for i in range(n):
        a, b, c, e = box(i)
        d.line((a+2, b+3, c-4, b+2), fill=lt); d.line((a+2, b+4, a+4, b+4), fill=lt)
        d.line((a+1, e-1 if i == n-1 else b+8, c-2, e-1 if i == n-1 else b+7), fill=dk); d.line((c-1, b+3, c-1, b+8), fill=dk)


def tile(c, w, h, x0=0, y0=0):
    o = Image.new('RGBA', (w, h))
    for x in range(-(x0 % c.width), w, c.width):
        for y in range(-(y0 % c.height), h, c.height): o.paste(c, (x, y))
    return o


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


def pillow(d, x, y, w, h, cloth, k):
    c, sh = cloth
    d.rounded_rectangle((x, y, x+w-1, y+h-1), 3, fill=c, outline=k)
    d.line((x+3, y+1, x+w-5, y+1), fill=mul(c, 1.06)); d.line((x+2, y+h-3, x+w-3, y+h-3), fill=sh)
    d.line((x+3, y+h-2, x+w-4, y+h-2), fill=mul(sh, .92)); d.line((x+w-2, y+5, x+w-2, y+h-4), fill=sh)


def side(name, v):
    s = dict(BEDS[name]); k = s['K'] = hx(s['line']); s['wd'] = tuple(map(hx, s['wood']))
    cl = tuple(map(hx, s['cloth'])); fo = tuple(map(hx, s['fold']))
    im = Image.new('RGBA', (W, H)); d = ImageDraw.Draw(im)
    x0, x1, q0 = 7, W-8, 47
    if s.get('wing'): x0, q0 = 19, 57
    sheet = cl if name not in ('log', 'canopy', 'clam') else ((hx('f0dfc0'), hx('c8b48e')) if name == 'log' else (hx('fff6f8'), hx('dccbd4')))
    # 매트리스 윗면·앞면
    d.rectangle((x0, TOP, x1, EDGE), fill=sheet[0], outline=k)
    d.rectangle((x0, EDGE, x1, HEM-3), fill=sheet[1]); d.line((x0, EDGE, q0, EDGE), fill=mul(sheet[1], .93))
    # 옆판
    w, dk, lt = s['wd']
    d.rectangle((x0, HEM-4, x1, HEM+7), fill=w, outline=k); d.line((x0, HEM-3, x1, HEM-3), fill=lt)
    d.line((x0, HEM+1, x1, HEM+1), fill=dk); d.rectangle((x0, HEM+5, x1, HEM+6), fill=dk)
    for x in (30, 62, 90): d.line((x, HEM+3, x+12, HEM+3), fill=lt)
    # 베개
    px = x0+9
    if s['pillows'] == 2:
        pillow(d, px, 17, 20, 16, tuple(map(hx, s['first'])) if s.get('first') else cl, k); pillow(d, px, 32, 20, 16, cl, k)
    else: pillow(d, px, 19, 20, 27, cl, k)
    if s.get('deco'):
        c = cut(v, s['deco']); im.alpha_composite(c, (px+10-c.width//2, 32-c.height//2))
    if s.get('pearl'):
        d.ellipse((px+7, 28, px+13, 34), fill=hx('f4f4fa'), outline=hx('a08a98')); d.point((px+9, 30), fill=hx('ffffff')); d.line((px+9, 33, px+11, 33), fill=hx('cfc8d8'))
    # 이불: 윗면은 비스듬히 눌리고, 앞면은 그늘지게 늘어진다
    c = v.crop(s['tex']); c = c.rotate(90, expand=True) if s.get('turn') else c
    if name in ('cloud', 'clam', 'luxury', 'wings', 'beach'):   # 이음새가 안 보이게 거울로 잇는다
        m = Image.new('RGBA', (c.width*2, c.height)); m.paste(c, (0, 0)); m.paste(c.transpose(Image.FLIP_LEFT_RIGHT), (c.width, 0)); c = m
    q = s.get('squash', .75)
    top_c = c.resize((c.width, max(1, round(c.height*q))), N)
    ht = EDGE-TOP-1
    im.paste(tile(top_c, x1-q0, ht), (q0, TOP+1))
    im.paste(shade(tile(c, x1-q0, HEM-EDGE, 0, round(ht/q))), (q0, EDGE)); d = ImageDraw.Draw(im)
    base = c.resize((1, 1), Image.BOX).getpixel((0, 0))
    d.line((q0, EDGE-1, x1, EDGE-1), fill=mul(base, 1.22)); d.line((q0, EDGE, x1, EDGE), fill=mul(base, .72))
    for x in range(q0, x1+1):
        e = HEM + (1 if (x//7) % 3 == 1 else 0)
        d.point((x, e-1), fill=mul(base, .5) if not s.get('trim') else hx(s['trim']))
        if s.get('trim'): d.point((x, e-2), fill=mul(hx(s['trim']), .75))
        d.point((x, e), fill=k)
    # 접은 이불깃
    a = q0-9
    d.rounded_rectangle((a, TOP-2, a+10, HEM+2), 2, fill=fo[0], outline=k)
    d.rectangle((a+1, EDGE, a+9, HEM+1), fill=mul(fo[1], .97)); d.line((a+2, TOP, a+2, EDGE-1), fill=mul(fo[0], 1.15))
    d.line((a+9, TOP, a+9, EDGE-1), fill=fo[1]); d.line((a+1, EDGE, a+9, EDGE), fill=mul(fo[1], 1.08))
    if s.get('trim'): d.line((a+7, TOP-1, a+7, HEM+1), fill=hx(s['trim'])); d.line((a+8, TOP-1, a+8, HEM+1), fill=mul(hx(s['trim']), .7))
    # 머리판·발판
    e = s.get('end')
    if e == 'cloud': puffs(im, 0, 2, s, 14); puffs(im, W-15, 13, s, 14)
    elif e == 'clam': shell(im, 0, 1, s, 11); shell(im, W-11, 13, s, 11)
    else:
        lift = 6 if s.get('cap') in ('ball', 'gold') else (3 if s.get('cap') else 0)
        hx0 = x0-7
        if s.get('wing'):   # 뒤쪽 날개는 어둡게, 앞쪽 날개는 기둥 앞에
            wg = v.crop(s['wing']).copy(); q = wg.load()
            for y in range(wg.height):
                for x in range(wg.width):
                    r, g, b, al = q[x, y]
                    if al and (r - b > 40): q[x, y] = (0, 0, 0, 0)
            im.alpha_composite(dark(wg, .86), (0, 0))
        boards(im, hx0, lift, 28, s); boards(im, W-9, 12+lift//2, 40, s)
        if s.get('wing'): im.alpha_composite(wg, (0, 24))
        if s.get('bow'):
            c = v.crop(s['bow']); q = c.load()
            for y in range(c.height):
                for x in range(c.width):
                    r, g, b, al = q[x, y]
                    if al and r - g > 60: q[x, y] = (0, 0, 0, 0)
            for x, y in ((0, 1), (0, 27), (W-c.width, 13), (W-c.width, 39)): im.alpha_composite(c, (max(0, x), y))
    return im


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
