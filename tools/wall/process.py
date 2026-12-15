"""벽 장식 그림 정리: tools/wall/src/*.png(PixelLab edit-image-pixen, 바탕=기본 방 오른쪽 창문) →
assets/wall/<id>.png (창문 유리는 거의 투명) + assets/wall/<id>_glass.png (유리 자리 흰색, 앱이 하늘을 그려 넣음)."""
import os
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
src = os.path.join(ROOT, 'tools/wall/src')
out = os.path.join(ROOT, 'assets/wall')
os.makedirs(out, exist_ok=True)
for f in sorted(os.listdir(src)):
    n = f[:-4]
    im = Image.open(os.path.join(src, f)).convert('RGBA')
    if n.startswith('win_'):
        px = im.load()
        mask = Image.new('RGBA', im.size, (0, 0, 0, 0))
        m = mask.load()
        cnt = 0
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                if a < 200:
                    continue
                glass = (b >= 175 and g >= 165 and b >= r + 12) or (n == 'win_basic' and g >= 235 and r <= 248 and b >= 170)
                if glass:
                    m[x, y] = (255, 255, 255, 255)
                    px[x, y] = (r, g, b, 45 if (r + g + b) / 3 > 215 else 30)
                    cnt += 1
        # 작은 조각(보석 등 파란 장식)은 유리가 아니다: 15칸 미만 덩어리는 되돌린다.
        seen = set()
        orig = Image.open(os.path.join(src, f)).convert('RGBA').load()
        for y in range(im.height):
            for x in range(im.width):
                if m[x, y][3] == 0 or (x, y) in seen:
                    continue
                comp, st = [], [(x, y)]
                seen.add((x, y))
                while st:
                    cx, cy = st.pop()
                    comp.append((cx, cy))
                    for nx, ny in ((cx+1, cy), (cx-1, cy), (cx, cy+1), (cx, cy-1)):
                        if 0 <= nx < im.width and 0 <= ny < im.height and (nx, ny) not in seen and m[nx, ny][3]:
                            seen.add((nx, ny))
                            st.append((nx, ny))
                if len(comp) < 15:
                    for cx, cy in comp:
                        m[cx, cy] = (0, 0, 0, 0)
                        px[cx, cy] = orig[cx, cy]
                        cnt -= 1
        mask.save(os.path.join(out, f'{n}_glass.png'))
        print(n, 'glass', cnt)
    im.save(os.path.join(out, f'{n}.png'))
