"""리모델링 집 바탕 그림(위에서 본 네모 격자, 칸 32px, 앞벽 없이 트인 방).
python3 tools/house/compose.py
 -> assets/house/house_<k>.png  : 넓히기 k단계(거실 + ORDER 앞 k개 방)까지 지은 집. 안 지은 방 자리는 풀밭.
 -> assets/house/shade_<k>.png  : 입체감 겹(벽 아래 바닥 그림자). 테마 위·가구 아래에 덮는다.
 -> assets/house/sunbeam_<k>.png: 창문 햇빛(낮에만). 창문 그림은 앱이 assets/house/window.png 를 얹는다.
 -> tools/house/layout.json     : compose_themes.py 가 쓰는 방·문 배치.
숫자는 lib/domain/house.dart houseRooms·houseDoors·houseBuildOrder 와 같게 맞춘다."""
import random, json, os, shutil, math
from PIL import Image, ImageDraw, ImageFilter
T=32
WP=4            # 벽지 띠 높이(칸)
# 방: id, 이름, 종류, 안쪽 왼쪽 위 칸 x, y, 가로, 세로(벽지 포함).
ROOMS=[(6,'거실','living',13,13,16,12),(4,'침실','bed',30,13,9,12),(2,'부엌','kitchen',3,13,9,12),
       (1,'공부방','study',13,1,16,11),(5,'운동방','gym',3,1,9,11),(0,'욕실','bath',30,1,9,11)]
ORDER=[4,2,1,5,0]   # 넓히는 순서
START=6
# 문: 두 방, 문 칸 왼쪽 위 x, y, 가로, 세로. 세로 벽 문은 1×2, 가로 벽 문은 2×(1+아래 방 벽지).
DOORS=[(6,4,29,20,1,2),(2,6,12,20,1,2),(1,6,25,12,2,1+WP),(5,1,12,8,1,2),(1,0,29,8,1,2),(5,2,9,12,2,1+WP),(0,4,31,12,2,1+WP)]
FRONT=(20,25)   # 현관 계단(거실 앞 2칸)
COLS_T,ROWS_T=46,38
W=COLS_T*T; H=ROWS_T*T
HERE=os.path.dirname(os.path.abspath(__file__))
OUT=os.path.join(HERE,'..','..','assets','house')
def hx(s): s=s.lstrip('#'); return tuple(int(s[i:i+2],16) for i in (0,2,4))+(255,)
OUTL=hx('#2a1712')
FL=[hx('#c08050'),hx('#b8784a'),hx('#c98a55'),hx('#b2724a')]
SEAM=hx('#7a4a2e'); FLHI=hx('#d79c64'); FLSH=hx('#a0663f')
CAP=hx('#f1e4c8'); CAP2=hx('#e4d3b0'); CAPHI=hx('#fff6e2'); CAPSH=hx('#c7b08a')
TRIM=hx('#8a5634'); TRIMD=hx('#5e3826'); TRIML=hx('#b07444')
PAL={'living':[hx('#f7e7c6'),hx('#e9c48f'),hx('#c98b5e')],
     'bed':[hx('#f5e2d6'),hx('#e7b3b0'),hx('#c97f86')],
     'kitchen':[hx('#eef0d6'),hx('#bcd39a'),hx('#e19b6b')],
     'study':[hx('#e6eef0'),hx('#a9c7cf'),hx('#6f97a8')],
     'gym':[hx('#eaf0dc'),hx('#9fc3a8'),hx('#5f9479')],
     'bath':[hx('#f4fafb'),hx('#8fcbd6'),hx('#ffffff')]}

