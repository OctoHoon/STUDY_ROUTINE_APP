"""집 그림 바깥으로 이어 깔 풀밭 무늬: python3 tools/house/grass_tile.py -> assets/house/grass.png
house_0.png 의 빈 풀밭 한 조각(8×8칸)을 좌우·위아래로 뒤집어 붙여, 되풀이해도 이음매가 안 보이는 16×16칸 그림."""
import os
from PIL import Image, ImageOps
A = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'house')
T, N = 32, 8
im = Image.open(os.path.join(A, 'house_0.png')).convert('RGB')
p = im.crop((33*T, 20*T, (33+N)*T, (20+N)*T))
out = Image.new('RGB', (2*N*T, 2*N*T))
out.paste(p, (0, 0)); out.paste(ImageOps.mirror(p), (N*T, 0))
out.paste(ImageOps.flip(p), (0, N*T)); out.paste(ImageOps.flip(ImageOps.mirror(p)), (N*T, N*T))
out.quantize(64, dither=Image.Dither.NONE).save(os.path.join(A, 'grass.png'), optimize=True)
