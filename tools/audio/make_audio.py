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
    # 12-15: 아이폰 웹은 재생 볼륨 조절이 안 돼서 파일 자체를 작게 만든다(앱은 볼륨 0.8로 재생).
    raw = f'/tmp/{name}.wav'; write_wav(raw, x * 0.4)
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
# 12-29: 손짓 소리(들기·찌르기·삐짐)가 진화·환호보다 훨씬 커서 낮추고, 끝을 짧게 줄여 '틱' 소리를 없앴다.
PEAK = {'lift': 0.4, 'poke': 0.48, 'sulk': 0.48}

def sfx(name, x):
    k = int(0.012 * SR); x = x.copy(); x[-k:] *= np.linspace(1, 0, k)
    p = os.path.join(ROOT, f'assets/sfx/{name}.wav'); write_wav(p, norm(x, PEAK.get(name, 0.8))); print('sfx', p)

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

def chime(n, dur, vol):
    # 학교 종(실로폰·차임) 울림: 기본음 + 빨리 사라지는 배음들
    f = hz(n); L = int(dur * SR); t = np.arange(L) / SR
    x = (np.sin(2*np.pi*f*t) * np.exp(-t*1.6)
         + 0.45*np.sin(2*np.pi*2.0*f*t) * np.exp(-t*3.5)
         + 0.22*np.sin(2*np.pi*3.0*f*t) * np.exp(-t*6)
         + 0.12*np.sin(2*np.pi*4.16*f*t) * np.exp(-t*10))
    att = np.minimum(1, t / 0.004)
    return vol * att * x

def make_bell():
    # 학교 종 딩동댕동(웨스트민스터 차임, 오래된 공용 선율) 네 소절을 천천히.
    # 시작 = 앞 두 소절, 다 채움(하교 종) = 네 소절 전체.
    p1 = ['E5', 'C5', 'D5', 'G4']; p2 = ['G4', 'D5', 'E5', 'C5']
    p3 = ['E5', 'D5', 'C5', 'G4']; p4 = ['G4', 'D5', 'E5', 'C5']
    gap = 0.62; bar_rest = 0.5
    def play(phrases):
        total = sum(len(ph) * gap + bar_rest for ph in phrases) + 3.5
        x = np.zeros(int(total * SR)); t = 0.0
        for pi, ph in enumerate(phrases):
            for k, n in enumerate(ph):
                last = k == len(ph) - 1
                place(x, chime(n, 3.4 if last else 2.2, 0.55), t)
                t += gap
            t += bar_rest
        x = lp_fast(x, 7000)
        fade = int(0.6 * SR); x[-fade:] *= np.linspace(1, 0, fade)
        return x
    sfx('bellStart', play([p1, p2]))
    sfx('bellDone', play([p1, p2, p3, p4]))

def make_rise():
    # 진화 직전 3.6초: 빨라지는 반짝 아르페지오 + 올라가는 울림
    dur = 3.6; x = np.zeros(int((dur + 0.5) * SR))
    notes = ['C5','E5','G5','C6','E6','G6']
    t = 0.0; k = 0
    while t < dur:
        gap = 0.28 * (1 - t / dur) + 0.045
        n = notes[k % len(notes)]
        oct_up = 1 if t > dur * 0.6 else 0
        nn = n[:-1] + str(int(n[-1]) + oct_up)
        place(x, note('bell', nn, 0.08, 0.25 + 0.25 * t / dur, d=0.12, s=0.05, r=0.15), t)
        t += gap; k += 1
    n = int(dur * SR)
    place(x, 0.18 * sweep(200, 900, dur, 'tri') * np.linspace(0.2, 1, n), 0)
    sfx('rise', x)


# ================= v2 곡 (12-15 사용자: 1차 곡이 별로 → 로파이·활동별로 다시) =================
def reverb(x, secs=1.6, wet=0.25, seed=1):
    r = np.random.default_rng(seed)
    n = int(secs * SR)
    ir = r.standard_normal(n) * np.exp(-np.arange(n) / SR * (6.9 / secs))
    ir = lp_fast(ir, 4000)
    ir /= np.sqrt(np.sum(ir ** 2))
    L = len(x) + n
    N = 1 << (L - 1).bit_length()
    y = np.fft.irfft(np.fft.rfft(x, N) * np.fft.rfft(ir, N), N)[:len(x)]
    return x + wet * y

