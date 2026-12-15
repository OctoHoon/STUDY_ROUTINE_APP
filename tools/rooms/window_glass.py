"""기본 방 창문 유리를 투명하게 뚫어 뒤의 하늘(시간대별)이 비치게 한다.
python3 tools/rooms/window_glass.py  (assets/rooms/room_base.png 를 고침, 원본은 tools/rooms/room_base_orig.png)"""
import os, shutil
from PIL import Image
src = 'assets/rooms/room_base.png'
orig = 'tools/rooms/room_base_orig.png'
if not os.path.exists(orig):
    shutil.copy(src, orig)
im = Image.open(orig).convert('RGBA')
px = im.load()
boxes = [(15, 95, 85, 165), (245, 45, 305, 105)]
n = 0
for x0, y0, x1, y1 in boxes:
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b, a = px[x, y]
            if g >= 235 and r <= 248 and b >= 170:
                # 노르스름한 빛 반사는 살짝 남기고, 나머지 유리는 거의 투명하게.
                px[x, y] = (r, g, b, 70 if b < 210 else 25)
                n += 1
im.save(src)
print('glass px', n)
