"""여러 방 집 바탕 그림을 만든다(위에서 본 네모 격자, 칸 32px).
python3 tools/house/compose.py -> assets/house/house.png, lib 쪽 배치는 lib/domain/house.dart 와 숫자를 맞춘다."""
import random, json, os
from PIL import Image, ImageDraw
T=32
WP=3            # 벽지 띠 높이(칸)
# 방: id, 이름, 안쪽 왼쪽 위 칸 x, y, 가로, 세로(벽지 포함). lib/domain/house.dart houseRooms 와 같게.
ROOMS=[(0,'욕실',1,1,8,8),(1,'공부방',10,1,12,10),(2,'부엌',23,1,14,9),
       (3,'온실',1,10,8,14),(4,'침실',10,12,12,12),(5,'운동방',23,11,14,13)]
# 문: 두 방, 문 칸 왼쪽 위 x, y, 가로, 세로. 세로 벽 문은 1×2, 가로 벽 문은 2×(1+아래 방 벽지).
DOORS=[(1,4,15,11,2,1+WP),(3,4,9,19,1,2),(4,5,22,19,1,2),(0,1,9,6,1,2),(1,2,22,6,1,2),(2,5,29,10,2,1+WP)]
COLS_T,ROWS_T=38,25
W=COLS_T*T; H=ROWS_T*T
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
window=Image.open(os.path.join(HERE,'window.png')).convert('RGBA')
# 바탕은 전부 벽, 방은 그 위에 판다.
for yy in range(0,H,T):
    wood(0,yy,W,T)
PAL={0:[hx('#eef4f2'),hx('#a9d3d8'),hx('#ffffff')],1:PAPERS[1],2:[hx('#f7ecd0'),hx('#e7b878'),hx('#d98b6a')],3:[hx('#eef3df'),hx('#a9cc98'),hx('#f3d27a')],4:PAPERS[0],5:PAPERS[2]}
def shade(x0,y0,w):
    for xx in range(x0,x0+w):
        for k,a in ((0,70),(1,60),(2,45),(3,30),(4,18)):
            yy=y0+k; p=px[xx,yy]; px[xx,yy]=(p[0]*(255-a)//255,p[1]*(255-a)//255,p[2]*(255-a)//255,255)
rooms=[]
for rid,name,rx,ry,rw,rh in ROOMS:
    x0,y0=rx*T,ry*T
    paper(x0,y0,rw*T,WP*T,PAL[rid])
    floor(x0,y0+WP*T,rw*T,(rh-WP)*T)
    shade(x0,y0+WP*T,rw*T)
    n=1 if rw<10 else 2
    for i in range(n):
        wx=rw//2 if n==1 else (rw//4 if i==0 else rw-rw//4-1)
        img.alpha_composite(window,(x0+wx*T-window.width//2+T//2,y0+22))
        for k in range(52):
            for xx in range(x0+wx*T-16-k//2,x0+wx*T+48+k//2):
                yy=y0+WP*T+3+k
                if x0<=xx<x0+rw*T and (k+xx)%2==0 and yy<y0+rh*T:
                    p=px[xx,yy]; px[xx,yy]=(min(255,p[0]+14),min(255,p[1]+12),min(255,p[2]+6),255)
    # 방 테두리 그림자 선
    d.rectangle((x0-1,y0-1,x0+rw*T,y0+rh*T),outline=OUTL)
    rooms.append(dict(id=rid,name=name,x=rx,y=ry,w=rw,h=rh))
doors=[]
for a,b,dx,dy,dw,dh in DOORS:
    x,y=dx*T,dy*T
    floor(x,y,dw*T,dh*T)
    if dw==1:
        d.rectangle((x,y-2,x+T-1,y-1),fill=OUTL)
    else:
        d.rectangle((x-6,y,x-1,y+dh*T-1),fill=WOODD); d.rectangle((x+dw*T,y,x+dw*T+5,y+dh*T-1),fill=WOODD)
    doors.append(dict(a=a,b=b,x=dx,y=dy,w=dw,h=dh))
# 현관: 침실 아래 바깥벽에 2칸 문(평소엔 못 지나감, 처음 입장 때만) + 발판.
FRONT=(15,24)
fx,fy=FRONT[0]*T,FRONT[1]*T
floor(fx,fy,2*T,T)
d.rectangle((fx-6,fy,fx-1,fy+T-1),fill=WOODD); d.rectangle((fx+2*T,fy,fx+2*T+5,fy+T-1),fill=WOODD)
d.rectangle((fx+6,fy+8,fx+2*T-7,fy+T-6),fill=hx('#c0583e')); d.rectangle((fx+6,fy+8,fx+2*T-7,fy+T-6),outline=OUTL)
for xx in range(fx+10,fx+2*T-10,6): d.line((xx,fy+11,xx,fy+T-9),fill=hx('#e07a5a'))
os.makedirs(OUT,exist_ok=True)
img.save(os.path.join(OUT,'house.png'))
json.dump(dict(tile=T,w=COLS_T,h=ROWS_T,rooms=rooms,doors=doors,wall=WP,front=FRONT),open(os.path.join(HERE,'layout.json'),'w'),indent=1,ensure_ascii=False)
print(W,H,len(rooms),len(doors))