def epiano(n, dur, vol, a=0.004, d=0.9, s=0.25, r=0.35, trem=4.5):
    """부드러운 전자 피아노: 사인 + 잘 사라지는 배음 + 살짝 떨림."""
    f = hz(n); L = int((dur + r) * SR); t = np.arange(L) / SR
    e = env(L, a=a, d=d, s=s, r=r, hold=dur)
    w = (np.sin(2 * np.pi * f * t)
         + 0.45 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t * 5)
         + 0.12 * np.sin(2 * np.pi * 3 * f * t) * np.exp(-t * 9)
         + 0.05 * np.sin(2 * np.pi * 7.0 * f * t) * np.exp(-t * 30))
    return vol * e * w * (1 + 0.08 * np.sin(2 * np.pi * trem * t))

def kick(vol=1.0):
    n = int(0.25 * SR); t = np.arange(n) / SR
    f = 50 + 90 * np.exp(-t * 35)
    return vol * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 14)

def snare(vol=1.0, soft=False):
    n = int(0.18 * SR); t = np.arange(n) / SR
    nz = rng.standard_normal(n)
    nz = lp_fast(nz, 3500 if soft else 7000) if True else nz
    body = np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30)
    return vol * (0.8 * nz * np.exp(-t * (28 if soft else 22)) + 0.4 * body)

def hat(vol=1.0, open_=False):
    n = int((0.12 if open_ else 0.04) * SR); t = np.arange(n) / SR
    nz = np.diff(rng.standard_normal(n + 1))
    return vol * nz * np.exp(-t * (25 if open_ else 90))

