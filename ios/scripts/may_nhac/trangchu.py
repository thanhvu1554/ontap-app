"""Trang chủ kiểu Vườn: ghép trời cao (190 điểm) lên trên bản đồ làng, thắp đèn ban đêm. Ra nha_ngay/nha_toi (220×380), ao_ngay/ao_toi."""
from butdoc import *
from PIL import ImageEnhance
import butdoc
R = '../../On/Resources/Vuon'; CAO = 190

def tuoi(im, n): return ImageEnhance.Color(im).enhance(1.3 if n else 1.12)

def quang(im, ds):
    b = But.__new__(But); h = butdoc.H; butdoc.H = im.height
    b.im, b.den_, b.n = im, [], True
    for x, y, r, c, m in ds: b.den_.append((x, y, r, hx(c), m))
    b.sang(); butdoc.H = h
    return b.im

for n, t in ((False, 'ngay'), (True, 'toi')):
    b = But(n, ('#3f9ae8', '#6cbcf2', '#b4e2f6', '#fff0d8'), ('#0b1038', '#1c2260', '#44388a', '#9a5c9e'), 224, 150)
    b.troi(162, 96, 22)
    for x, y, k in ((10, 84, 1), (118, 132, .8), (-14, 158, .7), (70, 56, .5)): b.may(x, y, k)
    if n:
        for i in range(34): b.at(); b.R(54 - i, 74 + i // 2, 2, 1, '#ffffff' if i < 16 else '#8f9ae0', tho=True)
    else:
        b.at(48, 120, .9)
        for i, m in enumerate(('#e4577b', '#ffd25e', '#e4577b', '#ffd25e')): b.E(0, 0, 18 - i * 4.5, 20, m, V if i == 0 else None)
        b.R(-5, 27, 10, 8, '#8a5c39', V); b.L([(-8, 17), (-5, 27)], V); b.L([(8, 17), (5, 27)], V)
    b.rs = .25 if n else 0
    b.nui(30, 232, 80, 66, '#8fb0dc', '#7094c8'); b.nui(196, 232, 92, 82, '#8fb0dc', '#7094c8'); b.nui(112, 232, 70, 48, '#a9c4e6', '#8cacd8'); b.rs = 0
    b.doi(214, 6, '#8fc4a4', 26, 1)
    b.sang(); nen = b.im.crop((0, 0, 220, CAO + 190))
    lang = Image.open(f'{R}/lang_{t}.png').convert('RGB'); px = lang.load(); troi = px[2, 0]
    mn = Image.new('L', lang.size, 255); mp = mn.load()
    for x in range(220):
        day = max([y for y in range(70) if px[x, y] == troi], default=-1)
        for y in range(day + 1): mp[x, y] = 0
    nen.paste(tuoi(lang, n), (0, CAO), mn)
    c = '#ffc860'
    if n: nen = quang(nen, [(x, CAO + y, r, c, m) for x, y, r, m in ((55, 78, 24, .4), (168, 74, 46, .5), (57, 142, 30, .5), (44, 60, 16, .3), (168, 142, 34, .5), (97, 170, 22, .7), (122, 170, 22, .7), (110, 158, 22, .5), (45, 104, 18, .5))])
    nen.quantize(160, dither=0).save(f'{R}/nha_{t}.png', optimize=True)
    ao = Image.open(f'{R}/dong_{t}.png').convert('RGBA'); a = ao.getchannel('A'); r = tuoi(ao.convert('RGB'), n)
    if n: r = quang(r, [(151, 36, 46, '#ff9a4a', .6), (52, 36, 34, '#9ab0ff', .35)])
    r.putalpha(a); r.save(f'{R}/ao_{t}.png', optimize=True)
    print(t, '#%02x%02x%02x' % nen.convert('RGB').getpixel((0, 0)), troi, a.getextrema())
