"""방 테마(벽지·바닥) 그림: PixelLab create-tiles-pro 32px 타일(tools/house/theme_tiles/<테마>_tile_<n>.png)을
집 전체 크기로 깔아 assets/house/themes/<테마>.png 를 만든다. 앱은 테마를 고른 방 영역만 잘라 덮는다.
python3 tools/house/compose_themes.py (compose.py 의 ROOMS·DOORS 를 그대로 씀)"""
import os, random, json
from PIL import Image, ImageDraw
HERE=os.path.dirname(os.path.abspath(__file__))
L=json.load(open(os.path.join(HERE,'layout.json')))
T=L['tile']; WP=L['wall']; W,H=L['w']*T,L['h']*T
SRC=os.path.join(HERE,'theme_tiles'); OUT=os.path.join(HERE,'..','..','assets','house','themes')
# 바닥 타일, 벽지 타일, 맨 위 몰딩 타일, 바닥 깔기 방식
THEMES={
 'farm':   ([0,2,3,4,5,6,7,1],[8,9,10,11],12,'rand'),
 'wizard': ([0,1,6],[8,9,10],15,'rand'),
 'luxury': ([4,0,3],[10],13,'rand'),
 'beach':  ([0,1,2,3,4,5,6,7],[8,9],12,'rand'),
 'forest': ([0,1,2,3,4,5,6,7],[8,9,10,11],12,'rand'),
 'mermaid':([0,3],[8,9,10],12,'check'),
 'sky':    ([3,2],[11],13,'rand'),
 'candy':  ([0],[8,10],13,'rand'),
 'snow':   ([0,1,2,3],[4,5,6,7],8,'rand'),
 'arcade': ([0,1,2,3,4,5,6,7],[10],12,'rand'),
 'blossom':([0,1,2,3,4,5,6,7],[8,9,10,11],13,'rand'),
}
win=Image.open(os.path.join(HERE,'window.png')).convert('RGBA')
os.makedirs(OUT,exist_ok=True)
def tile(t,n): return Image.open(os.path.join(SRC,f'{t}_tile_{n}.png')).convert('RGBA')
def dark(img,x0,y0,w,rows):
    px=img.load()
    for k,a in enumerate(rows):
        for xx in range(x0,x0+w):
            p=px[xx,y0+k]; px[xx,y0+k]=(p[0]*(255-a)//255,p[1]*(255-a)//255,p[2]*(255-a)//255,255)
for th,(fl,wl,trim,mode) in THEMES.items():
    rnd=random.Random(11)
    F=[tile(th,n) for n in fl]; Wt=[tile(th,n) for n in wl]; Tr=tile(th,trim)
    img=Image.new('RGBA',(W,H),(0,0,0,0))
    def floor(x0,y0,w,h):
        for ty in range(h):
            for tx in range(w):
                im=F[(tx+ty)%2] if mode=='check' else (F[0] if rnd.random()<0.7 else rnd.choice(F[1:] or F))
                img.alpha_composite(im,((x0+tx)*T,(y0+ty)*T))
    for r in L['rooms']:
        if r.get('kind') in ('yard','green'): continue
        x,y,w,h=r['x'],r['y'],r['w'],r['h']
        for tx in range(w):
            img.alpha_composite(Tr,((x+tx)*T,y*T))
            for k in range(1,WP):
                if th=='beach' and k==1:
                    # 위 칸은 벽지 윗부분 색만(징두리 널은 아래 칸에만).
                    top=Wt[0].crop((0,0,T,8)).resize((T,T),Image.NEAREST); img.alpha_composite(top,((x+tx)*T,(y+k)*T))
                else:
                    img.alpha_composite(rnd.choice(Wt) if len(Wt)>1 and tx%3==0 else Wt[0],((x+tx)*T,(y+k)*T))
        floor(x,y+WP,w,h-WP)
        dark(img,x*T,(y+WP)*T,w*T,(70,60,45,30,18))
        n=(1 if w<10 else 2) if r.get('window') else 0
        for i in range(n):
            wx=w//2 if n==1 else (w//4 if i==0 else w-w//4-1)
            img.alpha_composite(win,(x*T+wx*T-win.width//2+T//2,y*T+22))
    for dd in L['doors']:
        if 7 in (dd['a'],dd['b']) or 3 in (dd['a'],dd['b']): continue
        floor(dd['x'],dd['y'],dd['w'],dd['h'])
    img.save(os.path.join(OUT,f'{th}.png'),optimize=True)
    print(th,os.path.getsize(os.path.join(OUT,f'{th}.png'))//1024,'KB')

# 상점 카드 그림: 침실 벽지+바닥 일부(6×4칸).
r=[x for x in L['rooms'] if x['id']==6][0]
box=(r['x']*T+2*T,r['y']*T,(r['x']+8)*T,(r['y']+4)*T)
for th in ['basic',*THEMES]:
    src=os.path.join(HERE,'..','..','assets','house','house.png') if th=='basic' else os.path.join(OUT,f'{th}.png')
    Image.open(src).convert('RGBA').crop(box).save(os.path.join(OUT,f'{th}_thumb.png'))
