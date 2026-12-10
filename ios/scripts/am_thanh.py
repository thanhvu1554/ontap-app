"""Tổng hợp tiếng cho Vườn pixel (tự tạo, không lấy mẫu của ai) -> On/Resources/Am/*.wav. Chạy ở ios/: python scripts/am_thanh.py"""
import os
import wave
import numpy as np

SR = 22050
OUT = 'On/Resources/Am'
rd = np.random.default_rng(3)


def tt(s):
    return np.arange(int(SR * s)) / SR


def vuong(f, s, duty=.5):
    ph = np.cumsum(np.broadcast_to(f, tt(s).shape)) / SR % 1
    return np.where(ph < duty, 1., -1.)


def tamgiac(f, s):
    ph = np.cumsum(np.broadcast_to(f, tt(s).shape)) / SR % 1
    return 4 * np.abs(ph - .5) - 1


def sin(f, s):
    return np.sin(2 * np.pi * np.cumsum(np.broadcast_to(f, tt(s).shape)) / SR)


def mem(x, len_=5):
    """Lọc thông thấp trung bình trượt cho đỡ chói."""
    return np.convolve(x, np.ones(len_) / len_, 'same')


def bao(x, vao=.004, tat=12.):
    t = np.arange(len(x)) / SR
    e = np.minimum(1, t / vao) * np.exp(-t * tat)
    ra = int(.006 * SR)
    e[-ra:] *= np.linspace(1, 0, ra)
    return x * e


def ghep(ds, tong):
    o = np.zeros(int(SR * tong))
    for luc, x, v in ds:
        i = int(luc * SR)
        n = min(len(x), len(o) - i)
        o[i:i + n] += x[:n] * v
    return o


def luu(ten, x, dinh=.8):
    x = x / np.max(np.abs(x)) * dinh
    with wave.open(f'{OUT}/am_{ten}.wav', 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())


def not_(m):
    return 440 * 2 ** ((m - 69) / 12)


def hop_nhac(m, s=1.6, tat=3.2):
    """Nốt hộp nhạc: sin + bồi âm tắt nhanh."""
    f = not_(m)
    return bao(sin(f, s), tat=tat) + .35 * bao(sin(2 * f, s), tat=tat * 2) + .12 * bao(sin(4.02 * f, s), tat=tat * 4)


def chim(goc, so):
    ds = []
    for i in range(so):
        s = .09
        f = goc * (1 + .25 * np.sin(np.linspace(0, np.pi, len(tt(s))))) + rd.uniform(-60, 60)
        ds.append((i * .13, bao(sin(f, s), .015, 8), 1))
    return ghep(ds, so * .13 + .1)


def de(s=.5):
    """Dế: rung nhanh ở 4,2 kHz."""
    t = tt(s)
    return np.sin(2 * np.pi * 4200 * t) * (.5 + .5 * np.sign(np.sin(2 * np.pi * 28 * t))) * np.hanning(len(t))


def vong(ds, tong):
    """Trộn quấn vòng: đuôi nốt cuối tràn về đầu nên lặp không nghe vết nối."""
    n = int(SR * tong)
    o = np.zeros(n)
    for luc, x, v in ds:
        i = (int(luc * SR) + np.arange(len(x))) % n
        np.add.at(o, i, x * v)
    return o


def nhac(ten, bpm, hop_am, giai, quang, rai, them):
    p = 60 / bpm
    tong = len(hop_am) * 4 * p
    ds = []
    r = np.random.default_rng(8)
    for k, h in enumerate(hop_am):
        for j in range(4):  # bè đệm rải
            m = h[j % len(h)] - 12
            ds.append(((k * 4 + j) * p, hop_nhac(m, 2, 2.2), .42))
        truoc = None
        for j in range(8):
            if r.random() > rai[j % len(rai)]:
                continue
            ung = [g for g in giai if g % 12 in [x % 12 for x in h]] if j % 4 == 0 else giai
            if truoc is not None:
                ung = [g for g in ung if abs(g - truoc) <= 5 and g != truoc] or ung
            m = int(r.choice(ung))
            truoc = m
            ds.append(((k * 4 + j * .5) * p + r.uniform(0, .012), hop_nhac(m + quang), .5 + .15 * (j % 4 == 0)))
    ds += them(tong)
    luu(ten, vong(ds, tong), .7)
    return tong


