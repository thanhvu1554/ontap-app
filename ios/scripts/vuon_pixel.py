"""Vẽ cảnh giao diện Vườn pixel -> On/Resources/Vuon/*.png (1 điểm ảnh = 2pt). Chạy ở ios/: python scripts/vuon_pixel.py
lang_{ngay,toi}.png: bản đồ làng 220x190. canh_{mon}_{ngay,toi}.png: dải cảnh học 220x46. vien.png: dải hoa lá lót cuối trang.
"""
import math
import os
import random
from PIL import Image, ImageDraw

OUT = 'On/Resources/Vuon'
V = '#5b3a2e'  # viền nâu
TROI = {'ngay': '#a9e0f2', 'toi': '#2c3468'}


def oval(d, cx, cy, rx, ry, m, v=None):
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=m, outline=v)


def px(im, pts, m):
    for x, y in pts:
        if 0 <= x < im.width and 0 <= y < im.height:
            im.putpixel((x, y), tuple(int(m[i:i + 2], 16) for i in (1, 3, 5)))


def hoa(im, x, y, m, n='#ffd95a', cao=3):
    """Hoa năm cánh 5x5, gốc ở (x, y)."""
    d = ImageDraw.Draw(im)
    d.line([x, y - cao, x, y], fill='#3f8a44')
    px(im, [(x + 1, y - 1)], '#58ab4f')
    cy = y - cao - 2
    d.rectangle([x - 1, cy - 2, x + 1, cy + 2], fill=m)
    d.rectangle([x - 2, cy - 1, x + 2, cy + 1], fill=m)
    px(im, [(x - 1, cy + 2), (x + 1, cy + 2), (x + 2, cy + 1)], toi(m))
    d.rectangle([x, cy, x, cy], fill=n)


def hoanho(im, x, y, m):
    px(im, [(x, y - 1), (x - 1, y), (x + 1, y), (x, y + 1)], m)
    px(im, [(x, y)], '#fff2b0')


def tulip(im, x, y, m):
    d = ImageDraw.Draw(im)
    d.line([x, y - 4, x, y], fill='#3f8a44')
    px(im, [(x - 1, y - 1), (x - 2, y - 2), (x + 1, y - 1)], '#58ab4f')
    d.rectangle([x - 1, y - 7, x + 1, y - 4], fill=m)
    px(im, [(x - 2, y - 8), (x - 2, y - 7), (x - 2, y - 6), (x + 2, y - 8), (x + 2, y - 7), (x + 2, y - 6), (x, y - 8)], m)
    px(im, [(x + 1, y - 4), (x + 2, y - 6), (x + 1, y - 5)], toi(m))


def toi(m, k=.82):
    return '#%02x%02x%02x' % tuple(int(int(m[i:i + 2], 16) * k) for i in (1, 3, 5))


def co(im, x, y, m='#5da152'):
    px(im, [(x, y), (x - 1, y - 1), (x + 1, y - 1), (x + 2, y - 2)], m)


def bui(im, cx, cy, r, hoa_m=None, rd=None):
    d = ImageDraw.Draw(im)
    oval(d, cx, cy + 1, r + 1, r * .75 + 1, '#2f6b3a')
    oval(d, cx, cy, r, r * .75, '#4f9d4b')
    oval(d, cx - r * .25, cy - r * .25, r * .6, r * .4, '#74bf5f')
    if hoa_m:
        for i in range(5):
            a = i * 2.4
            hoanho(im, round(cx + math.cos(a) * r * .6), round(cy + math.sin(a) * r * .35), hoa_m)


