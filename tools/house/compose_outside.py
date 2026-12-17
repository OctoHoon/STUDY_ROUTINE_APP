from PIL import Image, ImageDraw
import os,random
HERE=os.path.dirname(os.path.abspath(__file__))
src=Image.open(os.path.join(HERE,'outside_src.png')).convert('RGBA'); W,H=src.size
BG=(42,43,44,255)
def tri_in(x,y):
    # 가운데 박공 지붕 삼각형 (215,0)-(118,195)-(312,195)
    if y>195: return False
    l=215-(97*y/195); r=215+(97*y/195)
    return l<=x<=r
def keep(x,y):
    if tri_in(x,y): return True
    if 140<=x<=292 and 150<=y<=275: return True
    if 178<=x<=255 and 270<=y<=300: return True
    if 136<=x<=180 and 8<=y<=110: return True
    if 136<=x<=215 and 60<=y<=110 and x<=215-(97*y/195)+40: return True
    return False
def zone_left(x,y):
    if 100<=x<=145 and 243<=y<=272: return False  # 덤불
    return (38<=x<=160 and 60<=y<190) or (56<=x<=160 and 190<=y<=266)
def zone_right(x,y):
    return (265<=x<=374 and 60<=y<190) or (283<=x<=360 and 190<=y<=266)
def zone_dormer(x,y):
    if 230<=x<=300 and 20<=y<=100 and not (265<=x and y>=86): return True
    return False
lawn=src.crop((60,282,140,322))
def keep_d(x,y):
    # 지붕창을 지울 때는 오른쪽 경사를 조금 안쪽으로
    if y<100 and x>215+(97*y/195)-3 and x>=230: return False
    return keep(x,y)
def fill(img,zone,kf=None):
    kf=kf or keep
    px=img.load(); lp=lawn.load()
    cut=set()
    for y in range(H):
        for x in range(W):
            if zone(x,y) and not kf(x,y):
                if y<150: px[x,y]=BG
                else: px[x,y]=lp[(x-60)%80,(y-282)%40]
                cut.add((x,y))
    # 잘린 가장자리 지붕·벽에 진한 선
    OUT=(43,25,20,255)
    for (x,y) in cut:
        for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)):
            n=(x+dx,y+dy)
            if n not in cut and 0<=n[0]<W and 0<=n[1]<H and kf(*n):
                px[n]=OUT
    return img
def make(left,right,dormer):
    im=src.copy()
    if not dormer: fill(im,zone_dormer,keep_d)
    if not left: fill(im,zone_left)
    if not right: fill(im,zone_right)
    return im
# 어두운 바탕은 뒤뜰 잔디 + 나무 그늘로
dark_lawn=Image.eval(lawn,lambda v:int(v*0.86))
TREE=[(58,112,52,255),(76,138,62,255),(104,166,80,255)]
OUTL=(36,40,26,255)
def backyard(im):
    # 원래 어두운 바탕 자리: 같은 잔디를 위로 갈수록 살짝 어둡게(경계 줄 없이)
    px=im.load(); lp=lawn.load()
    was=set()
    for y in range(H):
        for x in range(W):
            p=px[x,y]
            if abs(p[0]-42)<=3 and abs(p[1]-43)<=3 and abs(p[2]-44)<=3: was.add((x,y))
    for y in range(H):
        f=0.80+0.20*min(1,y/150)
        for x in range(W):
            p=px[x,y]
            if abs(p[0]-42)<=3 and abs(p[1]-43)<=3 and abs(p[2]-44)<=3:
                q=lp[(x-60)%80,(y-282)%40]
                px[x,y]=(int(q[0]*f),int(q[1]*f),int(q[2]*f),255)
    # 뒤쪽 울타리(집 뒤로 지나가게, 원래 바탕 자리에만)
    seg=src.crop((284,330,372,374)); sp=seg.load()
    top=104
    for x0 in range(-40,W,88):
        for yy in range(seg.height):
            for xx in range(seg.width):
                q=sp[xx,yy]; X,Y=x0+xx,top+yy
                if 12<=X<392 and (X,Y) in was and q[3]>0 and not (abs(q[0]-42)<=3 and abs(q[1]-43)<=3):
                    if q[1]>q[0] and q[1]>150: continue  # 잔디 픽셀은 건너뜀
                    px[X,Y]=q
    return im
def trees(im,shapes):
    d=ImageDraw.Draw(im)
    for cx,cy,r in shapes:
        d.ellipse((cx-r,cy-r*0.85,cx+r,cy+r*0.85),fill=TREE[0],outline=OUTL,width=2)
        d.ellipse((cx-r*0.8,cy-r*0.8,cx+r*0.5,cy+r*0.3),fill=TREE[1])
        d.ellipse((cx-r*0.55,cy-r*0.65,cx+r*0.05,cy-r*0.15),fill=TREE[2])
    return im
outs=[make(False,False,False),make(False,True,False),make(True,True,False),make(True,True,True)]
OUT=os.path.join(HERE,'..','..','assets','house')
for k,im in enumerate(outs):
    back=Image.new('RGBA',(W,H),(0,0,0,0))
    im=backyard(im)
    # 집 뒤 나무(집보다 뒤라 먼저 그리고 집을 위에 얹는다)
    tr=trees(Image.new('RGBA',(W,H),(0,0,0,0)),[(18,22,30),(70,12,34),(350,14,34),(392,40,30),(8,80,24),(395,110,22),(110,40,22),(300,44,20)])
    base=im.copy()
    # 나무는 어두웠던(뒤뜰) 자리에만 보이게
    m=Image.new('L',(W,H),0); mp=m.load(); sp=src.load()
    for y in range(H):
        for x in range(W):
            p=outs[k].getpixel((x,y)) if False else None
    im.save(os.path.join(OUT,f'outside_{k}.png'),optimize=True)
o=Image.new('RGBA',(1600,400))
for k in range(4): o.paste(Image.open(os.path.join(OUT,f'outside_{k}.png')),(k*400,0))
o.save('/tmp/ext/ext_all.png')
