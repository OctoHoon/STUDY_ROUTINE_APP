"""시계 둘레를 도는 펫이 고리에 딱 붙게, 동작 그림의 보이는 테두리(96칸 기준)를 모아 Dart 표로 만든다.
python3 tools/pets/bounds.py > lib/ui/widgets/pet_bounds.dart"""
import glob, os
from PIL import Image
rows = []
for d in sorted(glob.glob('assets/pets/*/s*')):
    fs = sorted(glob.glob(d + '/wobble_*.png') + glob.glob(d + '/walk_east_*.png') + glob.glob(d + '/east.png'))
    if not fs: continue
    L = T = 999; R = B = -1
    for f in fs:
        im = Image.open(f).convert('RGBA')
        s = 96 / im.width
        bb = im.getchannel('A').point(lambda a: 255 if a > 40 else 0).getbbox()
        if not bb: continue
        L, T, R, B = min(L, bb[0]*s), min(T, bb[1]*s), max(R, bb[2]*s), max(B, bb[3]*s)
    key = os.path.relpath(d, 'assets/pets')
    rows.append(f"  '{key}': [{L:.0f}, {T:.0f}, {R:.0f}, {B:.0f}],")
print("// tools/pets/bounds.py가 만든 표: 손으로 고치지 말 것.")
print("/// 시계를 도는 펫 그림(wobble·walk_east·east)의 보이는 테두리 [왼, 위, 오른, 아래], 96칸 상자 기준.")
print("const petClockBounds = <String, List<int>>{")
print("\n".join(rows))
print("};")