def cay(im, x, y, kieu='xanh'):
    """Cây tròn, gốc (x, y), cao khoảng 30."""
    d = ImageDraw.Draw(im)
    oval(d, x, y, 8, 2, '#5f9d4c')
    d.rectangle([x - 2, y - 11, x + 2, y], fill='#8a5a3b', outline=V)
    ds = {'xanh': ('#2f6b3a', '#4f9d4b', '#79c463', '#a5dd80'), 'dao': ('#b24d76', '#f08fb0', '#f9b9cd', '#ffe0ea')}[kieu]
    for ox, oy, r in ((-7, -14, 7), (7, -14, 7), (0, -20, 9), (0, -13, 8)):
        oval(d, x + ox, y + oy, r, r - 1, ds[0])
    for ox, oy, r in ((-7, -15, 6), (7, -15, 6), (0, -21, 8), (0, -14, 7)):
        oval(d, x + ox, y + oy, r, r - 2, ds[1])
    for ox, oy, r in ((-6, -17, 4), (-2, -23, 5), (6, -17, 3)):
        oval(d, x + ox, y + oy, r, r - 2, ds[2])
    px(im, [(x - 4, y - 25), (x - 3, y - 25), (x - 8, y - 18), (x + 5, y - 18), (x + 2, y - 22)], ds[3])


def may(im, x, y, toi_):
    d = ImageDraw.Draw(im)
    a, b = ('#7d88b5', '#98a3cc') if toi_ else ('#d9f0f8', '#ffffff')
    for ox, oy, rx, ry in ((0, 1, 11, 5), (-9, 3, 7, 4), (9, 3, 8, 4)):
        oval(d, x + ox, y + oy, rx, ry, a)
    for ox, oy, rx, ry in ((0, 0, 10, 4), (-9, 2, 6, 3), (9, 2, 7, 3)):
        oval(d, x + ox, y + oy, rx, ry, b)
    d.rectangle([x - 16, y + 6, x + 17, y + 9], fill=im.getpixel((2, 1)))


