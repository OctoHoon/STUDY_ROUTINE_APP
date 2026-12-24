"""가구 그림 안에 그려져 있던 회색 그림자를 지운다(그림자는 앱이 그린다, lib/ui/widgets/house_shadow.dart).
한 번 돌리면 끝. 다시 돌려도 바뀌지 않는다."""
import os
from PIL import Image
ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'house', 'furniture')
# 그림: (이 줄 아래만, 그림자 색인지)
gray = lambda p: 38 <= max(p[:3]) <= 90 and max(p[:3]) - min(p[:3]) <= 6
JOBS = {'sofa': (48, gray), 'sofa_back': (45, gray), 'hammock': (24, gray),
        'punchbag': (78, lambda p: p[:3] == (157, 157, 162))}
for n, (y0, hit) in JOBS.items():
    f = os.path.join(ART, n + '.png'); im = Image.open(f).convert('RGBA'); px = im.load(); old = im.copy().load(); c = 0
    for y in range(y0, im.height):
        for x in range(im.width):
            if px[x, y][3] and hit(px[x, y]): px[x, y] = (0, 0, 0, 0); c += 1
    if n == 'punchbag':
        # 그림자 가장자리의 밝은 점: 지운 자리와 맞닿은 것만(쇠 받침의 반짝임은 남긴다).
        again = True
        while again:
            again = False
            for y in range(y0, im.height - 1):
                for x in range(1, im.width - 1):
                    if px[x, y] == (169, 171, 170, 255) and not all(px[q][3] for q in ((x-1, y), (x+1, y), (x, y-1), (x, y+1))):
                        px[x, y] = (0, 0, 0, 0); c += 1; again = True
        # 쇠 받침 안쪽의 같은 색 반짝임은 지우지 않는다(서너 점짜리 구멍은 되돌린다).
        for x, y in [(x, y) for y in range(y0, im.height - 1) for x in range(1, im.width - 1)]:
            if old[x, y][3] and not px[x, y][3]:
                seen, todo = {(x, y)}, [(x, y)]
                while todo and len(seen) < 6:
                    a, b = todo.pop()
                    for q in ((a-1, b), (a+1, b), (a, b-1), (a, b+1)):
                        if 0 <= q[0] < im.width and 0 <= q[1] < im.height and q not in seen and not px[q][3]:
                            seen.add(q); todo.append(q)
                if len(seen) < 6: px[x, y] = old[x, y]; c -= 1
        for q in ((0, 96), (0, 97), (0, 98), (51, 90), (55, 93)): px[q] = (0, 0, 0, 0)   # 남은 부스러기
    # 그림자가 빠진 만큼 내려서 발끝이 그림 맨 아래에 닿게 한다(안 그러면 떠 보인다).
    drop = im.height - im.getbbox()[3]
    if drop:
        down = Image.new('RGBA', im.size, (0, 0, 0, 0)); down.paste(im, (0, drop)); im = down
    im.save(f, optimize=True); print(n, c)
