"""하루새싹 배경음·효과음 합성기 (외부 음원 없이 numpy로 직접 만든다).
사용: python3 tools/audio/make_audio.py  → assets/music/*.m4a, assets/sfx/*.wav
"""
import numpy as np, subprocess, wave, os, sys
SR = 44100
ROOT = os.path.join(os.path.dirname(__file__), '..', '..')
rng = np.random.default_rng(7)

def hz(n):  # 'C4' 형식 → 주파수
    names = {'C':0,'C#':1,'Db':1,'D':2,'D#':3,'Eb':3,'E':4,'F':5,'F#':6,'Gb':6,'G':7,'G#':8,'Ab':8,'A':9,'A#':10,'Bb':10,'B':11}
    k, o = n[:-1], int(n[-1])
    return 440 * 2 ** ((names[k] + 12 * (o + 1) - 69) / 12)

def env(n, a=0.005, d=0.1, s=0.6, r=0.1, hold=None):
    t = np.arange(n) / SR
    hold = hold if hold is not None else n / SR
    e = np.where(t < a, t / a, s + (1 - s) * np.exp(-(t - a) / max(d, 1e-4)))
    rel = np.clip((t - hold) / r, 0, 1)
    return e * (1 - rel)

def osc(kind, f, n, duty=0.25, vib=0.0):
    t = np.arange(n) / SR
    ph = 2 * np.pi * f * t + (vib * np.sin(2 * np.pi * 5.2 * t) if vib else 0)
    if kind == 'sine': return np.sin(ph)
    if kind == 'tri': return 2 / np.pi * np.arcsin(np.sin(ph))
    if kind == 'square':
        x = (ph / (2 * np.pi)) % 1
        return np.where(x < duty, 1.0, -1.0)
    if kind == 'bell':
        return (np.sin(ph) + 0.35 * np.sin(2 * ph) * np.exp(-t * 6) + 0.18 * np.sin(3.01 * ph) * np.exp(-t * 9))
    raise ValueError(kind)

def lowpass(x, cut):
    a = np.exp(-2 * np.pi * cut / SR)
    y = np.empty_like(x); acc = 0.0
    for i in range(len(x)):  # 짧은 소리용(배경음은 lp_fast 사용)
        acc = (1 - a) * x[i] + a * acc; y[i] = acc
    return y

def lp_fast(x, cut, passes=1):
    # 이동 평균 여러 번 = 부드러운 저역 통과
    w = max(1, int(SR / cut / 2))
    k = np.ones(w) / w
    for _ in range(passes): x = np.convolve(x, k, mode='same')
    return x

def place(buf, sig, at):
    i = int(at * SR)
    if i >= len(buf): return
    m = min(len(sig), len(buf) - i)
    buf[i:i + m] += sig[:m]

def note(kind, n, dur, vol, **kw):
    if n is None: return np.zeros(1)
    f = hz(n); L = int((dur + kw.get('r', 0.1)) * SR)
    e = env(L, a=kw.get('a', 0.005), d=kw.get('d', 0.15), s=kw.get('s', 0.5), r=kw.get('r', 0.1), hold=dur)
    return vol * e * osc(kind, f, L, duty=kw.get('duty', 0.25), vib=kw.get('vib', 0))

def finish_loop(buf, L):
    # 끝을 넘친 꼬리를 앞에 겹쳐 이음매 없이 반복되게 한다.
    out = buf[:L].copy(); tail = buf[L:]
    out[:len(tail)] += tail
    return out

def norm(x, peak=0.7):
    return x / (np.max(np.abs(x)) + 1e-9) * peak

def write_m4a(name, x):
    os.makedirs(os.path.join(ROOT, 'assets/music'), exist_ok=True)
    raw = f'/tmp/{name}.wav'; write_wav(raw, x)
    out = os.path.join(ROOT, f'assets/music/{name}.m4a')
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', raw, '-c:a', 'aac', '-b:a', '96k', out], check=True)
    print('music', out, f'{len(x)/SR:.1f}s')

def write_wav(path, x):
    x = np.clip(x, -1, 1)
    with wave.open(path, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())