def crackle(L, amt=0.02):
    x = lp_fast(rng.standard_normal(L), 1200) * 0.15
    pops = np.zeros(L)
    idx = rng.integers(0, L, L // 9000)
    pops[idx] = rng.uniform(-1, 1, len(idx))
    return amt * (x + lp_fast(pops, 3000) * 3)

def chord_notes(names):
    return names.split()

def lofi_home():
    """집: 로파이 힙합풍. 78BPM, 스윙, 전자 피아노 화음 + 브러시 드럼 + 부드러운 베이스."""
    bpm = 78; b = 60 / bpm; bar = 4 * b
    sw = 0.16 * b  # 스윙: 뒤 8분음표를 늦춤
    prog = [('F2', 'A3 C4 E4 G4'), ('E2', 'G3 B3 D4 F#4'), ('D2', 'F3 A3 C4 E4'), ('C2', 'E3 G3 B3 D4')]
    prog = [(r, chord_notes(c)) for r, c in prog] * 4
    mel = {  # 마디별 (박 위치, 음, 길이(박))
        0: [(0.5, 'C5', 1), (1.5, 'E5', 0.5), (2, 'G5', 1.5)],
        1: [(0.5, 'F#5', 0.5), (1, 'E5', 1), (2.5, 'D5', 1)],
        2: [(0, 'C5', 1), (1.5, 'A4', 0.5), (2, 'C5', 0.5), (2.5, 'E5', 1.5)],
        3: [(1, 'D5', 0.5), (1.5, 'B4', 2)],
        4: [(0.5, 'A5', 0.5), (1, 'G5', 1), (2, 'E5', 0.5), (2.5, 'G5', 1)],
        5: [(0, 'F#5', 1.5), (2, 'B4', 0.5), (2.5, 'D5', 1)],
        6: [(0.5, 'E5', 0.5), (1, 'C5', 0.5), (1.5, 'A4', 1), (3, 'C5', 0.5)],
        7: [(0, 'B4', 2.5)],
    }
    L = int(len(prog) * bar * SR); buf = np.zeros(L + SR * 3)
    drums = np.zeros_like(buf)
    for i, (root, ch) in enumerate(prog):
        t0 = i * bar
        # 화음: 1박에 길게, 3박 뒤에 살짝 다시
        for k, n in enumerate(ch):
            place(buf, epiano(n, bar * 0.55, 0.075, d=1.2), t0 + k * 0.012)
            place(buf, epiano(n, bar * 0.3, 0.045, d=0.6), t0 + 2.5 * b + sw + k * 0.01)
        # 베이스
        place(buf, note('sine', root, b * 1.6, 0.28, a=0.01, d=0.5, s=0.6, r=0.15), t0)
        fifth = ch[1][:-1] + str(int(ch[1][-1]) - 1)
        place(buf, note('sine', fifth, b * 0.8, 0.22, a=0.01, d=0.4, s=0.5, r=0.12), t0 + 2.5 * b + sw)
        # 멜로디(두 번째 반복부터)
        if i >= 4:
            for at, n, ln in mel[i % 8]:
                off = sw if (at * 2) % 2 == 1 else 0
                place(buf, epiano(n, ln * b * 0.9, 0.11, d=0.8, s=0.3), t0 + at * b + off)
        # 드럼: 킥 1·3(+3박 뒤 8분), 스네어 2·4, 하이햇 8분 스윙
        if i >= 2:
            place(drums, kick(0.55), t0); place(drums, kick(0.4), t0 + 2.5 * b + sw); place(drums, kick(0.5), t0 + 2 * b)
            place(drums, snare(0.22, soft=True), t0 + b); place(drums, snare(0.22, soft=True), t0 + 3 * b)
        for k in range(8):
            off = sw if k % 2 else 0
            place(drums, hat(0.05 if k % 2 else 0.07), t0 + k * b / 2 + off)
    x = finish_loop(reverb(buf, 1.8, 0.35), L) + finish_loop(lp_fast(drums, 6000), L)
    x = lp_fast(x, 7000) + crackle(L, 0.012)
    return norm(x, 0.6)

def lofi_night():
    """밤: 드럼 없이 느린 전자 피아노 자장가. 62BPM."""
    bpm = 62; b = 60 / bpm; bar = 4 * b
    prog = [('C2', 'E3 G3 B3 D4'), ('A1', 'C3 E3 G3 B3'), ('F1', 'A2 C3 E3 G3'), ('G1', 'B2 D3 F3 A3')]
    prog = [(r, chord_notes(c)) for r, c in prog] * 3
    mel = [['E5', None, 'G5', None, 'D5', None, None, None], ['C5', None, 'E5', None, 'B4', None, None, None],
           ['A4', None, 'C5', 'E5', 'D5', None, 'C5', None], ['B4', None, None, None, 'D5', None, None, None]]
    L = int(len(prog) * bar * SR); buf = np.zeros(L + SR * 4)
    for i, (root, ch) in enumerate(prog):
        t0 = i * bar
        for k, n in enumerate(ch):  # 천천히 굴리는 화음
            place(buf, epiano(n, bar * 0.8, 0.06, d=1.8, s=0.3, r=0.8), t0 + k * 0.09)
        place(buf, note('sine', root, bar * 0.9, 0.2, a=0.05, d=1.5, s=0.5, r=0.6), t0)
        if i >= 4:
            for k, n in enumerate(mel[i % 4]):
                if n: place(buf, epiano(n, b * 0.9, 0.09, d=1.0, s=0.2, r=0.8), t0 + k * b / 2)
    x = finish_loop(reverb(buf, 2.6, 0.5, seed=2), L)
    x = lp_fast(x, 5000) + crackle(L, 0.006)
    return norm(x, 0.5)

def study_track():
    """공부: 아주 잔잔한 피아노 띄엄띄엄 + 은은한 화음. 드럼 없음, 70BPM."""
    bpm = 70; b = 60 / bpm; bar = 4 * b
    prog = [('D2', 'F3 A3 C4 E4'), ('Bb1', 'D3 F3 A3 C4'), ('F1', 'A2 C3 E3 G3'), ('C2', 'E3 G3 Bb3 D4')]
    prog = [(r, chord_notes(c)) for r, c in prog] * 4
    penta = ['D5', 'F5', 'G5', 'A5', 'C6', 'A5', 'G5', 'F5', 'E5', 'D5']
    r2 = np.random.default_rng(11)
    L = int(len(prog) * bar * SR); buf = np.zeros(L + SR * 4)
    for i, (root, ch) in enumerate(prog):
        t0 = i * bar
        for k, n in enumerate(ch):
            place(buf, note('sine', n, bar * 0.95, 0.035, a=1.2, d=3, s=0.9, r=1.2), t0)
        place(buf, note('sine', root, bar * 0.95, 0.12, a=0.8, d=3, s=0.8, r=1.0), t0)
        for k in range(8):
            if r2.random() < 0.32:
                n = penta[r2.integers(0, len(penta))]
                place(buf, epiano(n, b * 0.7, 0.07, d=1.0, s=0.15, r=0.9), t0 + k * b / 2)
    x = finish_loop(reverb(buf, 3.0, 0.55, seed=3), L)
    return norm(lp_fast(x, 4500), 0.42)

def workout_track():
    """운동: 신나는 도트풍 댄스. 128BPM, 쿵쿵 킥 + 통통 베이스 + 경쾌한 멜로디."""
    bpm = 128; b = 60 / bpm; bar = 4 * b
    prog = [('A2', ['A4', 'C5', 'E5']), ('F2', ['F4', 'A4', 'C5']), ('C3', ['C5', 'E5', 'G5']), ('G2', ['G4', 'B4', 'D5'])] * 4
    lead = [
        ['E5', '-', 'A5', '-', 'C6', '-', 'B5', 'A5', '-', 'G5', '-', 'E5', '-', '-', 'G5', '-'],
        ['F5', '-', 'A5', '-', 'C6', '-', 'A5', '-', 'F5', '-', 'G5', 'A5', '-', '-', None, None],
        ['E5', '-', 'G5', '-', 'C6', '-', 'E6', '-', 'D6', 'C6', '-', 'B5', '-', 'G5', '-', '-'],
        ['G5', '-', 'B5', '-', 'D6', '-', 'B5', 'G5', '-', 'A5', '-', 'B5', '-', '-', '-', '-'],
    ]
    L = int(len(prog) * bar * SR); buf = np.zeros(L + SR * 2); drums = np.zeros_like(buf)
    for i, (root, ch) in enumerate(prog):
        t0 = i * bar
        for k in range(8):  # 옥타브 오가는 베이스
            n = root if k % 2 == 0 else root[:-1] + str(int(root[-1]) + 1)
            place(buf, note('square', n, b / 2 * 0.7, 0.13, d=0.08, s=0.5, duty=0.5), t0 + k * b / 2)
        for k in range(16):  # 반짝이 아르페지오
            place(buf, note('square', ch[k % 3], b / 4 * 0.6, 0.035, d=0.05, s=0.2, duty=0.125), t0 + k * b / 4)
        if i >= 4:
            seq = lead[i % 4]; k = 0
            while k < 16:
                n = seq[k]
                if n in (None, '-'): k += 1; continue
                ln = 1
                while k + ln < 16 and seq[k + ln] == '-': ln += 1
                place(buf, note('square', n, ln * b / 4 * 0.9, 0.11, d=0.15, s=0.6, duty=0.25, vib=0.15), t0 + k * b / 4)
                place(buf, note('tri', n, ln * b / 4 * 0.9, 0.08, d=0.2, s=0.6), t0 + k * b / 4)
                k += ln
        for k in range(4):
            place(drums, kick(0.9), t0 + k * b)
            place(drums, hat(0.18, open_=True), t0 + k * b + b / 2)
        place(drums, snare(0.45), t0 + b); place(drums, snare(0.45), t0 + 3 * b)
        for k in range(16): place(drums, hat(0.05), t0 + k * b / 4)
    x = finish_loop(reverb(buf, 0.8, 0.15, seed=4), L) + finish_loop(drums, L)
    x = norm(lp_fast(x, 9000), 1.0)
    return norm(np.tanh(2.0 * x), 0.62)  # 킥이 튀지 않게 살짝 눌러 다른 곡과 크기를 맞춤

def pluck(n, dur, vol):
    """우쿨렐레 비슷한 뜯는 소리: 배음 많은 짧은 소리가 빨리 사라짐."""
    f = hz(n); L = int((dur + 0.3) * SR); t = np.arange(L) / SR
    w = sum((0.6 ** k) * np.sin(2 * np.pi * f * (k + 1) * t) * np.exp(-t * (4 + 3 * k)) for k in range(5))
    a = np.minimum(1, t / 0.003)
    return vol * w * a * env(L, a=0.002, d=0.4, s=0.2, r=0.2, hold=dur)

def hobby_track():
    """취미: 통통 튀는 우쿨렐레풍 뜯는 소리 + 휘파람 같은 멜로디 + 가벼운 손뼉. 104BPM, G장조."""
    bpm = 104; b = 60 / bpm; bar = 4 * b
    prog = [('G2', ['G3', 'B3', 'D4', 'G4']), ('E2', ['E3', 'G3', 'B3', 'E4']), ('C3', ['C4', 'E4', 'G4', 'C5']), ('D3', ['D4', 'F#4', 'A4', 'D5'])] * 4
    strum = [0, 0.75, 1.5, 2, 2.75, 3.5]  # 박 위치
    mel = [
        [(0, 'B5', 1), (1, 'D6', 0.5), (1.5, 'B5', 0.5), (2, 'G5', 1.5)], [(0, 'E5', 0.5), (0.5, 'G5', 0.5), (1, 'B5', 1), (2.5, 'A5', 1)],
        [(0, 'G5', 1), (1, 'E5', 0.5), (1.5, 'G5', 0.5), (2, 'C6', 1.5)], [(0, 'A5', 1), (1, 'F#5', 1), (2, 'D5', 1.5)],
    ]
    L = int(len(prog) * bar * SR); buf = np.zeros(L + SR * 2); perc = np.zeros_like(buf)
    for i, (root, ch) in enumerate(prog):
        t0 = i * bar
        for k, at in enumerate(strum):
            for j, n in enumerate(ch if k % 2 == 0 else ch[::-1]):
                place(buf, pluck(n, b * 0.5, 0.06), t0 + at * b + j * 0.012)
        place(buf, note('tri', root, b * 0.9, 0.22, d=0.3, s=0.5), t0)
        place(buf, note('tri', root, b * 0.9, 0.18, d=0.3, s=0.5), t0 + 2 * b)
        if i >= 4:
            for at, n, ln in mel[i % 4]:
                place(buf, note('sine', n, ln * b * 0.9, 0.12, a=0.03, d=0.4, s=0.7, r=0.1, vib=0.35), t0 + at * b)
        for k in (1, 3):
            nz = rng.standard_normal(int(0.08 * SR)) * env(int(0.08 * SR), a=0.001, d=0.02, s=0, r=0.03)
            place(perc, 0.22 * lp_fast(nz, 5000), t0 + k * b)
        for k in range(8): place(perc, hat(0.035), t0 + k * b / 2)
    x = finish_loop(reverb(buf, 1.0, 0.2, seed=5), L) + finish_loop(perc, L)
    return norm(lp_fast(x, 8000), 0.58)

def life_track():
    """생활(청소·정리 등): 경쾌한 행진풍 도트 곡. 112BPM, D장조, 통통 베이스 + 마림바 같은 소리."""
    bpm = 112; b = 60 / bpm; bar = 4 * b
    prog = [('D3', ['D5', 'F#5', 'A5']), ('A2', ['C#5', 'E5', 'A5']), ('B2', ['B4', 'D5', 'F#5']), ('G2', ['B4', 'D5', 'G5'])] * 4
    lead = [['A5', 'F#5', 'A5', 'D6', 'C#6', 'B5', 'A5', None], ['E5', 'A5', 'C#6', 'E6', 'D6', 'C#6', 'A5', None],
            ['F#5', 'D5', 'F#5', 'B5', 'A5', 'F#5', 'D5', None], ['G5', 'B5', 'D6', 'B5', 'A5', None, 'A5', None]]
    L = int(len(prog) * bar * SR); buf = np.zeros(L + SR * 2); drums = np.zeros_like(buf)
    for i, (root, ch) in enumerate(prog):
        t0 = i * bar
        for k in range(4):  # 통통 베이스: 근음-5도
            n = root if k % 2 == 0 else ch[2][:-1] + str(int(ch[2][-1]) - 2)
            place(buf, note('tri', n, b * 0.5, 0.3, d=0.12, s=0.3), t0 + k * b)
        for k in range(4):  # 뒷박 화음(마림바)
            for n in ch:
                place(buf, note('bell', n, b * 0.2, 0.04, d=0.1, s=0.05, r=0.1), t0 + k * b + b / 2)
        if i >= 4:
            for k, n in enumerate(lead[i % 4]):
                if n:
                    place(buf, note('square', n, b / 2 * 0.7, 0.07, d=0.1, s=0.4, duty=0.25), t0 + k * b / 2)
                    place(buf, note('bell', n, b / 2 * 0.7, 0.1, d=0.2, s=0.1), t0 + k * b / 2)
        place(drums, kick(0.6), t0); place(drums, kick(0.6), t0 + 2 * b)
        place(drums, snare(0.3), t0 + b); place(drums, snare(0.3), t0 + 3 * b)
        for k in range(8): place(drums, hat(0.05), t0 + k * b / 2)
    x = finish_loop(reverb(buf, 0.9, 0.18, seed=6), L) + finish_loop(drums, L)
    x = norm(lp_fast(x, 8500), 1.0)
    return norm(np.tanh(1.6 * x), 0.58)

def make_v2():
    # 12-15 사용자: 집 음악은 처음(v1 도트풍) 곡이 더 좋다 → 집은 v1 유지, 나머지는 v2.
    day_track()
    write_m4a('night', lofi_night())
    write_m4a('study', study_track())
    write_m4a('workout', workout_track())
    write_m4a('hobby', hobby_track())
    write_m4a('life', life_track())

# ---------------- 12-15 기록 중 백색소음(장작·빗소리·새소리·파도) ----------------
def loopify(x, L, fade=2.0):
    # 끝부분을 앞에 서서히 겹쳐 이음매 없이 반복되게 한다.
    F = int(fade * SR); out = x[:L].copy()
    w = np.linspace(0, 1, F)
    out[:F] = out[:F] * w + x[L:L + F] * (1 - w)
    return out

def noise(n, rng): return rng.standard_normal(n)

def _fft_filter(x, resp):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(X * resp(f), len(x))

def flp(x, cut, order=2):
    # 주파수 영역 저역 통과(이동 평균과 달리 빗살 모양 왜곡이 없다).
    return _fft_filter(x, lambda f: 1 / np.sqrt(1 + (f / cut) ** (2 * order)))

def fhp(x, cut, order=2):
    return _fft_filter(x, lambda f: 1 / np.sqrt(1 + (cut / np.maximum(f, 1)) ** (2 * order)))

def hp(x, cut): return fhp(x, cut)

def level(x, rms=0.16, peak=0.85):
    # 평균 크기를 맞추고 튀는 소리는 부드럽게 눌러 소리끼리 크기가 비슷하게.
    x = x / (np.sqrt(np.mean(x ** 2)) + 1e-9) * rms
    return np.tanh(x / peak) * peak

def rain_sound(secs=60):
    rng = np.random.default_rng(11); n = int((secs + 3) * SR)
    bed = flp(noise(n, rng), 1600) * 0.6 + hp(flp(noise(n, rng), 4000), 1200) * 0.12
    drops = np.zeros(n)
    for _ in range(int(secs * 35)):
        L = int(SR * rng.uniform(0.006, 0.02)); t = rng.integers(0, n - L)
        d = flp(hp(noise(L, rng), 1500), 4500) * np.exp(-np.linspace(0, 7, L)) * rng.uniform(0.05, 0.22)
        drops[t:t + L] += d
    swell = 0.9 + 0.1 * np.sin(np.linspace(0, 2 * np.pi * 3, n))
    x = (bed * swell + drops) + flp(noise(n, rng), 120) * 0.7
    return level(flp(loopify(x, int(secs * SR)), 3500), 0.07, 0.5)

def fire_sound(secs=60):
    rng = np.random.default_rng(23); n = int((secs + 3) * SR)
    roar = flp(noise(n, rng), 300) * 1.0 + flp(noise(n, rng), 900) * 0.25
    flick = 1 + 0.35 * flp(rng.standard_normal(n), 1.5) / (np.std(flp(rng.standard_normal(n), 1.5)) + 1e-9)
    x = roar * np.clip(flick, 0.3, 1.3)
    t = 0.0
    while t < secs + 2:
        t += rng.exponential(0.35)
        L = int(SR * rng.uniform(0.003, 0.02)); i = int(t * SR)
        if i + L >= n: break
        c = hp(noise(L, rng), rng.uniform(1200, 2500)) * np.exp(-np.linspace(0, 9, L)) * rng.uniform(0.1, 0.6) ** 2
        x[i:i + L] += c * 1.2
    return level(flp(loopify(x, int(secs * SR)), 3000), 0.07, 0.5)

def chirp(f0, f1, dur, rng, vol):
    n = int(dur * SR); f = np.geomspace(f0, f1, n)
    ph = 2 * np.pi * np.cumsum(f) / SR
    e = np.sin(np.linspace(0, np.pi, n)) ** 1.5
    return vol * e * (np.sin(ph) + 0.15 * np.sin(2 * ph))

def birds_sound(secs=60):
    rng = np.random.default_rng(37); n = int((secs + 3) * SR)
    x = flp(noise(n, rng), 400) * 0.25  # 잔잔한 바람
    birds = np.zeros(n)
    t = 0.5
    while t < secs:
        kind = rng.integers(0, 3); vol = rng.uniform(0.06, 0.16); base = rng.uniform(2000, 3400)
        if kind == 0:  # 짹짹 두세 번
            for k in range(rng.integers(2, 5)):
                place(birds, chirp(base * 1.3, base, 0.07, rng, vol), t + k * 0.13)
        elif kind == 1:  # 휘이~ 휘파람
            place(birds, chirp(base * 0.6, base, 0.35, rng, vol * 0.8), t)
            place(birds, chirp(base, base * 0.7, 0.3, rng, vol * 0.8), t + 0.4)
        else:  # 또르르 떨리는 소리
            for k in range(8):
                place(birds, chirp(base * 1.1, base * 0.95, 0.04, rng, vol * 0.6), t + k * 0.05)
        t += rng.exponential(3.0) + 1.0
    x = x + reverb(birds, 1.6, 0.45, seed=9)[:n]
    return level(flp(loopify(x, int(secs * SR)), 5000), 0.06, 0.5)

def waves_sound(secs=64):
    rng = np.random.default_rng(51); n = int((secs + 3) * SR)
    x = np.zeros(n); t = 0.0
    while t < secs + 2:
        dur = rng.uniform(6, 9); L = int(dur * SR); i = int(t * SR)
        if i >= n: break
        L = min(L, n - i)
        env_ = np.sin(np.linspace(0, np.pi, L)) ** 2 * np.exp(-np.linspace(0, 1.2, L)) * rng.uniform(0.7, 1.0)
        w = flp(noise(L, rng), rng.uniform(900, 1600)) * env_
        x[i:i + L] += w
        t += dur * rng.uniform(0.55, 0.75)
    x += flp(noise(n, rng), 150) * 0.5
    return level(flp(loopify(x, int(secs * SR)), 2500), 0.07, 0.5)

def make_ambient():
    write_m4a('rain', rain_sound()); write_m4a('fire', fire_sound())
    write_m4a('birds', birds_sound()); write_m4a('waves', waves_sound())

if __name__ == '__main__':
    which = sys.argv[1:] or ['v2', 'sfx']
    if 'v2' in which: make_v2()
    if 'acts' in which:
        write_m4a('hobby', hobby_track()); write_m4a('life', life_track())
    if 'day' in which: day_track()
    if 'night' in which: night_track()
    if 'focus' in which: focus_track()
    if 'ambient' in which: make_ambient()
    if 'sfx' in which: make_sfx()
    if 'sfx' in which or 'bell' in which: make_bell()
    if 'sfx' in which or 'rise' in which: make_rise()
