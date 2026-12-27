"""집 가구 그림 크기 표. 그림을 넣거나 바꾸면 돌린다: python3 tools/house/furniture_sizes.py
-> lib/ui/widgets/house_sizes.dart"""
import glob, os
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__))
rows = []
for f in sorted(glob.glob(os.path.join(HERE, '..', '..', 'assets', 'house', 'furniture', '*.png'))):
    w, h = Image.open(f).size; rows.append(f"  '{os.path.basename(f)[:-4]}': ({w}, {h}),")
open(os.path.join(HERE, '..', '..', 'lib', 'ui', 'widgets', 'house_sizes.dart'), 'w').write(
    '// tools/house/furniture_sizes.py 가 만든 집 가구 그림 크기(도트 픽셀). 손으로 고치지 말 것.\nconst houseFurnitureSizes = <String, (int, int)>{\n' + '\n'.join(rows) + '\n};\n')
