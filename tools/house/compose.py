"""여러 방 집 바탕 그림을 만든다(위에서 본 네모 격자, 칸 16px).
python3 tools/house/compose.py -> assets/house/house.png, lib 쪽 배치는 lib/domain/house.dart 와 숫자를 맞춘다."""
import random, json, os
from PIL import Image, ImageDraw
T=32
COLS,ROWS=3,2
FW,FH=12,7      # 방 바닥 칸
WP=3            # 벽지 띠 높이(칸)
ROOM_W,ROOM_H=FW,WP+FH
W=(1+COLS*(ROOM_W+1))*T
H=(1+ROWS*(ROOM_H+1))*T
HERE=os.path.dirname(os.path.abspath(__file__))
OUT=os.path.join(HERE,'..','..','assets','house')
rnd=random.Random(7)
def hx(s): s=s.lstrip('#'); return tuple(int(s[i:i+2],16) for i in (0,2,4))+(255,)
FL=[hx('#c08050'),hx('#b8784a'),hx('#c98a55'),hx('#b2724a')]
SEAM=hx('#7a4a2e'); FLHI=hx('#d79c64'); FLSH=hx('#a0663f')
WOOD=[hx('#5e392a'),hx('#5b3527'),hx('#552f23')]; WOODD=hx('#43231c'); WOODL=hx('#74452e'); OUTL=hx('#251011')
PAPERS=[ [hx('#f6e2bd'),hx('#e5aaa4'),hx('#c2c18d')], [hx('#f4e6c8'),hx('#a9c7cf'),hx('#e9c98f')], [hx('#f3e3c4'),hx('#c9b3d9'),hx('#9fc3a8')] ]
img=Image.new('RGBA',(W,H),(0,0,0,0)); d=ImageDraw.Draw(img)
px=img.load()
def floor(x0,y0,w,h,tint=0):
    # 가로 널빤지: 높이 6px, 길이 들쑥날쑥
    y=y0
    while y<y0+h:
        ph=min(14,y0+h-y); x=x0-rnd.randint(0,80)
        while x<x0+w:
            L=rnd.randint(60,120); c=rnd.choice(FL)
            for yy in range(y,y+ph):
                for xx in range(max(x,x0),min(x+L,x0+w)):
                    cc=c
                    if yy<=y+1: cc=FLHI if yy==y else c
                    if yy>=y+ph-3: cc=FLSH
                    px[xx,yy]=cc
            # 나뭇결 몇 줄
            for _ in range(rnd.randint(2,5)):
                gy=y+rnd.randint(3,ph-5) if ph>8 else y; gx=x+rnd.randint(4,max(5,L-20)); gl=rnd.randint(8,22)
                for xx in range(max(gx,x0),min(gx+gl,x0+w,x+L-1)): px[xx,gy]=FLSH
            if x+L<x0+w and x+L>=x0:
                for yy in range(y,y+ph): px[x+L-1,yy]=SEAM
            x+=L
        for xx in range(x0,x0+w): px[xx,y+ph-1]=SEAM if rnd.random()<0.85 else FLSH
        y+=ph
