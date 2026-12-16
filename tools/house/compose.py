"""여러 방 집 바탕 그림을 만든다(위에서 본 네모 격자, 칸 32px).
python3 tools/house/compose.py -> assets/house/house.png, lib 쪽 배치는 lib/domain/house.dart 와 숫자를 맞춘다."""
import random, json, os
from PIL import Image, ImageDraw
T=32
WP=3            # 벽지 띠 높이(칸)
# 방: id, 이름, 종류, 안쪽 왼쪽 위 칸 x, y, 가로, 세로(벽지 포함). lib/domain/house.dart houseRooms 와 같게.
# 종류: wood 나무 바닥, bath 타일, kitchen 체크, gym 매트, green 유리 온실, yard 앞마당(벽지 없음).
ROOMS=[(6,'거실','living',13,14,12,11),(4,'침실','wood',3,15,9,10),(2,'부엌','kitchen',26,14,9,11),
       (1,'공부방','study',13,2,12,11),(5,'운동방','gym',2,3,10,11),(0,'욕실','bath',26,6,9,7),
       (3,'온실','green',29,28,9,7),(7,'앞마당','yard',2,26,38,10)]
YARD_CUT=(28,27,11,9)          # 마당 안 온실(벽 포함) 자리
GARDEN=[(4,28,2,5),(7,28,2,5),(10,28,2,5)]   # 텃밭(못 지나감)
PATHS=[(18,26,13,1),(18,27,2,1)]
# 문: 두 방, 문 칸 왼쪽 위 x, y, 가로, 세로. 세로 벽 문은 1×2, 가로 벽 문은 2×(1+아래 방 벽지).
DOORS=[(4,6,12,21,1,2),(6,2,25,20,1,2),(1,6,23,13,2,1+WP),(5,1,12,10,1,2),(1,0,25,10,1,2),
       (6,7,18,25,2,1),(7,3,29,27,2,1+WP)]
