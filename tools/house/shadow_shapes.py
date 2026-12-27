"""가구가 바닥에 닿는 모양 표(그림자용). 그림을 넣거나 바꾸면 다시 돌린다.
python3 tools/house/shadow_shapes.py -> lib/domain/house_shadows.dart
그림 아래쪽 윤곽(다리·받침)을 찾아 볼록한 다각형으로 만든다. 좌표는 그림 아래 가운데가 (0, 0)인 그림 픽셀.
위에서 본 채로 90도 돌리는 그림(침대·요가 매트)은 돌린 모양도 '<id>@<돌린 횟수>'로 넣는다."""
import glob, os
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, '..', '..', 'assets', 'house', 'furniture')
OUT = os.path.join(HERE, '..', '..', 'lib', 'domain', 'house_shadows.dart')


def hull(pts):
    pts = sorted(set(pts))
    def half(ps):
        h = []
        for p in ps:
            while len(h) >= 2 and (h[-1][0]-h[-2][0])*(p[1]-h[-2][1]) - (h[-1][1]-h[-2][1])*(p[0]-h[-2][0]) <= 0:
                h.pop()
            h.append(p)
        return h[:-1]
    return half(pts) + half(pts[::-1])


def simplify(h, tol=1.0):
    """곧은 변 위에 있는 거나 다름없는 점을 뺀다."""
    out = list(h)
    i = 0
    while len(out) > 4 and i < len(out):
        (ax, ay), (bx, by), (cx, cy) = out[i-1], out[i], out[(i+1) % len(out)]
        d = abs((cx-ax)*(by-ay) - (cy-ay)*(bx-ax)) / max(1e-6, ((cx-ax)**2 + (cy-ay)**2) ** .5)
        if d < tol: out.pop(i)
        else: i += 1
    return out


# 받침이 앞뒤로 길어 기본 높이로는 뒷발이 빠지는 그림.
REACH = {'punchbag': 27}


def shape(im, name=''):
    a = im.getchannel('A'); w, h = im.size; px = a.load()
    low = {}
    for x in range(w):
        for y in range(h-1, -1, -1):
            if px[x, y] > 40:
                low[x] = y; break
    bottom = max(low.values())
    reach = REACH.get(name) or max(8, min(16, h * .24))   # 이보다 위에서 끝나는 줄은 바닥에 안 닿는 부분(상판·잎)
    pts = [(x, y) for x, y in low.items() if y >= bottom - reach]
    x0, x1 = min(p[0] for p in pts), max(p[0] for p in pts) + 1
    thick = max(6, min(14, (x1-x0) * .3))   # 바닥에서 뒤로 물러난 깊이
    # 뒤쪽은 조금 좁게: 비스듬한 받침(캣타워·냉장고)이나 둥근 받침 옆으로 그림자가 삐져나오지 않게.
    cx = (x0 + x1) / 2
    ps = []
    for x, y in pts:
        ps += [(x, y+1), (x+1, y+1), (cx + (x-cx)*.8, y+1-thick), (cx + (x+1-cx)*.8, y+1-thick)]
    return [(round(x - w/2), round(y - h)) for x, y in simplify(hull(ps))], w


rows = []
for f in sorted(glob.glob(os.path.join(ART, '*.png'))):
    n = os.path.basename(f)[:-4]
    if n.endswith('_cover') or n.startswith('rug_'): continue
    im = Image.open(f).convert('RGBA')
    vs = [(n, im)]
    if n.startswith('bed_'): vs.append((n+'@1', im.rotate(-90, expand=True)))
    if n == 'yoga': vs += [(f'{n}@{k}', im.rotate(-90*k, expand=True)) for k in (1, 2, 3)]
    for k, i in vs:
        p, w = shape(i, n)
        rows.append(f"  '{k}': [{', '.join(f'{c}' for q in p for c in q)}],")
open(OUT, 'w').write("""// tools/house/shadow_shapes.py 가 만든 파일. 손으로 고치지 않는다.

/// 가구 그림이 바닥에 닿는 모양(볼록 다각형 x, y …). 그림 아래 가운데가 (0, 0), 단위는 그림 픽셀.
/// '<id>@<n>'은 90도씩 n번 돌린 그림.
const houseShadowShapes = <String, List<int>>{
""" + '\n'.join(rows) + '\n};\n')
print(len(rows), '개')
