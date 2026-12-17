"""창문 하나 몫 햇빛 -> assets/house/sunbeam_one.png.
앱이 걸린 창문마다 바닥 위쪽(벽지 띠 아래)에 얹는다. 그림 (30, 6) = 창문 가운데·바닥 시작."""
from PIL import Image, ImageDraw, ImageFilter
T = 32
W, H = 120, 4 * T + 12
ox, oy = 30, 6
im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
d.polygon([(ox - 22, oy), (ox + 22, oy), (ox + 62, oy + 4 * T), (ox - 4, oy + 4 * T)], fill=(255, 240, 190, 46))
im.filter(ImageFilter.GaussianBlur(3)).save('assets/house/sunbeam_one.png', optimize=True)
