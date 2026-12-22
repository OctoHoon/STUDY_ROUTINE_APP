#!/usr/bin/env python3
"""한글이 든 Dart 문자열을 tr('...')로 감싼다(12-22 번역 구조 옮기기용, 한 번 쓰고 손으로 다듬는다).

- 주석, raw 문자열, 이미 tr( 안인 것, Key(·ValueKey( 안의 것은 건드리지 않는다.
- 끼워 넣은 값($x, ${...})은 {p0}, {p1}…로 바꾸고 tr의 두 번째 인자로 넘긴다.
  ${eunNeun(x)}·${iGa(x)}·${eulReul(x)}·${euro(x)}는 {p0|은} 꼴로 조사를 옮긴다.
- 쓰는 법: wrap_tr.py 파일...  (파일을 그 자리에서 고친다)
"""
import re
import sys

HANGUL = re.compile(r'[\uac00-\ud7a3]')
JOSA = {'eunNeun': '은', 'iGa': '이', 'eulReul': '을', 'euro': '로', '_ga': '이', '_wa': '과'}
SKIP_BEFORE = re.compile(r'(?:\btr|\bKey|\bValueKey|\bjosa|\bRegExp)\(\s*$')


def scan_string(src, i):
    """src[i]가 따옴표일 때 문자열 끝(닫는 따옴표 다음)과 조각 목록을 돌려준다.
    조각: ('text', s) 또는 ('expr', s)."""
    q = src[i]
    triple = src[i:i + 3] == q * 3
    end_q = q * 3 if triple else q
    j = i + (3 if triple else 1)
    parts = []
    buf = ''
    while j < len(src):
        if src.startswith(end_q, j):
            parts.append(('text', buf))
            return j + len(end_q), parts, triple
        c = src[j]
        if c == '\\':
            buf += src[j:j + 2]
            j += 2
            continue
        if c == '$':
            if src[j + 1] == '{':
                depth = 1
                k = j + 2
                while depth:
                    ch = src[k]
                    if ch in '\'"':
                        k, _, _ = scan_string(src, k)
                        continue
                    if ch == '{':
                        depth += 1
                    elif ch == '}':
                        depth -= 1
                    k += 1
                parts.append(('text', buf))
                buf = ''
                parts.append(('expr', src[j + 2:k - 1]))
                j = k
                continue
            m = re.match(r'\$([A-Za-z_][A-Za-z0-9_]*)', src[j:])
            if m:
                parts.append(('text', buf))
                buf = ''
                parts.append(('expr', m.group(1)))
                j += len(m.group(0))
                continue
        buf += c
        j += 1
    raise ValueError('끝나지 않은 문자열')


def transform(src):
    out = []
    i = 0
    n = len(src)
    while i < n:
        c = src[i]
        if src.startswith('//', i):
            k = src.find('\n', i)
            k = n if k < 0 else k
            out.append(src[i:k])
            i = k
            continue
        if src.startswith('/*', i):
            k = src.find('*/', i) + 2
            out.append(src[i:k])
            i = k
            continue
        if c == 'r' and i + 1 < n and src[i + 1] in '\'"' and not (src[i - 1].isalnum() or src[i - 1] == '_'):
            k, _, _ = scan_string(src, i + 1)
            out.append(src[i:k])
            i = k
            continue
        if c in '\'"':
            k, parts, triple = scan_string(src, i)
            lit = src[i:k]
            before = ''.join(out)[-40:]
            line_start = ''.join(out).rfind('\n')
            line = ''.join(out)[line_start + 1:]
            if (not HANGUL.search(lit)) or triple or SKIP_BEFORE.search(before) or line.lstrip().startswith(('import', 'export', 'part')):
                # 안쪽 ${...}에 든 한글 문자열도 처리한다.
                if HANGUL.search(lit) and not triple and not SKIP_BEFORE.search(before):
                    pass
                out.append(lit)
                i = k
                continue
            q = c
            tmpl = ''
            args = []
            for kind, s in parts:
                if kind == 'text':
                    tmpl += s
                else:
                    expr = transform(s)
                    m = re.fullmatch(r'\s*(eunNeun|iGa|eulReul|euro|_ga|_wa)\((.*)\)\s*', expr, re.S)
                    name = f'p{len(args)}'
                    if m:
                        tmpl += '{' + name + '|' + JOSA[m.group(1)] + '}'
                        args.append((name, m.group(2)))
                    else:
                        tmpl += '{' + name + '}'
                        args.append((name, expr))
            if args:
                a = ', '.join(f"'{k}': {v}" for k, v in args)
                out.append(f'tr({q}{tmpl}{q}, {{{a}}})')
            else:
                out.append(f'tr({q}{tmpl}{q})')
            i = k
            continue
        out.append(c)
        i += 1
    return ''.join(out)


if __name__ == '__main__':
    for p in sys.argv[1:]:
        s = open(p, encoding='utf-8').read()
        t = transform(s)
        if t != s:
            if "l10n/tr.dart'" not in t:
                # 첫 import 앞에 넣는다(상대 경로는 lib 기준으로 계산).
                depth = p.split('lib/', 1)[1].count('/')
                imp = "import '" + '../' * depth + "l10n/tr.dart';\n"
                m = re.search(r'^import ', t, re.M)
                t = t[:m.start()] + imp + t[m.start():] if m else imp + t
            open(p, 'w', encoding='utf-8').write(t)
            print('고침', p)
