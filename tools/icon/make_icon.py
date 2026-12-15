"""앱 아이콘(새싹이 화분) + 시작 화면 그림을 만든다.
python3 tools/icon/make_icon.py  → web/icons, web/favicon.png, web/splash.png, android mipmap, iOS AppIcon"""
import math, os
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SP = Image.open(os.path.join(ROOT, 'assets/pets/sprout/stage2.png')).convert('RGBA')
SP = SP.crop(SP.getbbox())
INK = (43, 34, 51, 255)


def background(n, rounded):
    s = 4  # 크게 그려 줄여 부드럽게
    N = n * s
    bg = Image.new('RGBA', (N, N))
    d = ImageDraw.Draw(bg)
    c1, c2 = (255, 246, 196), (255, 214, 102)
    for r in range(int(N * 0.75), 0, -12):
        f = r / (N * 0.75)
        col = tuple(int(c1[i] * (1 - f) + c2[i] * f) for i in range(3)) + (255,)
        d.ellipse([N / 2 - r, N * 0.42 - r, N / 2 + r, N * 0.42 + r], fill=col)
    # 햇살 줄기
    rays = Image.new('RGBA', (N, N))
    rd = ImageDraw.Draw(rays)
    cx, cy = N / 2, N * 0.42
    for k in range(12):
        a0 = k * math.pi / 6
        a1 = a0 + math.pi / 18
        pts = [(cx, cy), (cx + math.cos(a0) * N, cy + math.sin(a0) * N), (cx + math.cos(a1) * N, cy + math.sin(a1) * N)]
        rd.polygon(pts, fill=(255, 255, 255, 60))
    bg.alpha_composite(rays)
    bg = bg.resize((n, n), Image.LANCZOS)
    if rounded:
        m = Image.new('L', (n * s, n * s), 0)
        ImageDraw.Draw(m).rounded_rectangle([0, 0, n * s - 1, n * s - 1], radius=int(n * s * 0.22), fill=255)
        bg.putalpha(m.resize((n, n), Image.LANCZOS))
    return bg


def icon(n, rounded=False, fill=0.68):
    bg = background(n, rounded)
    w, h = SP.size
    scale = max(1, int(n * fill / h))
    sp = SP.resize((w * scale, h * scale), Image.NEAREST)
    x = (n - sp.width) // 2
    y = int(n * 0.53 - sp.height / 2)
    # 그림자
    sh = Image.new('RGBA', (n, n))
    ImageDraw.Draw(sh).ellipse([n / 2 - sp.width * 0.45, y + sp.height - n * 0.03, n / 2 + sp.width * 0.45, y + sp.height + n * 0.035],
                               fill=(160, 100, 20, 70))
    bg.alpha_composite(sh.filter(ImageFilter.GaussianBlur(n / 120)))
    bg.alpha_composite(sp, (x, y))
    return bg


from functools import lru_cache
icon = lru_cache(maxsize=None)(icon)


def small(n):
    # 작은 크기는 정수 배 도트가 깨지지 않게 큰 그림을 줄인다.
    return icon(1024).resize((n, n), Image.LANCZOS)


out = lambda p: os.path.join(ROOT, p)
big = icon(1024)
big.convert('RGB').save(out('ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png'))
for f in os.listdir(out('ios/Runner/Assets.xcassets/AppIcon.appiconset')):
    if f.endswith('.png') and '1024' not in f:
        base, mul = f[len('Icon-App-'):-4].split('@')
        px = round(float(base.split('x')[0]) * int(mul[0]))
        small(px).convert('RGB').save(out(f'ios/Runner/Assets.xcassets/AppIcon.appiconset/{f}'))
for d, px in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)]:
    p = out(f'android/app/src/main/res/mipmap-{d}/ic_launcher.png')
    icon(1024, rounded=True).resize((px, px), Image.LANCZOS).save(p)
for px in (192, 512):
    icon(1024, rounded=True).resize((px, px), Image.LANCZOS).save(out(f'web/icons/Icon-{px}.png'))
    icon(1024, fill=0.55).resize((px, px), Image.LANCZOS).save(out(f'web/icons/Icon-maskable-{px}.png'))
# 아이폰 홈 화면 추가용은 꽉 찬 사각(아이폰이 모서리를 깎음)
icon(1024).resize((180, 180), Image.LANCZOS).convert('RGB').save(out('web/icons/apple-touch-icon.png'))
icon(1024, rounded=True).resize((64, 64), Image.LANCZOS).save(out('web/favicon.png'))
# 시작 화면용 새싹이(투명 배경, 6배 도트)
w, h = SP.size
SP.resize((w * 6, h * 6), Image.NEAREST).save(out('web/splash.png'))
icon(1024, rounded=True).save('/mnt/project-files/app-icon/G_sprout_pot.png')
print('ok')
