"""가구 색감 맞추기(12-27). 새로 넣은 그림에 한 번만 돌린다: python3 tools/house/tone.py <이름> [<이름> ...]
새까만 테두리는 따뜻한 진갈색으로, 형광에 가까운 색은 조금 가라앉히고, 차가운 흰색·회색은 살짝 크림색으로,
너무 어두운 그림은 조금 밝힌다. 그림 모양과 도트 수는 그대로다. 여러 번 돌리면 색이 계속 옅어지니 주의."""
import colorsys, os, sys
from PIL import Image
ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'house', 'furniture')
LINE = (38, 20, 20)


def tone(im):
    im = im.convert('RGBA'); p = im.load()
    px = [(x, y) for y in range(im.height) for x in range(im.width) if p[x, y][3] > 0]
    mean = sum(max(p[q][:3]) for q in px) / max(1, len(px)) / 255
    lift = .86 if mean < .30 else .93 if mean < .38 else 1.0
    memo = {}
    for q in px:
        r, g, b, a = p[q]; k = (r, g, b)
        if k not in memo:
            if max(k) < 48:
                t = 1 - max(k) / 48 * .5
                c = [v*(1-t) + l*t for v, l in zip(k, LINE)]
            else:
                h, s, v = colorsys.rgb_to_hsv(r/255, g/255, b/255)
                if s > .72 and v > .5: s = .72 + (s-.72) * .55
                v = v ** lift
                c = [i*255 for i in colorsys.hsv_to_rgb(h, s, v)]
                if s < .22 and v > .35: w = (.22-s) / .22; c = [c[0], c[1]*(1-.018*w), c[2]*(1-.07*w)]
            memo[k] = tuple(round(i) for i in c)
        p[q] = memo[k] + (a,)
    return im


if __name__ == '__main__':
    for n in sys.argv[1:]:
        f = os.path.join(ART, n+'.png'); tone(Image.open(f)).save(f)
