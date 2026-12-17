"""집 입체감 겹 그림(반투명): 벽을 살짝 어둡게, 방과 맞닿은 벽 윗면 밝은 띠, 옆벽이 바닥에 드리우는 그림자, 창문 빛.
python3 tools/house/compose_shade.py -> assets/house/shade.png (테마 위·가구 아래에 덮는다)"""
import os, json
from PIL import Image, ImageDraw, ImageFilter
HERE=os.path.dirname(os.path.abspath(__file__))
L=json.load(open(os.path.join(HERE,'layout.json')))
T=L['tile']; WP=L['wall']; W,H=L['w']*T,L['h']*T
inside=set(); walls=set()
ROOMS=[r for r in L['rooms'] if r.get('kind')!='yard']
for r in ROOMS:
    for x in range(r['x'],r['x']+r['w']):
        for y in range(r['y'],r['y']+r['h']): inside.add((x,y))
for dd in L['doors']:
    for x in range(dd['x'],dd['x']+dd['w']):
        for y in range(dd['y'],dd['y']+dd['h']): inside.add((x,y))
for r in ROOMS:
    for x in range(r['x']-1,r['x']+r['w']+1):
        for y in range(r['y']-1,r['y']+r['h']+1):
            if (x,y) not in inside: walls.add((x,y))
img=Image.new('RGBA',(W,H),(0,0,0,0))
# 1) 벽: 어둡게 + 방 쪽 가장자리 밝은 윗면 띠
d=ImageDraw.Draw(img)
for y in range(L['h']):
    for x in range(L['w']):
        if (x,y) not in walls: continue
        d.rectangle((x*T,y*T,x*T+T-1,y*T+T-1),fill=(16,6,2,70))
hl=Image.new('RGBA',(W,H),(0,0,0,0)); hd=ImageDraw.Draw(hl)
for y in range(L['h']):
    for x in range(L['w']):
        if (x,y) not in walls: continue
        X,Y=x*T,y*T
        if (x,y+1) in inside: hd.rectangle((X,Y+T-8,X+T-1,Y+T-3),fill=(255,226,180,120))
        if (x+1,y) in inside: hd.rectangle((X+T-7,Y,X+T-2,Y+T-1),fill=(255,226,180,95))
        if (x-1,y) in inside: hd.rectangle((X+1,Y,X+5,Y+T-1),fill=(255,210,160,60))
img.alpha_composite(hl)
# 2) 바닥 그림자(왼쪽 벽이 오른쪽으로 드리움, 벽지 띠 아래) + 3) 창문 빛
sh=Image.new('RGBA',(W,H),(0,0,0,0)); sd=ImageDraw.Draw(sh)
li=Image.new('RGBA',(W,H),(0,0,0,0)); ld=ImageDraw.Draw(li)
for r in ROOMS:
    x0,y0,w,h=r['x']*T,r['y']*T,r['w']*T,r['h']*T
    fy=y0+WP*T
    sd.rectangle((x0,fy,x0+16,y0+h),fill=(30,10,0,80))
    sd.rectangle((x0,fy,x0+w,fy+10),fill=(30,10,0,60))
    n=(1 if r['w']<10 else 2) if r.get('window') else 0
    for i in range(n):
        wx=r['w']//2 if n==1 else (r['w']//4 if i==0 else r['w']-r['w']//4-1)
        cx=x0+wx*T+T//2
        ld.polygon([(cx-22,fy),(cx+22,fy),(cx+62,fy+4*T),(cx-4,fy+4*T)],fill=(255,240,190,46))
img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(5)))
# 창문 빛은 낮에만 보이도록 따로 저장(sunbeam.png)
beam=li.filter(ImageFilter.GaussianBlur(3))
beam.save(os.path.join(HERE,'..','..','assets','house','sunbeam.png'),optimize=True)
# 방 밖으로 번진 빛·그림자는 지운다(벽 쪽은 1)만 남김)
px=img.load(); base=Image.new('RGBA',(W,H),(0,0,0,0))
out=os.path.join(HERE,'..','..','assets','house','shade.png')
img.save(out,optimize=True); print(os.path.getsize(out)//1024,'KB')