COLS_T,ROWS_T=42,38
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
def grass(x0,y0,w,h):
    G=[hx('#7fb069'),hx('#76a862'),hx('#86b870')]
    for yy in range(y0,y0+h):
        for xx in range(x0,x0+w):
            px[xx,yy]=G[((xx//8)+(yy//8)*3+rnd.randint(0,1))%3] if rnd.random()<0.97 else hx('#5e8f4b')
def stones(x0,y0,w,h):
    for yy in range(y0,y0+h,16):
        for xx in range(x0,x0+w,16):
            c=rnd.choice([hx('#d9cdb4'),hx('#cfc2a6'),hx('#e3d8c0')])
            d.rectangle((xx+1,yy+1,xx+14,yy+14),fill=c,outline=hx('#9c8f78'))
def tiles(x0,y0,w,h,a,b,s=16,check=False,grout=None):
    for yy in range(y0,y0+h):
        for xx in range(x0,x0+w):
            i=((xx-x0)//s+(yy-y0)//s)%2
            c=(a if i==0 else b) if check else a
            if grout and ((xx-x0)%s==0 or (yy-y0)%s==0): c=grout
            px[xx,yy]=c
def greenfloor(x0,y0,w,h):
    grass(x0,y0,w,h)
    for yy in range(y0+16,y0+h-16,48):
        for xx in range(x0+16+((yy//48)%2)*24,x0+w-24,48):
            d.ellipse((xx,yy,xx+26,yy+18),fill=hx('#d9cdb4'),outline=hx('#9c8f78'))
FLOORS={'bath':lambda x,y,w,h:tiles(x,y,w,h,hx('#dff1f4'),None,s=20,grout=hx('#a9cdd6')),
 'kitchen':lambda x,y,w,h:tiles(x,y,w,h,hx('#f6ead2'),hx('#d9785f'),s=20,check=True),
 'gym':lambda x,y,w,h:tiles(x,y,w,h,hx('#6f8f86'),hx('#64847b'),s=32,check=True,grout=hx('#4c665f')),
 'green':greenfloor}
PAL={'bath':[hx('#eef4f2'),hx('#a9d3d8'),hx('#ffffff')],'study':PAPERS[1],'kitchen':[hx('#f7ecd0'),hx('#e7b878'),hx('#d98b6a')],
     'wood':PAPERS[0],'gym':PAPERS[2],'living':[hx('#fbe9c7'),hx('#f2b66d'),hx('#9cc59a')]}
def glasswall(x0,y0,w,h):
    for yy in range(y0,y0+h):
        for xx in range(x0,x0+w):
            px[xx,yy]=hx('#cfeee6') if (xx-x0)%32>2 and (yy-y0)%32>2 else hx('#6f9e8c')
    d.rectangle((x0,y0+h-8,x0+w-1,y0+h-1),fill=hx('#6f9e8c'))
def shade(x0,y0,w):
    for xx in range(x0,x0+w):
        for k,a in ((0,70),(1,60),(2,45),(3,30),(4,18)):
            yy=y0+k; p=px[xx,yy]; px[xx,yy]=(p[0]*(255-a)//255,p[1]*(255-a)//255,p[2]*(255-a)//255,255)
# 바탕은 풀밭, 방마다 둘레 1칸을 벽으로 세운 뒤 방을 판다.
grass(0,0,W,H)
for rid,name,kind,rx,ry,rw,rh in ROOMS:
    if kind=='yard': continue
    for yy in range((ry-1)*T,(ry+rh+1)*T,T): wood((rx-1)*T,yy,(rw+2)*T,T)
for x,y,w,h in PATHS: stones(x*T,y*T,w*T,h*T)
SOIL=hx('#8a5a3a'); SOILD=hx('#6e4429'); LEAF=hx('#4f9a3c'); LEAF2=hx('#7cc85a')
for gx,gy,gw,gh in GARDEN:
    x0,y0=gx*T+4,gy*T+4
    d.rectangle((x0,y0,x0+gw*T-9,y0+gh*T-9),fill=SOIL,outline=SOILD,width=3)
    for yy in range(y0+14,y0+gh*T-14,24):
        for xx in (x0+14,x0+gw*T-24):
            d.ellipse((xx-6,yy-4,xx,yy+2),fill=LEAF); d.ellipse((xx,yy-4,xx+6,yy+2),fill=LEAF2); d.line((xx,yy,xx,yy+6),fill=LEAF)
FENCE=hx('#fff1d6'); FENCE2=hx('#f3e2c0')
def fence_h(x0,x1,y):
    d.rectangle((x0,y+8,x1,y+12),fill=FENCE2,outline=OUTL)
    for xx in range(x0,x1+1,24): d.rectangle((xx,y,xx+7,y+22),fill=FENCE,outline=OUTL)
def fence_v(x,y0,y1):
    d.rectangle((x+12,y0,x+16,y1),fill=FENCE2,outline=OUTL)
    for yy in range(y0,y1+1,24): d.rectangle((x+10,yy,x+18,yy+12),fill=FENCE,outline=OUTL)
fence_h(1*T+10,40*T+18,36*T+2); fence_v(1*T,26*T,36*T+12); fence_v(40*T,26*T,36*T+12)
rooms=[]
for rid,name,kind,rx,ry,rw,rh in ROOMS:
    x0,y0=rx*T,ry*T
    r=dict(id=rid,name=name,kind=kind,x=rx,y=ry,w=rw,h=rh)
    if kind=='yard':
        r['wall']=0; r['cut']=list(YARD_CUT); rooms.append(r); continue
    if kind=='green': glasswall(x0,y0,rw*T,WP*T)
    else: paper(x0,y0,rw*T,WP*T,PAL[kind])
    FLOORS.get(kind,floor)(x0,y0+WP*T,rw*T,(rh-WP)*T)
    shade(x0,y0+WP*T,rw*T)
    # 위쪽 벽 너머가 다른 방이면 안쪽 벽이라 창문·햇빛이 없다.
    outer=not any(k2 not in ('yard',) and ry2<=ry-2<ry2+rh2 and not (rx+rw<=rx2 or rx2+rw2<=rx) for _,_,k2,rx2,ry2,rw2,rh2 in ROOMS if (rx2,ry2)!=(rx,ry))
    r['window']=outer and kind!='green'
    if r['window']:
        n=1 if rw<10 else 2
        for i in range(n):
            wx=rw//2 if n==1 else (rw//4 if i==0 else rw-rw//4-1)
            img.alpha_composite(window,(x0+wx*T-window.width//2+T//2,y0+22))
            for k in range(52):
                for xx in range(x0+wx*T-16-k//2,x0+wx*T+48+k//2):
                    yy=y0+WP*T+3+k
                    if x0<=xx<x0+rw*T and (k+xx)%2==0 and yy<y0+rh*T:
                        p=px[xx,yy]; px[xx,yy]=(min(255,p[0]+14),min(255,p[1]+12),min(255,p[2]+6),255)
    d.rectangle((x0-1,y0-1,x0+rw*T,y0+rh*T),outline=OUTL)
    r['wall']=WP; rooms.append(r)
doors=[]
for a,b,dx,dy,dw,dh in DOORS:
    x,y=dx*T,dy*T
    floor(x,y,dw*T,dh*T)
    if dw==1:
        d.rectangle((x,y-3,x+T-1,y-1),fill=OUTL)
    else:
        d.rectangle((x-6,y,x-1,y+dh*T-1),fill=WOODL); d.rectangle((x+dw*T,y,x+dw*T+5,y+dh*T-1),fill=WOODL)
        d.rectangle((x-7,y,x-6,y+dh*T-1),fill=OUTL); d.rectangle((x+dw*T+5,y,x+dw*T+6,y+dh*T-1),fill=OUTL)
        if dh>1:
            for k,al in ((0,80),(1,60),(2,40),(3,20)):
                for xx in range(x,x+dw*T):
                    for yy in range(y+k*8,y+k*8+8):
                        p=px[xx,yy]; px[xx,yy]=(p[0]*(255-al)//255,p[1]*(255-al)//255,p[2]*(255-al)//255,255)
    doors.append(dict(a=a,b=b,x=dx,y=dy,w=dw,h=dh))
# 현관(거실↔앞마당) 앞 발판.
FRONT=(18,25)
fx,fy=FRONT[0]*T,FRONT[1]*T
d.rectangle((fx+6,fy+T+4,fx+2*T-7,fy+T+24),fill=hx('#c0583e'),outline=OUTL)
for xx in range(fx+10,fx+2*T-10,6): d.line((xx,fy+T+7,xx,fy+T+21),fill=hx('#e07a5a'))
os.makedirs(OUT,exist_ok=True)
img.save(os.path.join(OUT,'house.png'))
json.dump(dict(tile=T,w=COLS_T,h=ROWS_T,rooms=rooms,doors=doors,wall=WP,front=FRONT,garden=GARDEN),open(os.path.join(HERE,'layout.json'),'w'),indent=1,ensure_ascii=False)
print(W,H,len(rooms),len(doors))