def mai_ngoi(d, x0, x1, y0, y1, thut, m):
    """Mái hình thang có hàng ngói."""
    d.polygon([(x0 + thut, y0), (x1 - thut, y0), (x1, y1), (x0, y1)], fill=m, outline=V)
    for y in range(y0 + 3, y1, 4):
        k = (y - y0) / (y1 - y0)
        a, b = x0 + thut * (1 - k) + 2, x1 - thut * (1 - k) - 2
        x = a + ((y // 4) % 2) * 3
        while x < b - 2:
            d.line([x, y, x + 3, y], fill=toi(m, .8))
            x += 6
    d.line([x0 + thut + 1, y0 + 1, x1 - thut - 1, y0 + 1], fill='#ffffff55' if False else toi(m, 1.0))


def cua_so(d, x, y, w, h, sang):
    d.rectangle([x, y, x + w, y + h], fill='#ffe08a' if sang else '#bfe9f7', outline=V)
    d.line([x + w // 2, y, x + w // 2, y + h], fill=V)
    d.line([x, y + h // 2, x + w, y + h // 2], fill=V)


def bong(d, x0, x1, y):
    d.rectangle([x0, y, x1, y + 1], fill='#5f9d4c')


def nha_toan(im, x, y, sang):
    """Lớp học nhỏ, bảng xanh ngoài hiên. (x, y) góc dưới trái, rộng 50."""
    d = ImageDraw.Draw(im)
    bong(d, x - 1, x + 51, y)
    d.rectangle([x + 2, y - 26, x + 47, y], fill='#fdeccb', outline=V)
    for yy in range(y - 21, y, 5):
        d.line([x + 3, yy, x + 46, yy], fill='#f3d9ac')
    mai_ngoi(d, x - 2, x + 51, y - 43, y - 25, 9, '#7c6be0')
    # gác chuông
    d.rectangle([x + 19, y - 53, x + 30, y - 42], fill='#fdeccb', outline=V)
    d.polygon([(x + 16, y - 52), (x + 24, y - 60), (x + 25, y - 60), (x + 33, y - 52)], fill='#7c6be0', outline=V)
    oval(d, x + 24.5, y - 47, 2.5, 2.5, '#ffd95a', '#b9821f')
    # bảng
    d.rectangle([x + 5, y - 20, x + 27, y - 6], fill='#a9713f', outline=V)
    d.rectangle([x + 7, y - 18, x + 25, y - 8], fill='#2f6b52')
    for i in range(-4, 5):
        px(im, [(x + 13 + i, y - 17 + (16 - i * i) // 2)], '#ffffff')
    d.line([x + 20, y - 14, x + 23, y - 14], fill='#ffd95a')
    d.line([x + 20, y - 11, x + 23, y - 11], fill='#f8c6d8')
    # cửa
    d.rectangle([x + 32, y - 18, x + 42, y], fill='#a9713f', outline=V)
    d.rectangle([x + 34, y - 16, x + 40, y - 10], fill='#ffe08a' if sang else '#bfe9f7', outline=V)
    px(im, [(x + 40, y - 6)], '#ffd95a')


def nha_ly(im, x, y, sang):
    """Đài thiên văn mái vòm. Rộng 46."""
    d = ImageDraw.Draw(im)
    bong(d, x, x + 46, y)
    d.rectangle([x + 4, y - 24, x + 42, y], fill='#eaf0fb', outline=V)
    d.rectangle([x + 36, y - 23, x + 41, y - 1], fill='#ccd8ee')
    d.pieslice([x + 1, y - 47, x + 45, y - 3], 180, 360, fill='#4f93d8', outline=V)
    d.pieslice([x + 5, y - 44, x + 30, y - 8], 190, 280, fill='#7fb9ee')
    d.polygon([(x + 22, y - 46), (x + 29, y - 45), (x + 29, y - 26), (x + 22, y - 26)], fill='#24335c', outline=V)
    # ống kính
    d.polygon([(x + 21, y - 38), (x + 38, y - 52), (x + 42, y - 47), (x + 27, y - 33)], fill='#f7c948', outline=V)
    d.line([x + 38, y - 52, x + 43, y - 46], fill=V, width=2)
    d.rectangle([x + 1, y - 26, x + 45, y - 23], fill='#ffffff', outline=V)
    d.rectangle([x + 17, y - 15, x + 27, y], fill='#4f93d8', outline=V)
    px(im, [(x + 25, y - 7)], '#ffd95a')
    cua_so(d, x + 8, y - 18, 6, 7, sang)
    cua_so(d, x + 31, y - 18, 6, 7, sang)


def nha_hoa(im, x, y, sang):
    """Nhà kính thí nghiệm, ống khói hình bình cầu. Rộng 48."""
    d = ImageDraw.Draw(im)
    bong(d, x, x + 48, y)
    k = '#ffeeb0' if sang else '#d4f5ee'
    d.polygon([(x + 2, y), (x + 2, y - 20), (x + 24, y - 38), (x + 46, y - 20), (x + 46, y)], fill=k, outline=V)
    for xx in (13, 24, 35):
        d.line([x + xx, y - 38 + abs(xx - 24) * 18 // 22, x + xx, y], fill='#2f8f86')
    d.line([x + 3, y - 20, x + 45, y - 20], fill='#2f8f86')
    d.line([(x, y - 18), (x + 24, y - 38), (x + 48, y - 18)], fill='#1c7a72', width=3)
    d.rectangle([x + 2, y - 5, x + 46, y], fill='#35a399', outline=V)
    # chậu cây và bình bên trong
    for xx, m in ((7, '#f27baa'), (40, '#ffd95a')):
        tulip(im, x + xx, y - 6, m)
    oval(d, x + 18.5, y - 10, 3.5, 3.5, '#b892f0', V)
    d.rectangle([x + 17, y - 16, x + 20, y - 13], fill='#ffffff', outline=V)
    oval(d, x + 29.5, y - 9, 2.5, 2.5, '#6fd08c', V)
    d.rectangle([x + 28, y - 14, x + 31, y - 11], fill='#ffffff', outline=V)
    # biển bình tam giác trên đỉnh
    d.polygon([(x + 22, y - 49), (x + 26, y - 49), (x + 26, y - 44), (x + 30, y - 36), (x + 18, y - 36), (x + 22, y - 44)], fill='#ffffff', outline=V)
    d.polygon([(x + 21, y - 41), (x + 27, y - 41), (x + 29, y - 37), (x + 19, y - 37)], fill='#f27baa')


def nha_anh(im, x, y, sang):
    """Tiệm sách có mái hiên sọc. Rộng 48."""
    d = ImageDraw.Draw(im)
    bong(d, x, x + 48, y)
    d.rectangle([x + 2, y - 32, x + 46, y], fill='#f9d9cf', outline=V)
    for yy in range(y - 30, y, 4):
        for xx in range(x + 4 + (yy // 4 % 2) * 4, x + 44, 8):
            d.line([xx, yy, xx + 3, yy], fill='#efbfb2')
    d.polygon([(x - 1, y - 31), (x + 4, y - 44), (x + 44, y - 44), (x + 49, y - 31)], fill='#c9466f', outline=V)
    for yy in range(y - 41, y - 32, 4):
        d.line([x + 6, yy, x + 42, yy], fill='#ab3459')
    # biển sách mở
    d.polygon([(x + 12, y - 50), (x + 23, y - 47), (x + 24, y - 47), (x + 35, y - 50), (x + 35, y - 38), (x + 24, y - 35), (x + 23, y - 35), (x + 12, y - 38)], fill='#fffdf5', outline=V)
    d.line([x + 23, y - 47, x + 23, y - 35], fill=V)
    for yy in (46, 43, 40):
        d.line([x + 15, y - yy, x + 20, y - yy + 1], fill='#c9a97c')
        d.line([x + 27, y - yy + 1, x + 32, y - yy], fill='#c9a97c')
    # hiên sọc
    for i in range(6):
        xx = x + 1 + i * 8
        d.rectangle([xx, y - 27, xx + 7, y - 19], fill='#ffffff' if i % 2 else '#f27baa')
        oval(d, xx + 3.5, y - 19, 3.5, 3, '#ffffff' if i % 2 else '#f27baa')
    d.line([x + 1, y - 28, x + 48, y - 28], fill=V)
    d.rectangle([x + 6, y - 14, x + 26, y - 4], fill='#ffe08a' if sang else '#bfe9f7', outline=V)
    for i, (m, c) in enumerate((('#4f93d8', 6), ('#6fd08c', 5), ('#ffb04f', 7), ('#7c6be0', 5), ('#f2698c', 6))):
        d.rectangle([x + 8 + i * 3, y - 5 - c, x + 10 + i * 3, y - 5], fill=m)
    d.rectangle([x + 31, y - 15, x + 41, y], fill='#8a5a3b', outline=V)
    d.rectangle([x + 33, y - 13, x + 39, y - 8], fill='#ffe08a' if sang else '#bfe9f7', outline=V)


def nha_nn(im, x, y, sang):
    """Cổng torii + đèn lồng: cửa đi xa. Rộng 46."""
    d = ImageDraw.Draw(im)
    for xx in (x + 8, x + 33):
        d.rectangle([xx, y - 34, xx + 4, y], fill='#e2574c', outline=V)
        d.rectangle([xx - 1, y - 4, xx + 5, y], fill='#4a4458', outline=V)
    d.rectangle([x + 5, y - 28, x + 40, y - 24], fill='#e2574c', outline=V)
    d.polygon([(x - 1, y - 42), (x + 6, y - 39), (x + 39, y - 39), (x + 46, y - 42), (x + 44, y - 34), (x + 1, y - 34)], fill='#e2574c', outline=V)
    d.line([(x, y - 42), (x + 6, y - 40), (x + 39, y - 40), (x + 45, y - 42)], fill='#4a4458', width=2)
    d.rectangle([x + 20, y - 35, x + 25, y - 26], fill='#ffd95a', outline=V)
    for xx in (x + 10, x + 35):
        oval(d, xx, y - 18, 3, 4, '#fff0a8' if sang else '#ffe9d0', V)


def bien(im, x, y, ve):
    pass


def duong(d, pts, r, m):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = int(max(abs(x1 - x0), abs(y1 - y0)))
        for i in range(n + 1):
            x, y = x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n
            oval(d, x, y, r, r * .62, m)


def dem_hoa(im):
    """Ngả màu đêm: nhân với xanh tím, chừa các điểm sáng (cửa sổ, đèn)."""
    sang = {(255, 224, 138), (255, 238, 176), (255, 240, 168), (255, 217, 90), (247, 201, 72)}
    p = im.load()
    for y in range(im.height):
        for x in range(im.width):
            c = p[x, y][:3]
            if c not in sang:
                p[x, y] = (int(c[0] * .50 + 8), int(c[1] * .56 + 10), int(c[2] * .74 + 34))


def lang(buoi):
    rd = random.Random(7)
    t = buoi == 'toi'
    im = Image.new('RGB', (220, 190), '#a9e0f2')
    d = ImageDraw.Draw(im)
    # đồi xa
    for cx, cy, rx, ry, m in ((30, 60, 70, 34, '#a9d99a'), (190, 62, 80, 36, '#a0d392'), (110, 66, 80, 30, '#93cb84')):
        oval(d, cx, cy, rx, ry, m)
    d.rectangle([0, 58, 220, 190], fill='#8fcf74')
    oval(d, 110, 66, 150, 16, '#8fcf74')
    # vệt cỏ
    for _ in range(70):
        x, y = rd.randrange(220), rd.randrange(66, 190)
        w = rd.randrange(3, 9)
        d.line([x, y, x + w, y], fill=rd.choice(['#9bd87f', '#84c46a']))
    # suối nhỏ và cầu ở giữa
    # đường đất
    g = [([(62, 92), (86, 92), (110, 100), (134, 92), (160, 92)], 6), ([(110, 98), (110, 186)], 7), ([(60, 150), (110, 146), (162, 150)], 6)]
    for pts, r in g:
        duong(d, pts, r + 1.5, '#6fb05a')
    for pts, r in g:
        duong(d, pts, r, '#ead0a0')
    for pts, r in g:
        duong(d, [(x, y + 1) for x, y in pts], r - 3, '#f3e0b8')
    for _ in range(40):
        x, y = rd.randrange(50, 172), rd.randrange(88, 188)
        if im.getpixel((x, y)) in ((243, 224, 184), (234, 208, 160)):
            px(im, [(x, y), (x + 1, y)], '#d6b683')
    cay(im, 110, 76, 'dao')
    cay(im, 20, 84, 'xanh')
    cay(im, 204, 84, 'dao')
    nha_ly(im, 30, 88, t)
    nha_hoa(im, 144, 88, t)
    cay(im, 14, 128, 'dao')
    cay(im, 207, 130, 'xanh')
    nha_toan(im, 20, 146, t)
    nha_anh(im, 152, 146, t)
    nha_nn(im, 87, 184, t)
    # bụi và hoa dại
    for x, y, r, m in ((82, 84, 5, '#f8c6d8'), (139, 84, 5, '#ffffff'), (76, 144, 5, '#ffd95a'), (147, 144, 5, '#f27baa'), (20, 182, 8, '#f8c6d8'), (200, 183, 8, '#ffffff')):
        bui(im, x, y, r, m)
    mau = ['#ffffff', '#f8a9c4', '#ffd95a', '#b892f0', '#ff8f7a']
    n = 0
    while n < 46:
        x, y = rd.randrange(4, 216), rd.randrange(94, 187)
        if im.getpixel((x, y)) in ((143, 207, 116), (155, 216, 127), (132, 196, 106)) and im.getpixel((x, min(189, y + 2))) != (234, 208, 160):
            rd.choice([lambda: hoanho(im, x, y, rd.choice(mau)), lambda: co(im, x, y)])()
            n += 1
    if t:
        dem_hoa(im)
        # trời đêm
        p = im.load()
        nen = p[0, 0]
        for y in range(80):
            for x in range(220):
                if p[x, y] == nen:
                    p[x, y] = tuple(int(TROI['toi'][i:i + 2], 16) for i in (1, 3, 5))
        tr = tuple(int(TROI['toi'][i:i + 2], 16) for i in (1, 3, 5))
        for _ in range(34):
            x, y = rd.randrange(220), rd.randrange(30)
            if p[x, y] == tr:
                px(im, [(x, y)], rd.choice(['#fff6d6', '#9aa5d8']))
        d = ImageDraw.Draw(im)
        oval(d, 110, 14, 8, 8, '#f4ebc0')
        oval(d, 113, 12, 6, 6, TROI['toi'])
        may(im, 38, 14, True)
        may(im, 182, 10, True)
    else:
        may(im, 34, 12, False)
        may(im, 186, 10, False)
        oval(d, 108, 12, 8, 8, '#ffd95a')
        oval(d, 106, 10, 5, 5, '#ffe68f')
    im.save(f'{OUT}/lang_{buoi}.png')
    return im


# ---------- dải cảnh học 220x46: pet đứng quanh x=46, cư dân quanh x=182, bàn việc ở giữa ----------
def canh(mon, buoi):
    t = buoi == 'toi'
    im = Image.new('RGB', (220, 46), '#000000')
    d = ImageDraw.Draw(im)

    def san(tuong, tuong2, go):
        d.rectangle([0, 0, 220, 38], fill=tuong)
        for x in range(0, 220, 12):
            d.rectangle([x, 0, x + 5, 38], fill=tuong2)
        d.rectangle([0, 37, 220, 46], fill=go)
        d.line([0, 37, 220, 37], fill=toi(go, .75))
        for x in range(8, 220, 26):
            d.line([x, 38, x - 4, 46], fill=toi(go, .88))

    def so(x, y):
        d.rectangle([x, y, x + 20, y + 18], fill=TROI['toi'] if t else '#bfe9f7', outline=V)
        if t:
            px(im, [(x + 4, y + 4), (x + 14, y + 8), (x + 7, y + 12)], '#fff6d6')
        else:
            d.rectangle([x + 1, y + 13, x + 19, y + 17], fill='#8fcf74')
            d.rectangle([x + 4, y + 12, x + 12, y + 13], fill='#8fcf74')
            d.rectangle([x, y + 18, x + 20, y + 18], fill=V)
        d.line([x + 10, y, x + 10, y + 18], fill=V)
        d.rectangle([x - 2, y + 18, x + 22, y + 21], fill='#a9713f', outline=V)
        for i, m in enumerate(('#f2698c', '#ffd95a', '#ffffff')):
            hoa(im, x + 4 + i * 6, y + 18, m, '#ffd95a' if m != '#ffd95a' else '#ff8f7a', 1)

    def chau(x, y, m):
        tulip(im, x, y - 6, m)
        tulip(im, x - 4, y - 5, m)
        tulip(im, x + 4, y - 5, m)
        d.polygon([(x - 5, y - 6), (x + 5, y - 6), (x + 4, y), (x - 4, y)], fill='#d98440', outline=V)

    if mon == 'toan':
        san('#e6e0fa', '#ded7f6', '#d8a871')
        so(12, 8)
        d.rectangle([66, 3, 134, 31], fill='#a9713f', outline=V)
        d.rectangle([68, 5, 132, 29], fill='#2f6b52')
        d.rectangle([74, 32, 126, 34], fill='#c98f5e', outline=V)
        px(im, [(80, 31), (81, 31), (90, 31), (91, 31), (92, 31)], '#ffffff')
        chau(150, 41, '#f2698c')
        chau(206, 41, '#ffd95a')
    elif mon == 'ly':
        d.rectangle([0, 0, 220, 46], fill=TROI['toi'])
        r = random.Random(3)
        for _ in range(60):
            px(im, [(r.randrange(220), r.randrange(34))], r.choice(['#fff6d6', '#9aa5d8', '#6f7ab8']))
        oval(d, 150, 11, 8, 8, '#f4ebc0')
        oval(d, 147, 9, 2, 2, '#dccf98')
        oval(d, 153, 13, 1, 1, '#dccf98')
        oval(d, 112, 12, 5, 5, '#f0a66b')
        d.ellipse([102, 10, 122, 14], outline='#ffe0a8')
        d.rectangle([109, 8, 115, 10], fill='#f0a66b')
        oval(d, 60, 62, 120, 26, '#3d6a52')
        oval(d, 180, 64, 110, 26, '#355f4b')
        d.rectangle([0, 40, 220, 46], fill='#3d6a52')
        # kính thiên văn
        d.line([72, 26, 64, 42], fill=V, width=2)
        d.line([72, 26, 72, 42], fill=V, width=2)
        d.line([72, 26, 80, 42], fill=V, width=2)
        d.polygon([(60, 25), (88, 9), (92, 15), (64, 30)], fill='#f7c948', outline=V)
        d.polygon([(86, 8), (91, 5), (96, 15), (92, 18)], fill='#ffe08a', outline=V)
        d.polygon([(57, 26), (60, 24), (64, 30), (61, 32)], fill='#4f93d8', outline=V)
        for x, m in ((104, '#f8c6d8'), (128, '#ffffff'), (142, '#b892f0'), (156, '#f8c6d8'), (14, '#ffffff'), (24, '#b892f0')):
            hoa(im, x, 44, m)
    elif mon == 'hoa':
        san('#dff5ee', '#d3efe6', '#b9d6c8')
        so(12, 8)
        d.rectangle([140, 8, 164, 10], fill='#a9713f', outline=V)
        for x, m in ((143, '#f2698c'), (150, '#6fd08c'), (157, '#ffd95a')):
            d.rectangle([x, 2, x + 4, 8], fill='#ffffff', outline=V)
            d.rectangle([x + 1, 5, x + 3, 7], fill=m)
        # bàn
        d.rectangle([66, 28, 134, 32], fill='#fdeccb', outline=V)
        for x in (70, 128):
            d.rectangle([x, 32, x + 2, 43], fill='#a9713f', outline=V)
        # bình tam giác
        d.polygon([(76, 8), (82, 8), (82, 15), (89, 28), (69, 28), (76, 15)], fill='#ffffff', outline=V)
        d.polygon([(74, 20), (84, 20), (88, 27), (70, 27)], fill='#b892f0')
        # ống nối + bình cầu
        d.line([(82, 10), (96, 10), (100, 16)], fill='#7fb9ee', width=2)
        oval(d, 102, 21, 7, 7, '#ffffff', V)
        d.pieslice([96, 15, 108, 27], 0, 180, fill='#6fd08c')
        d.rectangle([100, 11, 104, 15], fill='#ffffff', outline=V)
        # giá ống nghiệm
        d.rectangle([114, 20, 131, 22], fill='#c98f5e', outline=V)
        for x, m in ((116, '#f2698c'), (121, '#ffd95a'), (126, '#4f93d8')):
            d.rectangle([x, 15, x + 3, 27], fill='#ffffff', outline=V)
            d.rectangle([x + 1, 21, x + 2, 26], fill=m)
        chau(150, 41, '#b892f0')
        chau(206, 41, '#f2698c')
    elif mon == 'anh':
        san('#fbe3da', '#f7d9ce', '#c98f5e')
        # kệ sách lớn
        d.rectangle([66, 1, 134, 38], fill='#a9713f', outline=V)
        r = random.Random(5)
        for y in (12, 24, 36):
            d.rectangle([68, y - 10, 132, y], fill='#6f4628')
            x = 69
            while x < 128:
                w, h = r.choice([2, 3, 3]), r.randrange(6, 10)
                m = r.choice(['#4f93d8', '#6fd08c', '#ffb04f', '#7c6be0', '#f2698c', '#fdeccb', '#35a399'])
                d.rectangle([x, y - h, x + w, y - 1], fill=m)
                d.line([x + w, y - h, x + w, y - 1], fill=toi(m, .75))
                x += w + 1 + (r.random() < .12) * 4
            d.line([66, y, 134, y], fill=V)
        so(12, 8)
        # đèn cây
        d.line([152, 12, 152, 42], fill=V, width=2)
        d.polygon([(146, 14), (149, 5), (155, 5), (158, 14)], fill='#ffe08a', outline=V)
        d.rectangle([148, 41, 156, 43], fill=V)
        chau(206, 41, '#f2698c')
    else:
        d.rectangle([0, 0, 220, 46], fill=TROI['toi'] if t else '#fbd3dc')
        if t:
            r = random.Random(4)
            for _ in range(30):
                px(im, [(r.randrange(220), r.randrange(26))], '#fff6d6')
        oval(d, 100, 18, 13, 13, '#f6887c' if not t else '#f4ebc0')
        # núi tuyết
        d.polygon([(64, 40), (100, 10), (136, 40)], fill='#8d9bd0')
        d.polygon([(89, 19), (100, 10), (111, 19), (106, 22), (103, 18), (98, 23), (95, 18)], fill='#ffffff')
        oval(d, 60, 64, 130, 28, '#8fcf74' if not t else '#3d6a52')
        oval(d, 190, 64, 120, 26, '#84c46a' if not t else '#355f4b')
        d.rectangle([0, 41, 220, 46], fill='#84c46a' if not t else '#3d6a52')
        # nhà gỗ Đức
        d.rectangle([138, 22, 160, 40], fill='#fdeccb', outline=V)
        d.polygon([(135, 23), (149, 8), (163, 23)], fill='#b5543f', outline=V)
        d.line([138, 31, 160, 31], fill=V)
        d.line([140, 40, 148, 31], fill=V)
        d.line([158, 40, 150, 31], fill=V)
        d.rectangle([146, 24, 152, 29], fill='#ffe08a', outline=V)
        # đồng hồ London
        d.rectangle([118, 14, 125, 41], fill='#e0c08a', outline=V)
        d.polygon([(117, 14), (121, 3), (122, 3), (126, 14)], fill='#4f6f8f', outline=V)
        oval(d, 121.5, 19, 2.5, 2.5, '#ffffff', V)
        # đèn lồng + anh đào
        cay(im, 18, 43, 'dao')
        for x in (72, 84, 96):
            d.line([x, 0, x, 5], fill=V)
            oval(d, x, 8, 3.5, 4, '#ff8f7a', V)
            d.line([x - 2, 8, x + 2, 8], fill='#ffe0a8')
        for x, m in ((104, '#ffffff'), (206, '#f2698c'), (74, '#ffd95a')):
            hoa(im, x, 44, m)
    im.save(f'{OUT}/canh_{mon}_{buoi}.png')
    return im


def vien():
    """Dải hoa lá nền trong, lặp ngang 110x22."""
    im = Image.new('RGBA', (220, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    rd = random.Random(11)
    rgb = Image.new('RGB', (220, 24), '#ff00ff')
    dd = ImageDraw.Draw(rgb)
    dd.rectangle([0, 18, 220, 24], fill='#7cc064')
    for x in range(0, 220, 2):
        h = rd.randrange(1, 5)
        dd.line([x, 18 - h, x, 18], fill=rd.choice(['#7cc064', '#69ae55', '#8fcf74']))
    for x in range(6, 220, 13):
        k = rd.randrange(4)
        m = rd.choice(['#f2698c', '#ffd95a', '#ffffff', '#b892f0', '#ff8f7a'])
        if k == 0:
            tulip(rgb, x, 20, m)
        elif k == 1:
            hoa(rgb, x, 21, m, '#ffd95a' if m != '#ffd95a' else '#ff8f7a', rd.randrange(4, 8))
        elif k == 2:
            bui(rgb, x, 19, 5, m)
        else:
            hoanho(rgb, x, 20, m)
    for y in range(24):
        for x in range(220):
            c = rgb.getpixel((x, y))
            if c != (255, 0, 255):
                im.putpixel((x, y), c + (255,))
    im.save(f'{OUT}/vien.png')
    return im


if __name__ == '__main__':
    import sys
    os.makedirs(OUT, exist_ok=True)
    a, b = lang('ngay'), lang('toi')
    cs = [canh(m, k) for m in ('toan', 'ly', 'hoa', 'anh', 'nn') for k in ('ngay', 'toi')]
    v = vien()
    if len(sys.argv) > 1:
        x = Image.new('RGB', (450, 190 + 5 * 50 + 26), '#fffdf5')
        x.paste(a, (0, 0))
        x.paste(b, (228, 0))
        for i, c in enumerate(cs):
            x.paste(c, ((i % 2) * 228, 194 + i // 2 * 50))
        x.paste(v, (0, 446), v)
        x.resize((x.width * 4, x.height * 4), 0).save(sys.argv[1])