def wood(x0,y0,w,h,vertical=False):
    for yy in range(y0,y0+h):
        for xx in range(x0,x0+w):
            k=(xx-x0) if vertical else (yy-y0)
            c=WOOD[(k//9)%3]
            if rnd.random()<0.03: c=WOODD
            px[xx,yy]=c
    d.rectangle((x0,y0,x0+w-1,y0+h-1),outline=OUTL,width=2)
    if w>4 and h>4:
        d.rectangle((x0+2,y0+2,x0+w-3,y0+3),fill=WOODL)
def paper(x0,y0,w,h,pal):
    base,s1,s2=pal
    for xx in range(x0,x0+w):
        m=(xx-x0)%24
        c=base if m<12 else (s1 if m<18 else (s2 if m<22 else base))
        for yy in range(y0,y0+h):
            cc=c
            px[xx,yy]=cc
    # 작은 꽃무늬
    for yy in range(y0+20,y0+h-16,24):
        for xx in range(x0+6+((yy//24)%2)*12,x0+w-4,24):
            for dx,dy in ((0,0),(1,0),(-1,0),(0,1),(0,-1),(2,0),(-2,0),(0,2),(0,-2)):
                px[xx+dx,yy+dy]=s1 if (dx or dy) else s2
    # 위 몰딩·아래 걸레받이
    d.rectangle((x0,y0,x0+w-1,y0+5),fill=WOODL); d.rectangle((x0,y0+6,x0+w-1,y0+7),fill=WOODD)
    d.rectangle((x0,y0+h-8,x0+w-1,y0+h-1),fill=WOOD[0]); d.rectangle((x0,y0+h-8,x0+w-1,y0+h-7),fill=WOODL); d.rectangle((x0,y0+h-2,x0+w-1,y0+h-1),fill=WOODD)
src=Image.open(os.path.join(HERE,'src_hb.png')).convert('RGBA')
window=Image.open(os.path.join(HERE,'window.png')).convert('RGBA')
rooms=[]
for r in range(ROWS):
    for c in range(COLS):
        x0=(1+c*(ROOM_W+1))*T; y0=(1+r*(ROOM_H+1))*T
        pal=PAPERS[(r*COLS+c)%3]
        paper(x0,y0,ROOM_W*T,WP*T,pal)
        floor(x0,y0+WP*T,ROOM_W*T,FH*T)
        # 벽지 아래 그림자
        for xx in range(x0,x0+ROOM_W*T):
            for k,a in ((0,70),(1,60),(2,45),(3,30),(4,18)):
                yy=y0+WP*T+k; p=px[xx,yy]; px[xx,yy]=(p[0]*(255-a)//255,p[1]*(255-a)//255,p[2]*(255-a)//255,255)
        for wx in (3,8):
            img.alpha_composite(window,(x0+wx*T-window.width//2+T//2,y0+22))
            # 창문 빛
            for k in range(52):
                for xx in range(x0+wx*T-16-k//2,x0+wx*T+48+k//2):
                    yy=y0+WP*T+3+k
                    if x0<=xx<x0+ROOM_W*T and (k+xx)%2==0:
                        p=px[xx,yy]; px[xx,yy]=(min(255,p[0]+14),min(255,p[1]+12),min(255,p[2]+6),255)
        rooms.append(dict(id=r*COLS+c,col=c,row=r,x=1+c*(ROOM_W+1),y=1+r*(ROOM_H+1)))
# 벽(바깥·사이)
for c in range(COLS+1):
    wood(c*(ROOM_W+1)*T,0,T,H,vertical=True)
for r in range(ROWS+1):
    wood(0,r*(ROOM_H+1)*T,W,T)
# 문: 옆방 사이(세로 벽에 2칸), 위아래 방 사이(가로 벽+아래 방 벽지 띠를 뚫음)
doors=[]
for r in range(ROWS):
    for c in range(COLS-1):
        x=(c+1)*(ROOM_W+1)*T; y=(1+r*(ROOM_H+1)+WP+3)*T
        floor(x,y,T,2*T)
        d.rectangle((x,y-2,x+T-1,y-1),fill=OUTL)
        doors.append(dict(x=(c+1)*(ROOM_W+1),y=1+r*(ROOM_H+1)+WP+3,w=1,h=2))
for r in range(ROWS-1):
    for c in range(COLS):
        x=(1+c*(ROOM_W+1)+ROOM_W//2-1)*T; y=(r+1)*(ROOM_H+1)*T
        floor(x,y,2*T,(1+WP)*T)
        d.rectangle((x-6,y,x-1,y+(1+WP)*T-1),fill=WOODD); d.rectangle((x+2*T,y,x+2*T+5,y+(1+WP)*T-1),fill=WOODD)
        doors.append(dict(x=1+c*(ROOM_W+1)+ROOM_W//2-1,y=(r+1)*(ROOM_H+1),w=2,h=1+WP))
os.makedirs(OUT,exist_ok=True)
img.save(os.path.join(OUT,'house.png'))
json.dump(dict(tile=T,w=W//T,h=H//T,rooms=rooms,doors=doors,floor=[FW,FH],wall=WP),open(os.path.join(HERE,'layout.json'),'w'),indent=1)
print(W,H,len(rooms),len(doors))
