#!/usr/bin/env python3
"""tools/l10n/en.json → lib/l10n/en.dart (영어 사전). 번역을 고친 뒤 이것을 다시 돌린다."""
import json
import os

ROOT = os.path.join(os.path.dirname(__file__), '..', '..')
en = json.load(open(os.path.join(ROOT, 'tools/l10n/en.json'), encoding='utf-8'))


def lit(s):
    return "'" + s.replace('\\', '\\\\').replace("'", "\\'").replace('\n', '\\n').replace('$', '\\$').replace('\ufeff', '\\uFEFF') + "'"


lines = ['// 자동 생성: tools/l10n/gen_dart.py (원본 tools/l10n/en.json). 손으로 고치지 말 것.', '',
         '/// 영어 사전(한국어 원문 → 영어).', 'const Map<String, String> enDict = {']
for k in sorted(en):
    lines.append(f'  {lit(k)}: {lit(en[k])},')
lines.append('};')
open(os.path.join(ROOT, 'lib/l10n/en.dart'), 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
print(len(en), '개')