def build(k):
    rnd=random.Random(7)
    open_ids={START,*ORDER[:k]}
    rooms=[r for r in ROOMS if r[0] in open_ids]
    img=Image.new('RGBA',(W,H),(0,0,0,0)); d=ImageDraw.Draw(img); px=img.load()

    def floor(x0,y0,w,h):
        y=y0
        while y<y0+h:
            ph=min(14,y0+h-y); x=x0-rnd.randint(0,80)
            while x<x0+w:
                L=rnd.randint(60,120); c=rnd.choice(FL)
                for yy in range(y,y+ph):
                    for xx in range(max(x,x0),min(x+L,x0+w)):
                        cc=c
                        if yy==y: cc=FLHI
                        if yy>=y+ph-3: cc=FLSH
                        px[xx,yy]=cc
                for _ in range(rnd.randint(2,5)):
                    gy=y+rnd.randint(3,ph-5) if ph>8 else y; gx=x+rnd.randint(4,max(5,L-20)); gl=rnd.randint(8,22)
                    for xx in range(max(gx,x0),min(gx+gl,x0+w,x+L-1)): px[xx,gy]=FLSH
                if x0<=x+L-1<x0+w:
                    for yy in range(y,y+ph): px[x+L-1,yy]=SEAM
                x+=L
            for xx in range(x0,x0+w): px[xx,y+ph-1]=SEAM if rnd.random()<0.85 else FLSH
            y+=ph
    def tiles(x0,y0,w,h,a,b,s=16,check=False,grout=None):
        for yy in range(y0,y0+h):
            for xx in range(x0,x0+w):
                i=((xx-x0)//s+(yy-y0)//s)%2
                c=(a if i==0 else b) if check else a
                if grout and ((xx-x0)%s==0 or (yy-y0)%s==0): c=grout
                px[xx,yy]=c
    FLOORS={'bath':lambda x,y,w,h:tiles(x,y,w,h,hx('#dff1f4'),None,s=20,grout=hx('#a9cdd6')),
            'kitchen':lambda x,y,w,h:tiles(x,y,w,h,hx('#f6ead2'),hx('#d9b48a'),s=32,check=True,grout=hx('#c49a70')),
            'gym':lambda x,y,w,h:tiles(x,y,w,h,hx('#6f8f86'),hx('#64847b'),s=32,check=True,grout=hx('#4c665f'))}
    def mix(c1,c2,t): return tuple(int(c1[i]*(1-t)+c2[i]*t) for i in range(3))+(255,)
    def paper(x0,y0,w,h,pal,kind='living'):
        base,s1,s2=pal
        # 바탕 + 방마다 다른 무늬(12-19), 아래 한 칸은 징두리
        d.rectangle((x0,y0,x0+w-1,y0+h-1),fill=base)
        top,bot=y0+8,y0+h-T-2
        if kind=='living':      # 작은 마름모
            for yy in range(y0+14,y0+h-T-6,16):
                for xx in range(x0+8+((yy-y0)//16%2)*8,x0+w-4,16):
                    for dx,dy in ((0,-2),(-2,0),(2,0),(0,2)): px[xx+dx,yy+dy]=s1
                    px[xx,yy]=s2
        elif kind=='bed':       # 작은 꽃
            for yy in range(y0+16,y0+h-T-8,22):
                for xx in range(x0+10+((yy-y0)//22%2)*12,x0+w-6,24):
                    for dx,dy in ((0,-2),(-2,0),(2,0),(0,2)): d.rectangle((xx+dx,yy+dy,xx+dx+1,yy+dy+1),fill=s2)
                    d.rectangle((xx,yy,xx+1,yy+1),fill=hx('#f6d36b'))
                    px[xx+4,yy+4]=s1; px[xx+5,yy+3]=s1
        elif kind=='kitchen':   # 깅엄 체크
            band=mix(base,s1,0.45); cross=mix(base,s1,0.8)
            for yy in range(top,bot):
                for xx in range(x0,x0+w):
                    a1=(xx-x0)%16<6; a2=(yy-y0)%16<6
                    if a1 and a2: px[xx,yy]=cross
                    elif a1 or a2: px[xx,yy]=band
        elif kind=='study':     # 세로 줄무늬 + 가는 선
            st=mix(base,s1,0.55)
            for xx in range(x0,x0+w):
                m=(xx-x0)%24
                if m<10:
                    for yy in range(top,bot): px[xx,yy]=st
                elif m==16:
                    for yy in range(top,bot): px[xx,yy]=mix(base,s2,0.5)
        elif kind=='gym':       # 가로 운동복 줄
            for yy in range(top,bot):
                m=(yy-y0)%40
                c=s1 if 14<=m<20 else (mix(base,s2,0.6) if 22<=m<24 else None)
                if c:
                    for xx in range(x0,x0+w): px[xx,yy]=c
        elif kind=='bath':      # 흰 타일(줄눈) 벽, 위쪽 물결 띠
            g=mix(base,s1,0.7)
            for yy in range(top,y0+h):
                for xx in range(x0,x0+w):
                    r=(yy-top)//12; off=6 if r%2 else 0
                    if (yy-top)%12==0 or (xx-x0+off)%16==0: px[xx,yy]=g
            for xx in range(x0,x0+w):
                yy=top+2+int(2*math.sin((xx-x0)/6))
                for k2 in range(3): px[xx,yy+k2]=s1
        wy=y0+h-T+2
        if kind=='bath':
            # 욕실은 나무 징두리 대신 파란 타일 띠
            d.rectangle((x0,wy,x0+w-1,y0+h-1),fill=s1)
            for xx in range(x0,x0+w,16): d.line((xx,wy,xx,y0+h-1),fill=mix(s1,OUTL,0.25))
            d.line((x0,wy+12,x0+w-1,wy+12),fill=mix(s1,OUTL,0.25))
            d.rectangle((x0,wy,x0+w-1,wy+3),fill=s2); d.line((x0,wy,x0+w-1,wy),fill=mix(s1,OUTL,0.5))
            d.rectangle((x0,y0+h-4,x0+w-1,y0+h-1),fill=mix(s1,OUTL,0.4))
            d.rectangle((x0,y0,x0+w-1,y0+3),fill=s1); d.line((x0,y0+4,x0+w-1,y0+4),fill=mix(s1,OUTL,0.5))
            return
        d.rectangle((x0,wy,x0+w-1,y0+h-1),fill=TRIML)
        for xx in range(x0,x0+w,16): d.line((xx,wy+4,xx,y0+h-6),fill=TRIM)
        d.rectangle((x0,wy,x0+w-1,wy+3),fill=TRIM); d.line((x0,wy,x0+w-1,wy),fill=TRIMD)
        d.rectangle((x0,y0+h-5,x0+w-1,y0+h-1),fill=TRIMD)
        # 천장 쪽 몰딩
        d.rectangle((x0,y0,x0+w-1,y0+3),fill=s2); d.line((x0,y0+4,x0+w-1,y0+4),fill=TRIMD)

    # 1) 풀밭
    G=[hx('#7aad5f'),hx('#84b869'),hx('#8ec273')]
    gr=random.Random(3)
    # 낮은 해상도 무작위 얼룩을 키워서 풀 덩어리 느낌
    n=Image.new('L',(W//32+2,H//32+2)); npx=n.load()
    for yy in range(n.height):
        for xx in range(n.width): npx[xx,yy]=gr.randint(0,255)
    n=n.resize((W+64,H+64),Image.BICUBIC)
    npx=n.load()
    for yy in range(H):
        for xx in range(W):
            v=npx[xx+16,yy+16]+((xx*31+yy*17)%7-3)*6
            px[xx,yy]=G[0] if v<105 else (G[1] if v<165 else G[2])
    for _ in range(900):
        x=rnd.randrange(4,W-4); y=rnd.randrange(4,H-4)
        c=hx('#6a9f52') if rnd.random()<0.8 else hx('#a7d38a')
        d.line((x,y,x-2,y-4),fill=c); d.line((x,y,x+2,y-5),fill=c)
    for _ in range(70):
        x=rnd.randrange(8,W-8); y=rnd.randrange(8,H-8)
        c=rnd.choice([hx('#fff4d6'),hx('#ffd36b'),hx('#f4a6b8')])
        for dx,dy in ((0,-2),(-2,0),(2,0),(0,2)): d.rectangle((x+dx,y+dy,x+dx+1,y+dy+1),fill=c)
        d.rectangle((x,y,x+1,y+1),fill=hx('#e98a3a'))

    inside=set()
    for rid,_,_,rx,ry,rw,rh in rooms:
        for x in range(rx,rx+rw):
            for y in range(ry,ry+rh): inside.add((x,y))
    doors=[dd for dd in DOORS if dd[0] in open_ids and dd[1] in open_ids]
    for a,b,dx,dy,dw,dh in doors:
        for x in range(dx,dx+dw):
            for y in range(dy,dy+dh): inside.add((x,y))
    # 앞(아래)이 바깥인 칸 = 트인 앞면. 그 밖의 둘레는 벽 칸.
    walls=set(); front=set()
    for rid,_,_,rx,ry,rw,rh in rooms:
        for x in range(rx-1,rx+rw+1):
            for y in range(ry-1,ry+rh+1):
                if (x,y) in inside: continue
                if y==ry+rh: front.add((x,y))
                else: walls.add((x,y))
    front-=walls
    # 그림자·햇빛 겹
    sh=Image.new('RGBA',(W,H),(0,0,0,0)); sd=ImageDraw.Draw(sh)
    li=Image.new('RGBA',(W,H),(0,0,0,0)); ld=ImageDraw.Draw(li)

    # 2) 방: 벽지 + 바닥
    layout_rooms=[]
    for rid,name,kind,rx,ry,rw,rh in ROOMS:
        layout_rooms.append(dict(id=rid,name=name,kind=kind,x=rx,y=ry,w=rw,h=rh))
    for rid,name,kind,rx,ry,rw,rh in rooms:
        x0,y0=rx*T,ry*T
        paper(x0,y0,rw*T,WP*T,PAL[kind],kind)
        FLOORS.get(kind,floor)(x0,y0+WP*T,rw*T,(rh-WP)*T)
        fy=y0+WP*T
        sd.rectangle((x0,fy,x0+rw*T,fy+10),fill=(30,10,0,70))
        sd.rectangle((x0,fy,x0+14,y0+rh*T),fill=(30,10,0,60))
        # 위가 바깥이면 창문 자리(앱이 창문을 얹음) 아래로 햇빛
        if not any((x,ry-2) in inside for x in range(rx,rx+rw)):
            n=1 if rw<10 else 2
            for i in range(n):
                wx=rw//2 if n==1 else (rw//4 if i==0 else rw-rw//4-1)
                cx=x0+wx*T+T//2
                pass  # 햇빛은 앱이 걸린 창문마다 sunbeam_one.png 로 얹는다(창문을 옮기면 따라감)
    # 3) 문: 바닥을 잇고, 벽지를 뚫은 문은 양옆 나무 문틀
    for a,b,dx,dy,dw,dh in doors:
        x,y=dx*T,dy*T
        floor(x,y,dw*T,dh*T)
        if dw==1:
            # 옆방으로 가는 문: 양쪽 끝에 문설주 기둥(벽 위에서 본 모양)
            # 문턱 그림자
            for xx in range(x,x+T):
                for yy in range(y,y+dh*T):
                    if xx<x+3 or xx>x+T-4:
                        p=px[xx,yy]; px[xx,yy]=(p[0]*200//255,p[1]*200//255,p[2]*200//255,255)
        else:
            # 위층으로 가는 문: 벽지 띠를 뚫은 문틀(양옆 문설주 + 안쪽으로 갈수록 어두운 통로)
            wall_top=y+T  # 아래 방 벽지 띠 시작(위 칸 = 방 사이 벽)
            for yy in range(y,y+dh*T):
                t=max(0.0,min(1.0,(y+dh*T-yy)/(dh*T-8)))
                al=int(25+70*t) if yy>=wall_top else 95
                for xx in range(x,x+dw*T):
                    p=px[xx,yy]; px[xx,yy]=(p[0]*(255-al)//255,p[1]*(255-al)//255,p[2]*(255-al)//255,255)
            for ex in (x-8,x+dw*T):
                d.rectangle((ex,y,ex+7,y+dh*T-1),fill=TRIM,outline=OUTL)
                d.line((ex+2,y+2,ex+2,y+dh*T-3),fill=TRIML)
            # 문턱
            d.rectangle((x-8,y+dh*T-5,x+dw*T+7,y+dh*T-1),fill=TRIMD)
            d.line((x-8,y+dh*T-5,x+dw*T+7,y+dh*T-5),fill=TRIML)
    # 4) 벽 윗면: 바깥 둘레는 얇게(방 쪽 TH px만), 방 사이 벽은 한 칸. 마스크로 모양을 만들고 무늬를 칠한 뒤 바깥선.
    TH=int(os.environ.get('WALL_TH','20'))
    m=Image.new('L',(W,H),0); md=ImageDraw.Draw(m)
    for (x,y) in walls:
        X,Y=x*T,y*T
        for dx in (-1,0,1):
            for dy in (-1,0,1):
                if (dx,dy)==(0,0) or (x+dx,y+dy) not in inside: continue
                x0=X if dx==0 else (X+T-TH if dx==1 else X); x1=X+T-1 if dx==0 else (X+T-1 if dx==1 else X+TH-1)
                y0=Y if dy==0 else (Y+T-TH if dy==1 else Y); y1=Y+T-1 if dy==0 else (Y+T-1 if dy==1 else Y+TH-1)
                if dx!=0 and dy==0: y0,y1=Y,Y+T-1
                if dy!=0 and dx==0: x0,x1=X,X+T-1
                md.rectangle((x0,y0,x1,y1),fill=255)
        # 벽 칸끼리 이어지게: 이웃 벽 칸 쪽으로 띠를 늘린다
    # 이웃 벽 칸과 이음(모서리 틈 메우기)
    mp=m.load()
    for (x,y) in walls:
        X,Y=x*T,y*T
        for dx,dy in ((1,0),(0,1)):
            if (x+dx,y+dy) not in walls: continue
            # 두 칸 경계에서 양쪽 다 칠해진 줄을 이어 칠한다
            if dx==1:
                for yy in range(Y,Y+T):
                    if mp[X+T-1,yy] and mp[X+T,yy]: pass
            # (경계는 이미 맞닿아 있음)
    STYLE=os.environ.get('WALL_STYLE','wood')
    if STYLE=='wood':
        BASE,HI,SH,SEAMC=hx('#a26c45'),hx('#c99262'),hx('#7a4b2d'),hx('#5e3826')
    else:
        BASE,HI,SH,SEAMC=CAP,CAPHI,CAP2,CAPSH
    tex=Image.new('RGBA',(W,H),BASE); td=ImageDraw.Draw(tex); tp=tex.load()
    # 판자 이음매: 가로 띠는 세로 이음, 세로 띠는 가로 이음
    for yy in range(0,H,T):
        for xx in range(0,W,48):
            td.line((xx,yy,xx,yy+T-1),fill=SEAMC)
    # 세로 띠(왼쪽·오른쪽 벽)는 가로 이음매
    for (x,y) in walls:
        X,Y=x*T,y*T
        side=((x-1,y) in inside) or ((x+1,y) in inside)
        updown=((x,y-1) in inside) or ((x,y+1) in inside)
        if side and not updown:
            for xx in range(X,X+T): tp[xx,Y]=SEAMC if (x+y)%2==0 else BASE
            for yy in range(Y,Y+T):
                for xx in range(X,X+T):
                    if xx%48==0: tp[xx,yy]=BASE
    mask=m
    outl=Image.new('L',(W,H),0); op=outl.load()
    for yy in range(1,H-1):
        for xx in range(1,W-1):
            if not mp[xx,yy]: continue
            if not (mp[xx-1,yy] and mp[xx+1,yy] and mp[xx,yy-1] and mp[xx,yy+1]): op[xx,yy]=255
    # 윗변 밝게, 아랫변 어둡게(위에서 비추는 빛)
    hi=Image.new('L',(W,H),0); hp=hi.load(); shm=Image.new('L',(W,H),0); sp=shm.load()
    for yy in range(3,H-6):
        for xx in range(0,W):
            if not mp[xx,yy]: continue
            if not mp[xx,yy-2] or not mp[xx,yy-3]: hp[xx,yy]=255
            if not mp[xx,yy+3] or not mp[xx,yy+4] or not mp[xx,yy+5]: sp[xx,yy]=255
    layer=Image.new('RGBA',(W,H),(0,0,0,0))
    layer.paste(tex,(0,0),mask)
    layer.paste(Image.new('RGBA',(W,H),HI),(0,0),hi)
    layer.paste(Image.new('RGBA',(W,H),SH),(0,0),shm)
    layer.paste(Image.new('RGBA',(W,H),OUTL),(0,0),outl)
    # 모서리 기둥: 대각선으로만 방에 닿는 벽 칸
    POST,POSTHI=hx('#7a4b2d'),hx('#a26c45')
    ld2=ImageDraw.Draw(layer)
    for (x,y) in walls:
        if any((x+dx,y+dy) in inside for dx,dy in ((1,0),(-1,0),(0,1),(0,-1))): continue
        for dx,dy in ((1,1),(1,-1),(-1,1),(-1,-1)):
            if (x+dx,y+dy) not in inside: continue
            X,Y=x*T,y*T
            x0=X+T-TH-2 if dx==1 else X; y0=Y+T-TH-2 if dy==1 else Y
            ld2.rectangle((x0,y0,x0+TH+1,y0+TH+1),fill=POST,outline=OUTL,width=2)
            ld2.line((x0+2,y0+2,x0+TH-1,y0+2),fill=POSTHI); ld2.line((x0+2,y0+2,x0+2,y0+TH-1),fill=POSTHI)
            break
    # 바깥 둘레 그림자(풀밭에)
    sd.bitmap((3,5),m,fill=(20,30,10,60))
    img.alpha_composite(layer); d=ImageDraw.Draw(img); px=img.load()
    # 옆방 문 양 끝 문설주(벽 위에 얹어 보이게)
    for a2,b2,dx2,dy2,dw2,dh2 in doors:
        if dw2!=1: continue
        x,y=dx2*T,dy2*T
        for jy in (y-10,y+dh2*T):
            d.rectangle((x-1,jy,x+T,jy+9),fill=POST,outline=OUTL,width=2)
            d.line((x+2,jy+2,x+T-3,jy+2),fill=POSTHI)
    # 5) 트인 앞면: 나무 문지방 + 돌 기초(현관은 계단)
    STONE=[hx('#b9b2a6'),hx('#a8a194'),hx('#c6bfb2')]
    for (x,y) in sorted(front):
        X,Y=x*T,y*T
        if (x,y) in ((FRONT[0],FRONT[1]),(FRONT[0]+1,FRONT[1])): continue
        d.rectangle((X,Y,X+T-1,Y+9),fill=TRIML); d.line((X,Y,X+T-1,Y),fill=TRIMD); d.line((X,Y+9,X+T-1,Y+9),fill=TRIMD)
        d.line((X,Y+2,X+T-1,Y+2),fill=hx('#c98a55'))
        for sx in range(0,T,16):
            c=STONE[(x*2+sx//16)%3]
            d.rectangle((X+sx,Y+10,X+sx+15,Y+21),fill=c,outline=hx('#6f675c'))
        sd.rectangle((X,Y+22,X+T-1,Y+28),fill=(20,30,10,70))
        if (x-1,y) not in front: d.line((X,Y,X,Y+21),fill=OUTL)
        if (x+1,y) not in front: d.line((X+T-1,Y,X+T-1,Y+21),fill=OUTL)
    fx,fy=FRONT[0]*T,FRONT[1]*T
    if START in open_ids:
        for i,(c,hh) in enumerate(((hx('#d8cdb8'),11),(hx('#c4b89f'),11),(hx('#b3a68b'),10))):
            yy=fy+i*11
            d.rectangle((fx-4-i*3,yy,fx+2*T+3+i*3,yy+hh),fill=c,outline=hx('#6f675c'))
            d.line((fx-3-i*3,yy+1,fx+2*T+2+i*3,yy+1),fill=hx('#efe6d4'))
        for px0 in (fx-14,fx+2*T+4):
            d.rectangle((px0,fy-30,px0+9,fy+12),fill=TRIML,outline=OUTL)
            d.rectangle((px0-1,fy-34,px0+10,fy-29),fill=TRIM,outline=OUTL)
        sd.rectangle((fx-12,fy+33,fx+2*T+12,fy+40),fill=(20,30,10,60))
        # 디딤돌 길
        for i,(ox,oy) in enumerate(((4,48),(34,62),(8,90),(30,112),(10,140),(28,170))):
            ex,ey=fx+ox,fy+oy
            d.ellipse((ex,ey,ex+26,ey+16),fill=hx('#d9cdb4'),outline=hx('#8c806b'))
            d.arc((ex+3,ey+2,ex+23,ey+12),200,330,fill=hx('#f2ead8'))
    # 6) 현관 양옆 덤불
    BUSH=[hx('#4f8f3e'),hx('#62a64a'),hx('#7cc05c')]
    xs=[r[3] for r in rooms]; xe=[r[3]+r[5] for r in rooms]
    bl=(min(xs)-1)*T; br=(max(xe)+1)*T
    by=(FRONT[1]+1)*T
    def bush(cx,cy,s):
        d.ellipse((cx-s,cy-s*0.8,cx+s,cy+s*0.8),fill=BUSH[0],outline=OUTL,width=2)
        d.ellipse((cx-s*0.75,cy-s*0.75,cx+s*0.45,cy+s*0.25),fill=BUSH[1])
        d.ellipse((cx-s*0.5,cy-s*0.62,cx+s*0.05,cy-s*0.2),fill=BUSH[2])
    for cx,s in ((bl+18,22),(bl+58,16),(fx-56,16),(fx+2*T+56,16),(br-58,16),(br-18,22)):
        sd.ellipse((cx-s,by+s*0.5,cx+s,by+s*1.1),fill=(20,30,10,60))
        bush(cx,by+4,s)

    img.alpha_composite(Image.new('RGBA',(W,H),(0,0,0,0)))
    shade=sh.filter(ImageFilter.GaussianBlur(4))
    beam=li.filter(ImageFilter.GaussianBlur(3))
    img.save(os.path.join(OUT,f'house_{k}.png'),optimize=True)
    shade.save(os.path.join(OUT,f'shade_{k}.png'),optimize=True)
    return layout_rooms

for k in range(len(ORDER)+1):
    lr=build(k)
    print('stage',k,os.path.getsize(os.path.join(OUT,f'house_{k}.png'))//1024,'KB')
shutil.copy(os.path.join(HERE,'window.png'),os.path.join(OUT,'window.png'))
json.dump(dict(tile=T,w=COLS_T,h=ROWS_T,rooms=lr,doors=[dict(a=a,b=b,x=x,y=y,w=w,h=h) for a,b,x,y,w,h in DOORS],
               wall=WP,front=FRONT,order=ORDER),open(os.path.join(HERE,'layout.json'),'w'),indent=1,ensure_ascii=False)
