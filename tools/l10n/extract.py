#!/usr/bin/env python3
"""번역할 한국어 원문을 모은다 → tools/l10n/keys.json (원문 → 처음 나온 파일:줄).

- tr('…') 안의 글자(모든 lib/ 파일)
- 데이터 파일(가구·종·방·벽 장식·간식·분류·기분·소리·글귀)의 한글 문자열
- 벽지·바닥 세트 이름('<테마> 벽지'·'<테마> 바닥')
쓰는 법: python3 tools/l10n/extract.py [--missing]  (--missing: en.json에 없는 것만 출력)
"""
import json
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(__file__), '..', '..')
HANGUL = re.compile(r'[\uac00-\ud7a3]')
DATA = ['lib/domain/furniture.dart', 'lib/domain/species.dart', 'lib/domain/house.dart', 'lib/domain/wall.dart',
        'lib/domain/snacks.dart', 'lib/domain/models.dart', 'lib/domain/mood.dart', 'lib/ui/music.dart',
        'lib/domain/fortunes.dart', 'lib/ui/screens/decorate_screen.dart']
LIT = re.compile(r"'((?:[^'\\\n]|\\.)*)'")


def unescape(s):
    s = re.sub(r'\\u([0-9A-Fa-f]{4})', lambda m: chr(int(m.group(1), 16)), s)
    return re.sub(r'\\(.)', lambda m: {'n': '\n', 't': '\t'}.get(m.group(1), m.group(1)), s)


def strip_comments(src):
    return re.sub(r'(?m)^\s*//.*$', '', src)


keys = {}


def add(k, where):
    if HANGUL.search(k) and k not in keys:
        keys[k] = where


for dp, _, fs in os.walk(os.path.join(ROOT, 'lib')):
    for f in fs:
        if not f.endswith('.dart'):
            continue
        p = os.path.join(dp, f)
        rel = os.path.relpath(p, ROOT)
        if rel == 'lib/l10n/tr.dart' or rel.startswith('lib/l10n/en'):
            continue
        src = open(p, encoding='utf-8').read()
        for m in re.finditer(r"\btr\(\s*'((?:[^'\\\n]|\\.)*)'", src):
            add(unescape(m.group(1)), f'{rel}:{src[:m.start()].count(chr(10)) + 1}')
        if rel in DATA:
            body = strip_comments(src)
            # 할 일 이름 낱말표(가구 고르기용)는 번역하지 않는다.
            body = re.sub(r'const houseTitleWords = .*?\n};', '', body, flags=re.S)
            for m in LIT.finditer(body):
                s = unescape(m.group(1))
                if '$' in s:
                    continue
                add(s, f'{rel}:{body[:m.start()].count(chr(10)) + 1}')

# 벽지·바닥 세트 이름
src = open(os.path.join(ROOT, 'lib/domain/furniture.dart'), encoding='utf-8').read()
for m in re.finditer(r"RoomTheme\(id: '(\w+)', name: '([^']+)'", src):
    if m.group(1) != 'basic':
        add(m.group(2) + ' 벽지', 'furniture.dart:skin')
        add(m.group(2) + ' 바닥', 'furniture.dart:skin')

out = os.path.join(ROOT, 'tools/l10n/keys.json')
json.dump(keys, open(out, 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
en_p = os.path.join(ROOT, 'tools/l10n/en.json')
en = json.load(open(en_p, encoding='utf-8')) if os.path.exists(en_p) else {}
missing = [k for k in keys if k not in en]
print(f'원문 {len(keys)}개, 영어 없음 {len(missing)}개', file=sys.stderr)
if '--missing' in sys.argv:
    for k in missing:
        print(json.dumps(k, ensure_ascii=False), '#', keys[k])