os.makedirs(OUT, exist_ok=True)
luu('cham', mem(bao(tamgiac(np.linspace(720, 560, len(tt(.06))), .06), .002, 45)), .6)
luu('chon', mem(ghep([(0, bao(tamgiac(784, .07), .002, 35), 1), (.06, bao(tamgiac(1046, .12), .002, 28), 1)], .2)), .6)
luu('dung', mem(ghep([(i * .075, bao(vuong(not_(m), .3, .25), .003, 10) + hop_nhac(m, .3, 9), .5) for i, m in enumerate((72, 76, 79, 84))], .62), 7))
luu('sai', mem(ghep([(0, bao(tamgiac(330, .18), .006, 12), 1), (.15, bao(tamgiac(262, .3), .006, 9), 1)], .48), 7), .6)
luu('an', mem(ghep([(i * .16, bao(rd.uniform(-1, 1, int(SR * .07)), .002, 45) + .5 * bao(sin(np.linspace(240, 150, len(tt(.07))), .07)[:int(SR * .07)], .002, 40), 1) for i in range(3)], .5), 6), .6)
luu('lencap', mem(ghep([(a, bao(vuong(not_(m), s, .25), .004, 5) + hop_nhac(m, s, 4), v) for a, m, s, v in
    ((0, 72, .2, .5), (.12, 72, .2, .5), (.24, 72, .2, .5), (.36, 79, .5, .5), (.6, 76, .3, .45), (.74, 79, .3, .45), (.88, 84, .9, .6), (.88, 76, .9, .3))], 1.8), 7))
luu('di', mem(ghep([(i * .17, bao(rd.uniform(-1, 1, int(SR * .05)), .003, 60), .6 + .4 * (i % 2)) for i in range(7)], 1.25), 14), .45)
x = rd.uniform(-1, 1, int(SR * .45))
luu('nuoc', ghep([(0, mem(bao(x, .01, 9), 8), 1), (.1, bao(sin(np.linspace(420, 980, len(tt(.1))), .1), .005, 18), .35), (.22, bao(sin(np.linspace(520, 1200, len(tt(.09))), .09), .005, 20), .3)], .5), .55)
quac = lambda f: mem(bao(vuong(np.linspace(f, f * .72, len(tt(.15))), .15, .18) * (1 + .4 * np.sin(2 * np.pi * 70 * tt(.15))), .01, 8), 4)
luu('vit', ghep([(0, quac(520), 1), (.2, quac(470), .9)], .4), .5)
luu('la', mem(bao(rd.uniform(-1, 1, int(SR * .5)) * np.abs(np.sin(2 * np.pi * 7 * tt(.5))), .05, 5), 3), .4)
f = np.concatenate([np.linspace(620, 900, int(SR * .1)), np.linspace(900, 640, int(SR * .18))])
luu('xoa', mem(bao(tamgiac(f, len(f) / SR) + .3 * vuong(2 * f, len(f) / SR, .3), .02, 5), 6), .5)

C, Am, F, G, Em, Dm = [60, 64, 67, 72], [57, 60, 64, 69], [53, 57, 60, 65], [55, 59, 62, 67], [52, 55, 59, 64], [50, 53, 57, 62]
NGU = [60, 62, 64, 67, 69, 72, 74, 76]


def tieng_ngay(tong):
    r = np.random.default_rng(4)
    return [(r.uniform(0, tong), chim(r.uniform(2300, 3400), int(r.integers(2, 5))), r.uniform(.05, .13)) for _ in range(15)]


def tieng_dem(tong):
    r = np.random.default_rng(4)
    o = []
    for luc in np.arange(0, tong - .6, 1.15):
        o += [(luc, de(.4), .035), (luc + .5 + r.uniform(0, .1), de(.3), .02)]
    return o


nhac('nen_ngay', 92, [C, Am, F, G, C, Em, F, G, Am, Em, F, C], NGU, 12, (.95, .35, .6, .45), tieng_ngay)
nhac('nen_toi', 66, [Am, F, C, G, Am, Em, F, C], NGU, 0, (.9, .12, .45, .15), tieng_dem)
for n in sorted(os.listdir(OUT)):
    with wave.open(f'{OUT}/{n}') as w:
        a = np.frombuffer(w.readframes(w.getnframes()), '<i2') / 32768
    print(f'{n:22} {len(a) / SR:6.2f}s  {os.path.getsize(f"{OUT}/{n}") // 1024:5} KB  rms {np.sqrt(np.mean(a * a)):.3f}  nối {abs(a[0] - a[-1]):.3f}')