# ---------------- 낮: 포근한 도트풍 (F장조, 92BPM) ----------------
def day_track():
    bpm = 92; b = 60 / bpm; bar = 4 * b
    prog = [('F3', ['F4','A4','C5','E5']), ('D3', ['D4','F4','A4','C5']), ('Bb2', ['Bb3','D4','F4','A4']), ('C3', ['C4','E4','G4','Bb4'])] * 4
    # 8분음표 8칸, '-' = 앞 음 이어서, None = 쉼
    mel = [
        ['A5','-','G5','F5','-','-','C5','-'], ['D5','-','F5','-','A5','-','G5','-'],
        ['F5','-','-','D5','-','C5','D5','-'], ['E5','-','-','-','G5','-','-','-'],
        ['A5','-','C6','-','A5','G5','F5','-'], ['F5','-','A5','-','G5','-','F5','D5'],
        ['D5','-','F5','-','-','A5','G5','F5'], ['G5','-','-','-',None,None,'C5','-'],
        ['F5','-','E5','F5','-','A5','-','-'], ['D5','-','C5','D5','-','F5','-','-'],
        ['Bb4','-','D5','F5','-','D5','C5','-'], ['C5','-','E5','-','G5','-','Bb5','-'],
        ['A5','-','-','G5','F5','-','C5','-'], ['D5','-','F5','A5','-','G5','F5','-'],
        ['D5','-','C5','-','Bb4','-','D5','-'], ['F5','-','-','-','-','-',None,None],
    ]
    L = int(len(prog) * bar * SR); buf = np.zeros(L + SR * 2)
    for i, (root, ch) in enumerate(prog):
        t0 = i * bar
        for beat in range(4):  # 베이스: 1·3박 근음, 2·4박 5도
            n = root if beat % 2 == 0 else ch[2][:-1] + str(int(ch[2][-1]) - 1)
            place(buf, note('tri', n, b * 0.8, 0.30, d=0.25, s=0.4), t0 + beat * b)
        for k in range(8):  # 아르페지오(작은 사각파)
            n = ch[[0, 1, 2, 3, 2, 1, 2, 1][k]]
            place(buf, note('square', n, b * 0.35, 0.045, d=0.08, s=0.15, duty=0.25), t0 + k * b / 2)
        for k in range(8):  # 살짝 흔들리는 셰이커
            if k % 2 == 1:
                nz = rng.standard_normal(int(0.04 * SR)) * env(int(0.04 * SR), a=0.001, d=0.012, s=0, r=0.02)
                place(buf, 0.025 * np.diff(nz, prepend=0), t0 + k * b / 2)
        seq = mel[i % 16]
        k = 0
        while k < 8:
            n = seq[k]
            if n in (None, '-'): k += 1; continue
            ln = 1
            while k + ln < 8 and seq[k + ln] == '-': ln += 1
            place(buf, note('tri', n, ln * b / 2 * 0.92, 0.17, a=0.01, d=0.3, s=0.55, r=0.12, vib=0.25) +
                  0, t0 + k * b / 2)
            place(buf, note('square', n, ln * b / 2 * 0.9, 0.035, d=0.2, s=0.3, duty=0.125), t0 + k * b / 2)
            k += ln
    x = finish_loop(buf, L)
    x = 0.75 * lp_fast(x, 5000) + 0.25 * x
    write_m4a('day', norm(x, 0.6))

# ---------------- 밤: 오르골 자장가 (C장조, 66BPM, 3/4) ----------------
def night_track():
    bpm = 66; b = 60 / bpm; bar = 3 * b
    prog = [('C3', ['C4','E4','G4']), ('A2', ['A3','C4','E4']), ('F2', ['F3','A3','C4']), ('G2', ['G3','B3','D4'])] * 4
    mel = [['E5','G5','E5'], ['C5','-','E5'], ['F5','A5','F5'], ['D5','-','-'],
           ['E5','G5','C6'], ['B5','A5','G5'], ['A5','F5','D5'], ['G5','-','-'],
           ['C6','B5','A5'], ['G5','-','E5'], ['F5','E5','D5'], ['E5','-','D5'],
           ['C5','E5','G5'], ['A5','G5','E5'], ['D5','E5','D5'], ['C5','-','-']]
    L = int(len(prog) * bar * SR); buf = np.zeros(L + SR * 3)
    for i, (root, ch) in enumerate(prog):
        t0 = i * bar
        place(buf, note('sine', root, bar * 0.95, 0.20, a=0.05, d=1.0, s=0.5, r=0.4), t0)
        for k in range(6):
            n = ch[[0, 1, 2, 1, 2, 1][k]]
            place(buf, note('bell', n, b * 0.4, 0.06, d=0.25, s=0.05, r=0.3), t0 + k * b / 2)
        seq = mel[i % 16]
        for k, n in enumerate(seq):
            if n in (None, '-'): continue
            ln = 1
            while k + ln < 3 and seq[k + ln] == '-': ln += 1
            place(buf, note('bell', n, ln * b * 0.9, 0.22, d=0.6, s=0.08, r=0.6), t0 + k * b)
    x = finish_loop(buf, L)
    # 잔향 비슷하게: 지연음 몇 개
    y = x.copy()
    for dl, g in [(0.11, 0.25), (0.23, 0.15), (0.37, 0.08)]:
        y += g * np.roll(x, int(dl * SR))
    write_m4a('night', norm(lp_fast(y, 6000), 0.5))

