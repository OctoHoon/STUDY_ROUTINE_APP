"""엎드려 자는 그림 한 장으로 잠 동작 두 장(sleep_000 = 들숨, sleep_001 = 날숨)을 만든다(12-27).
python3 tools/pets/sleep_breath.py <종> <단계> <그림.png> [flip] [0.75]
그림은 머리가 왼쪽이어야 한다(오른쪽이면 flip). 96칸 상자 가운데, 바닥은 88줄에 맞춘다.
숫자는 날숨에서 뺄 줄의 높이(0 위 ~ 1 아래, 얼굴을 피해 고른다). 둥근 아기들처럼 몸이 따로 없는 애는
억지로 엎드리게 하지 말고 눈 감은 원래 모습을 그대로 쓴다(토끼 2·3단계, 트리 2단계, 12-27 사용자).
날숨은 몸 가운데 한 줄을 빼 위쪽이 1칸 내려앉은 모습이다. 옛 잠 그림은 지우고 pet_rigs.dart 의 수도 고친다."""
import glob, os, re, sys
from PIL import Image
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')


def solid(im):
    """반투명한 점과 바닥 그림자를 지운다(앱이 그림자를 따로 그린다)."""
    p = im.load()
    for y in range(im.height):
        for x in range(im.width):
            p[x, y] = p[x, y][:3] + (255,) if p[x, y][3] > 127 else (0, 0, 0, 0)
    return im


def lift(im):
    """몸(가장 큰 덩어리)보다 아래로 떨어진 소품 조각을 지운다. 남겨 두면 몸이 그만큼 떠 보인다."""
    p = im.load(); seen, parts = set(), []
    for y in range(im.height):
        for x in range(im.width):
            if (x, y) in seen or not p[x, y][3]: continue
            q, g = [(x, y)], []; seen.add((x, y))
            while q:
                a, b = q.pop(); g.append((a, b))
                for n in [(a+i, b+j) for i in (-1, 0, 1) for j in (-1, 0, 1)]:
                    if 0 <= n[0] < im.width and 0 <= n[1] < im.height and n not in seen and p[n][3]: seen.add(n); q.append(n)
            parts.append(g)
    low = max(y for _, y in max(parts, key=len))
    for g in parts:
        if max(y for _, y in g) > low:
            for c in g: p[c] = (0, 0, 0, 0)
    return im


def make(kind, stage, src, flip=False, at=.55):
    a = lift(solid(Image.open(src).convert('RGBA')))
    if flip: a = a.transpose(Image.FLIP_LEFT_RIGHT)
    a = a.crop(a.getbbox())
    assert a.width <= 96 and a.height <= 88, (kind, stage, a.size)
    x, y = (96-a.width)//2, 88-a.height
    cut = round(a.height * at)
    d = os.path.join(ROOT, 'assets', 'pets', kind, f's{stage}')
    for f in glob.glob(os.path.join(d, 'sleep_*.png')): os.remove(f)
    one = Image.new('RGBA', (96, 96)); one.paste(a, (x, y)); one.save(os.path.join(d, 'sleep_000.png'))
    two = Image.new('RGBA', (96, 96)); two.paste(a.crop((0, cut+1, a.width, a.height)), (x, y+cut+1)); two.paste(a.crop((0, 0, a.width, cut)), (x, y+1))
    two.save(os.path.join(d, 'sleep_001.png'))
    f = os.path.join(ROOT, 'lib', 'ui', 'widgets', 'pet_rigs.dart'); s = open(f).read()
    s, n = re.subn(rf"('{kind}{stage}': {{[^}}]*'sleep': )\d+", r'\g<1>2', s); assert n == 1, (kind, stage)
    open(f, 'w').write(s)


def quiet_row(a):
    """빼도 가장 티가 안 나는 줄: 바로 아래 줄과 가장 비슷한 줄(몸 높이의 45~85% 사이)."""
    x0, y0, x1, y1 = a.getbbox(); p = a.load(); h = y1-y0
    def diff(y): return sum(abs(p[x, y][c]*p[x, y][3] - p[x, y+1][c]*p[x, y+1][3]) for x in range(x0, x1) for c in range(3))
    return min(range(y0 + round(h*.45), y0 + round(h*.85)), key=diff)


def make_vertical(kind, stage, a):
    """세로 침대에서만 쓰는 잠 그림(sleepv, 12-27 사용자가 고른 43가지). a = 96칸 상자 그림 그대로."""
    d = os.path.join(ROOT, 'assets', 'pets', kind, f's{stage}'); cut = quiet_row(a)
    a.save(os.path.join(d, 'sleepv_000.png'))
    two = Image.new('RGBA', a.size); two.paste(a.crop((0, cut+1, 96, 96)), (0, cut+1)); two.paste(a.crop((0, 0, 96, cut)), (0, 1))
    two.save(os.path.join(d, 'sleepv_001.png'))
    f = os.path.join(ROOT, 'lib', 'ui', 'widgets', 'pet_rigs.dart'); s = open(f).read()
    if re.search(rf"'{kind}{stage}': {{[^}}]*'sleepv'", s): return
    s, n = re.subn(rf"('{kind}{stage}': {{[^}}]*'sleep': \d+)", r"\g<1>, 'sleepv': 2", s); assert n == 1, (kind, stage)
    open(f, 'w').write(s)


if __name__ == '__main__': make(sys.argv[1], int(sys.argv[2]), sys.argv[3], 'flip' in sys.argv[4:],
                                float(next((v for v in sys.argv[4:] if v != 'flip'), .55)))
