"""assets/pets/<종>/s<단계>/<동작>_000.png… 를 세어 lib/ui/widgets/pet_rigs.dart를 만든다.
사용: python3 tools/pets/rigs.py > lib/ui/widgets/pet_rigs.dart"""
import glob
import os
import re
from collections import Counter

R = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'pets')
print('/// 종·단계별 동작과 프레임 수. tools/pets/rigs.py가 만든다(손으로 고치지 않음).')
print('const petRigs = <String, Map<String, int>>{')
for sp in sorted(os.listdir(R)):
    for d in sorted(glob.glob(os.path.join(R, sp, 's[0-9]'))):
        n = Counter(m.group(1) for f in os.listdir(d) if (m := re.match(r'(.+)_\d{3}\.png$', f)))
        if n:
            print(f"  '{sp}{d[-1]}': {{" + ', '.join(f"'{k}': {n[k]}" for k in sorted(n)) + '},')
print('};')
