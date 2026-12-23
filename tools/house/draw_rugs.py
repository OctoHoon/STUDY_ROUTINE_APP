"""크기가 다른 러그를 코드로 그린다(12-23 사용자: 가구 크기 다양하게, 카펫 큰 것).
기존 러그(rug_round 등)처럼 진한 테두리 + 아래 두께 2px. python3 tools/house/draw_rugs.py"""
from PIL import Image, ImageDraw
import math, os
OUT = os.path.join(os.path.dirname(__file__), '../../assets/house/furniture')

def hexc(h, a=255):
    h = h.lstrip('#'); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

def dark(c, k=0.62):
    return (int(c[0]*k), int(c[1]*k), int(c[2]*k), 255)

def ellipse_mask(w, h):
    m = Image.new('L', (w, h), 0)
    cx, cy = (w-1)/2, (h-1)/2
    px = m.load()
    for y in range(h):
        for x in range(w):
            if ((x-cx)/(w/2))**2 + ((y-cy)/(h/2))**2 <= 1: px[x, y] = 255
    return m

def finish(body, mask, edge):
    """mask 안을 body로, 바깥 1px 테두리 + 아래 2px 두께."""
    w, h = body.size
    out = Image.new('RGBA', (w+2, h+4), (0, 0, 0, 0))
    m = Image.new('L', (w+2, h+4), 0); m.paste(mask, (1, 1))
    # 두께(아래로 2px 내린 진한 색)
    th = Image.new('L', m.size, 0); th.paste(mask, (1, 3))
    out.paste(Image.new('RGBA', m.size, dark(edge, 0.75)), (0, 0), th)
    # 테두리: 1px 넓힌 마스크
    big = Image.new('L', m.size, 0)
    for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1), (0, 0)]:
        t = Image.new('L', m.size, 0); t.paste(mask, (1+dx, 1+dy)); big = Image.composite(t, big, t)
    out.paste(Image.new('RGBA', m.size, dark(edge, 0.5)), (0, 0), big)
    b = Image.new('RGBA', m.size, (0, 0, 0, 0)); b.paste(body, (1, 1))
    out.paste(b, (0, 0), m)
    return out

def rug_round_big():
    w, h = 190, 100
    cols = ['#3f6fa8', '#f1e3c4', '#5f8fc4', '#f1e3c4', '#d98a5a', '#f1e3c4', '#3f6fa8']
    body = Image.new('RGBA', (w, h)); px = body.load()
    for y in range(h):
        for x in range(w):
            r = math.hypot((x-(w-1)/2)/(w/2), (y-(h-1)/2)/(h/2))
            k = min(len(cols)-1, int(r*len(cols)))
            px[x, y] = hexc(cols[k])
            # 땋은 무늬: 띠 경계 근처 점선
            if abs(r*len(cols) - round(r*len(cols))) < 0.09 and (x + y) % 4 == 0: px[x, y] = dark(hexc(cols[k]), 0.85)
    return finish(body, ellipse_mask(w, h), hexc('#3f6fa8'))

def rug_persian_big():
    w, h = 196, 100
    base, border, ink, gold = hexc('#8e2f3a'), hexc('#24315e'), hexc('#f2e2bf'), hexc('#e0b04a')
    body = Image.new('RGBA', (w, h), base); d = ImageDraw.Draw(body)
    d.rectangle([0, 0, w-1, h-1], outline=border, width=12)
    d.rectangle([12, 12, w-13, h-13], outline=gold, width=2)
    for x in range(4, w-4, 8):  # 테두리 무늬
        d.rectangle([x, 4, x+3, 7], fill=ink); d.rectangle([x, h-8, x+3, h-5], fill=ink)
    for y in range(4, h-4, 8):
        d.rectangle([4, y, 7, y+3], fill=ink); d.rectangle([w-8, y, w-5, y+3], fill=ink)
    cx, cy = w//2, h//2
    for s, c in [(30, gold), (24, border), (16, ink), (9, base), (4, gold)]:  # 가운데 마름모
        d.polygon([(cx, cy-s*0.9), (cx+s*1.6, cy), (cx, cy+s*0.9), (cx-s*1.6, cy)], fill=c)
    for (ax, ay) in [(18, 18), (w-19, 18), (18, h-19), (w-19, h-19)]:  # 모서리 꽃
        d.polygon([(ax, ay-5), (ax+7, ay), (ax, ay+5), (ax-7, ay)], fill=gold)
    # 술(fringe)
    out = finish(body, Image.new('L', (w, h), 255), border)
    o = Image.new('RGBA', (out.width+8, out.height), (0, 0, 0, 0)); o.alpha_composite(out, (4, 0))
    dd = ImageDraw.Draw(o)
    for y in range(4, h-2, 3):
        dd.line([(0, y), (4, y)], fill=ink); dd.line([(o.width-5, y), (o.width-1, y)], fill=ink)
    return o

def rug_check_big():
    w, h = 168, 96
    a, b, c = hexc('#a9cf9a'), hexc('#eef3df'), hexc('#7fb36f')
    body = Image.new('RGBA', (w, h)); px = body.load()
    for y in range(h):
        for x in range(w):
            ix, iy = (x//12) % 2, (y//12) % 2
            px[x, y] = c if ix and iy else (a if ix or iy else b)
    m = Image.new('L', (w, h), 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, w-1, h-1], 10, fill=255)
    return finish(body, m, c)

def rug_runner():
    w, h = 186, 34
    base, stripe, ink = hexc('#c8784a'), hexc('#f0d9a8'), hexc('#6b3a2a')
    body = Image.new('RGBA', (w, h), base); d = ImageDraw.Draw(body)
    for y0 in (4, h-8): d.rectangle([0, y0, w-1, y0+3], fill=stripe)
    for x in range(10, w-10, 16):
        d.polygon([(x, h//2), (x+6, h//2-5), (x+12, h//2), (x+6, h//2+5)], fill=stripe)
        d.point((x+6, h//2), fill=ink)
    return finish(body, Image.new('L', (w, h), 255), ink)

def rug_mat_small():
    w, h = 56, 32
    base, ink = hexc('#f2b8c6'), hexc('#c0607a')
    body = Image.new('RGBA', (w, h), base); d = ImageDraw.Draw(body)
    for y in range(3, h-2, 4): d.line([(3, y), (w-4, y)], fill=hexc('#f7cfd9'))
    d.ellipse([w//2-7, h//2-6, w//2+7, h//2+6], fill=hexc('#ffffff')); d.ellipse([w//2-3, h//2-2, w//2+3, h//2+2], fill=hexc('#f6c344'))
    m = Image.new('L', (w, h), 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, w-1, h-1], 12, fill=255)
    return finish(body, m, ink)

if __name__ == '__main__':
    for name, fn in [('rug_round_big', rug_round_big), ('rug_persian_big', rug_persian_big), ('rug_check_big', rug_check_big),
                     ('rug_runner', rug_runner), ('rug_mat_small', rug_mat_small)]:
        im = fn(); im.save(f'{OUT}/{name}.png'); print(name, im.size)
