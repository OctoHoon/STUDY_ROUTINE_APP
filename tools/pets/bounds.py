"""시계 둘레를 도는 펫이 고리에 딱 붙게, 동작 그림의 모양을 재서 Dart 표로 만든다.
python3 tools/pets/bounds.py > lib/ui/widgets/pet_bounds.dart

- 테두리 [왼, 위, 오른, 아래] (96칸 기준)
- 방향별 닿는 거리 36개: 테두리 가운데에서 본 방향 θ(10도 간격, 0=위, 시계 방향)의 반대쪽으로
  그림이 얼마나 뻗었나. 펫을 고리 바깥 θ 쪽에 둘 때 이만큼 띄우면 그림 끝이 고리에 닿는다."""
import glob, os, math
from PIL import Image
rows = []
for d in sorted(glob.glob('assets/pets/*/s*')):
    fs = sorted(glob.glob(d + '/wobble_*.png') + glob.glob(d + '/walk_east_*.png') + glob.glob(d + '/east.png'))
    if not fs: continue
    pts = set()
    for f in fs:
        im = Image.open(f).convert('RGBA')
        s = 96 / im.width
        a = im.getchannel('A').load()
        for y in range(im.height):
            for x in range(im.width):
                if a[x, y] > 40:
                    pts.add((round((x + 0.5) * s, 1), round((y + 0.5) * s, 1)))
    if not pts: continue
    xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
    L, T, R, B = min(xs) - 0.5, min(ys) - 0.5, max(xs) + 0.5, max(ys) + 0.5
    ax, ay = (L + R) / 2, (T + B) / 2
    sup = []
    for i in range(36):
        t = math.radians(i * 10)
        ux, uy = math.sin(t), -math.cos(t)
        # 고리 쪽(안쪽, -u)으로 가장 멀리 뻗은 점까지의 거리.
        sup.append(max(-((x - ax) * ux + (y - ay) * uy) for x, y in pts) + 0.5)
    key = os.path.relpath(d, 'assets/pets')
    rows.append(f"  '{key}': [{L:.0f}, {T:.0f}, {R:.0f}, {B:.0f}, " + ", ".join(f"{v:.0f}" for v in sup) + "],")
print("// tools/pets/bounds.py가 만든 표: 손으로 고치지 말 것.")
print("/// 시계를 도는 펫 그림(wobble·walk_east·east)의 [왼, 위, 오른, 아래] 테두리(96칸 기준)와")
print("/// 10도마다 고리 쪽으로 뻗은 거리 36개(테두리 가운데 기준, 0=펫이 고리 위에 있을 때).")
print("const petClockBounds = <String, List<int>>{")
print("\n".join(rows))
print("};")