# ---------------- 기록 중: 빗소리 + 아주 느린 화음 ----------------
def focus_track():
    dur = 64; L = dur * SR
    white = rng.standard_normal(L + SR * 4)
    brown = np.cumsum(white) ; brown -= lp_fast(brown, 2, 1); brown = norm(brown, 1)
    rain = 0.55 * lp_fast(white, 2500, 2) + 0.35 * brown
    # 빗방울 톡톡
    for _ in range(dur * 9):
        at = rng.uniform(0, dur + 3); n = int(0.03 * SR)
        drop = rng.standard_normal(n) * np.exp(-np.arange(n) / SR * 140)
        place(rain, 0.5 * lp_fast(drop, rng.uniform(1500, 4000)), at)
    pad = np.zeros(L + SR * 4)
    chords = [['F3','A3','C4','E4'], ['D3','F3','A3','C4'], ['Bb2','D3','F3','A3'], ['C3','E3','G3','Bb3']]
    seg = dur / 4
    for i, ch in enumerate(chords):
        for n in ch:
            s = note('sine', n, seg, 0.08, a=3.0, d=10, s=1.0, r=3.0)
            place(pad, s, i * seg)
    x = norm(rain, 0.35) + pad
    x = finish_loop(x, L)
    write_m4a('focus', norm(x, 0.45))

# ---------------- 효과음 ----------------
def sfx(name, x):
    p = os.path.join(ROOT, f'assets/sfx/{name}.wav'); write_wav(p, norm(x, 0.8)); print('sfx', p)

def sweep(f0, f1, dur, kind='sine', vol=1.0, curve='exp'):
    n = int(dur * SR); t = np.arange(n) / SR
    f = f0 * (f1 / f0) ** (t / dur) if curve == 'exp' else f0 + (f1 - f0) * t / dur
    ph = 2 * np.pi * np.cumsum(f) / SR
    w = np.sin(ph) if kind == 'sine' else (2 / np.pi * np.arcsin(np.sin(ph)) if kind == 'tri' else np.sign(np.sin(ph)) * 0.5)
    return vol * w

def make_sfx():
    # 찌르기: 통통 튀는 "뽁"
    x = sweep(900, 380, 0.12, 'tri') * env(int(0.12 * SR), a=0.002, d=0.05, s=0.2, r=0.03)
    sfx('poke', x)
    # 삐짐: "흥" 내려가는 두 음
    a = note('square', 'E5', 0.09, 1, d=0.05, s=0.5, duty=0.5); b2 = note('square', 'B4', 0.18, 1, d=0.1, s=0.4, duty=0.5)
    x = np.zeros(int(0.4 * SR)); place(x, a, 0); place(x, b2 * np.linspace(1, 0.6, len(b2)), 0.1)
    sfx('sulk', lowpass(x, 2500))
    # 들기: 위로 휘익
    n = int(0.22 * SR); x = sweep(300, 1400, 0.22, 'sine') * env(n, a=0.02, d=0.2, s=0.4, r=0.05)
    sfx('lift', x)
    # 떨어짐: 쿵 + 작은 튕김
    n = int(0.3 * SR); x = np.zeros(n)
    place(x, sweep(180, 60, 0.15, 'sine') * env(int(0.15 * SR), a=0.001, d=0.06, s=0, r=0.05), 0)
    place(x, 0.4 * sweep(500, 300, 0.06, 'tri') * env(int(0.06 * SR), a=0.001, d=0.03, s=0, r=0.02), 0.16)
    sfx('drop', x)
    # 먹기: 냠냠냠
    x = np.zeros(int(0.55 * SR))
    for k in range(3):
        nz = rng.standard_normal(int(0.07 * SR)) * env(int(0.07 * SR), a=0.003, d=0.03, s=0, r=0.03)
        place(x, 0.6 * lowpass(nz, 1800) + 0.4 * sweep(420 - k * 30, 300, 0.07, 'tri') * env(int(0.07 * SR), a=0.003, d=0.04, s=0, r=0.02), k * 0.16)
    sfx('eat', x)
    # 목표 달성: 짧은 팡파르
    x = np.zeros(int(1.0 * SR))
    for k, n in enumerate(['C5', 'E5', 'G5']):
        place(x, note('square', n, 0.09, 0.6, d=0.08, s=0.4, duty=0.25) + note('tri', n, 0.09, 0.6), k * 0.1)
    place(x, note('square', 'C6', 0.4, 0.6, d=0.3, s=0.4, duty=0.25) + note('tri', 'C6', 0.4, 0.7, vib=0.3), 0.3)
    place(x, note('tri', 'G5', 0.4, 0.4), 0.3); place(x, note('tri', 'E5', 0.4, 0.3), 0.3)
    sfx('goal', x)
    # 알 깨기: 빠직빠직 + 반짝
    x = np.zeros(int(0.9 * SR))
    for k, at in enumerate([0, 0.14, 0.24]):
        nz = rng.standard_normal(int(0.05 * SR)) * env(int(0.05 * SR), a=0.001, d=0.012, s=0, r=0.02)
        place(x, np.diff(nz, prepend=0) * 0.8, at)
    for k, n in enumerate(['G5', 'C6', 'E6', 'G6']):
        place(x, note('bell', n, 0.15, 0.35, d=0.2, s=0.1, r=0.2), 0.38 + k * 0.07)
    sfx('hatch', x)

if __name__ == '__main__':
    which = sys.argv[1:] or ['day', 'night', 'focus', 'sfx']
    if 'day' in which: day_track()
    if 'night' in which: night_track()
    if 'focus' in which: focus_track()
    if 'sfx' in which: make_sfx()
