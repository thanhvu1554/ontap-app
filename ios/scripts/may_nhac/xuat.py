"""Sinh hình và tiếng cho Máy nhạc. Chạy ở ios/scripts/may_nhac: python xuat.py   (cần numpy, Pillow, ffmpeg)"""
import sys, os, math, subprocess, wave
import numpy as np
sys.path.insert(0, '..')
DOI = sys.argv[1:]
sys.argv = ['xuat', '../../On/Design/PetPixel.swift']
from PIL import Image
import canhdoc1 as c1, canhdoc2 as c2, char

R = '../../On/Resources/May'
os.makedirs(R, exist_ok=True)
NOI = [c1.lang, c1.fuji, c1.tokyo, c1.maine, c1.newyork, c1.paris, c1.london, c1.hylap, c1.aicap,
       c2.halan, c2.duc, c2.halong, c2.hoian, c2.uc, c2.iceland, c2.truongthanh, c2.matrang]   # đúng thứ tự NoiMay.tatCa
for i, f in enumerate(NOI):
    for n, b in ((False, 'ngay'), (True, 'toi')):
        f(n).quantize(128, dither=0).save(f'{R}/mn_noi{i}_{b}.png', optimize=True)
if 'canh' in DOI: sys.exit()   # python xuat.py canh: chỉ sinh cảnh
char.sh.save(f'{R}/mn_nhanvat.png', optimize=True)

SR = 22050
def luu(x, f):
    x = np.clip(x, -1, 1)
    with wave.open(f, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
def song(k, ph):
    if k == 'sine': return np.sin(ph)
    s = (ph / (2 * math.pi)) % 1
    return {'square': np.where(s < .5, .7, -.7), 'sawtooth': 2 * s - 1, 'triangle': 4 * np.abs(s - .5) - 1}[k]
KEU = [(760, 'triangle'), (980, 'sine'), (210, 'triangle'), (420, 'sine'), (640, 'triangle'), (160, 'square'), (1250, 'sine'), (260, 'triangle'),
       (520, 'square'), (330, 'sawtooth'), (880, 'sine'), (190, 'sawtooth'), (480, 'sine'), (180, 'triangle'), (1400, 'square')]
for i, (f, k) in enumerate(KEU):
    x = np.zeros(int(SR * .32)); t = np.arange(int(SR * .12)) / SR
    for a, lech in ((1, 0), (1.25, .14)):
        hz = f * a * np.minimum(1, t / .1) * (.4 if a == 1 else -.28) + f * a
        y = song(k, 2 * math.pi * np.cumsum(hz) / SR) * np.exp(-t * 22) * np.minimum(1, t / .004); s = int(lech * SR); x[s:s + len(y)] += y * (.55 if k in ('square', 'sawtooth') else .9)
    luu(x, f'{R}/am_keu_{i}.wav')
TH = [0, 2, 4, 7, 9]
BAI = [(118, 60, '2-3-5-3-2-1-2---5-6-7-6-5-3-5---7-6-5-3-2-3-5---3-2-1-2-0-----..', [0, -5, -3, -7]),
       (88, 57, '5---3-2-3-----..2---1-0-1-----..3---5-6-7---6-5-3---2-1-0-----..', [0, -4, -7, -5]),
       (142, 62, '0-2-3-5-5-3-5-7-7-6-5-3-5-----..5-5-6-7-9-7-6-5-3-5-3-2-0-----..', [0, -5, -7, -2])]
for i, (bpm, g, n, ha) in enumerate(BAI):
    s = 60 / bpm / 2; x = np.zeros(int(SR * (s * 128 + .6)))
    def not_(k, m, t0, d, v):
        t = np.arange(int(d * SR)) / SR; y = song(k, 2 * math.pi * 440 * 2 ** ((m - 69) / 12) * t) * np.exp(-t * 5 / d) * np.minimum(1, t / .005) * v; a = int(t0 * SR); y = y[:len(x) - a]; x[a:a + len(y)] += y
    for j in range(128):
        q = j % 64; c = n[q]; t0 = j * s
        if c.isdigit():
            L = 1
            while q + L < 64 and n[q + L] == '-': L += 1
            c = int(c); not_('square', g + 12 * (c // 5) + TH[c % 5], t0, s * L, .28)
        r = g - 12 + ha[q // 16]
        if q % 4 == 0: not_('triangle', r - 12, t0, s * 3, .5)
        not_('square', r + [0, 7, 12, 16][q % 4], t0, s * .6, .07)
        if q % 8 == 4: not_('sawtooth', 42, t0, .07, .15)
    luu(x / np.abs(x).max() * .8, 't.wav')
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', 't.wav', '-c:a', 'aac', '-b:a', '64k', f'{R}/mn_bang{i}.m4a'], check=True); print(len(x) / SR)
os.remove('t.wav')
