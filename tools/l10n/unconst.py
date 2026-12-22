#!/usr/bin/env python3
"""tr()로 감싼 뒤 생긴 '상수 아님' 오류를 고친다: 오류 자리를 감싸는 const를 모두 지운다.
선언(static const x = tr(...))은 final로 바꾼다. flutter analyze 결과를 표준 입력으로 받는다."""
import re
import sys
from collections import defaultdict

CODES = ('invalid_constant', 'const_with_non_constant_argument', 'non_constant_list_element',
         'non_constant_map_value', 'non_constant_map_element', 'const_initialized_with_non_constant_value',
         'const_constructor_param_type_mismatch', 'non_constant_default_value', 'invalid_constant_value',
         'const_eval_method_invocation', 'const_initialized_with_non_constant_value_from_deferred_library')
errs = defaultdict(list)
for line in sys.stdin:
    m = re.search(r'error\s*[•-]\s*(.+?)\s*[•-]\s*(\S+\.dart):(\d+):(\d+)\s*[•-]\s*(\w+)', line)
    if m and m.group(5) in CODES:
        errs[m.group(2)].append((int(m.group(3)), int(m.group(4)), m.group(5)))


def match_end(s, i):
    """s[i]가 여는 괄호일 때 닫는 괄호 다음 위치."""
    pairs = {'(': ')', '[': ']', '{': '}'}
    stack = [pairs[s[i]]]
    j = i + 1
    while j < len(s) and stack:
        c = s[j]
        if c in '\'"':
            q = c
            j += 1
            while j < len(s) and s[j] != q:
                j += 2 if s[j] == '\\' else 1
        elif c in pairs:
            stack.append(pairs[c])
        elif stack and c == stack[-1]:
            stack.pop()
        j += 1
    return j


for path, items in errs.items():
    s = open(path, encoding='utf-8').read()
    lines = s.split('\n')
    offs = [0]
    for l in lines:
        offs.append(offs[-1] + len(l) + 1)
    kill = set()
    finals = set()
    for ln, col, code in items:
        pos = offs[ln - 1] + col - 1
        for m in re.finditer(r'\bconst\b', s[:pos]):
            k = m.start()
            rest = s[m.end():]
            # 선언: const 이름 = ... / static const T 이름 = ...
            d = re.match(r'\s+(?:[\w<>?,\s]+\s+)?\w+\s*=', rest)
            nb = re.match(r'\s*(?:[\w.]+(?:<[^>]*>)?\s*)?([(\[{])', rest)
            if d and not nb:
                semi = s.find(';', m.end())
                if semi > pos:
                    finals.add(k)
                continue
            if d and nb and d.end() < nb.end():
                semi = s.find(';', m.end())
                if semi > pos:
                    finals.add(k)
                continue
            if not nb:
                continue
            br = m.end() + nb.end() - 1
            if match_end(s, br) > pos:
                kill.add(k)
    for k in sorted(kill | finals, reverse=True):
        if k in finals:
            s = s[:k] + 'final' + s[k + 5:]
        else:
            e = k + 5
            while e < len(s) and s[e] == ' ':
                e += 1
            s = s[:k] + s[e:]
    open(path, 'w', encoding='utf-8').write(s)
    print(path, len(kill), len(finals))
