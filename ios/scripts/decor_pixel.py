"""Decor cả màn cho Vườn pixel -> On/Resources/Vuon. Chạy ở ios/: python scripts/decor_pixel.py [xem.png]
dong_{ngay,toi}: bờ ao phía nam làng 220x150 (nối liền dưới bản đồ, đáy tan dần).
nen_{ngay,toi}: gạch cỏ 96x96 lặp, nhạt để chữ vẫn dễ đọc. chan_{ngay,toi}: dải bụi hoa đáy màn 220x60, nền trong.
"""
import math
import random
import sys
from PIL import Image, ImageDraw
from vuon_pixel import OUT, V, bui, cay, co, dem_hoa, duong, hoa, hoanho, oval, px, tulip

GIAY = {'ngay': '#e4f3d3', 'toi': '#1b2a30'}


def nam(im, x, y, r, m):
    """Nấm chấm bi, gốc (x, y)."""
    d = ImageDraw.Draw(im)
    d.rectangle([x - 1, y - 4, x + 1, y], fill='#fff3df', outline=None)
    d.pieslice([x - r, y - 4 - r, x + r, y - 4 + r], 180, 360, fill=m, outline=V)
    px(im, [(x - 2, y - 6), (x + 2, y - 7), (x, y - 5)], '#ffffff')


def dong(buoi):
    t = buoi == 'toi'
    rd = random.Random(21)
    W, H = 220, 150
    im = Image.new('RGB', (W, H), '#8fcf74')
    d = ImageDraw.Draw(im)
    for _ in range(60):
        x, y, w = rd.randrange(W), rd.randrange(H), rd.randrange(3, 9)
        d.line([x, y, x + w, y], fill=rd.choice(['#9bd87f', '#84c46a']))
    # đường từ cổng xuống, rẽ phải ra chỗ dã ngoại
    pts = [(110, -4), (110, 30), (134, 52), (168, 60)]
    for r, m, dy in ((8.5, '#6fb05a', 0), (7, '#ead0a0', 0), (4, '#f3e0b8', 1)):
        duong(d, [(x, y + dy) for x, y in pts], r, m)
    # ao
    for rx, ry, m in ((50, 27, '#6fb05a'), (48, 25, '#e6cf9c'), (45, 22, '#4fa3cf'), (43, 20, '#6ec0e4'), (34, 14, '#86d2ef')):
        oval(d, 52, 42, rx, ry, m)
    for x, y, w in ((30, 34, 7), (58, 31, 9), (70, 46, 6), (36, 52, 8), (50, 42, 5)):
        d.line([x, y, x + w, y], fill='#c9f0fb')
    for x, y in ((24, 44), (76, 38), (64, 54)):  # lá súng
        oval(d, x, y, 5, 3, '#3f8a44')
        oval(d, x, y - 1, 4, 2, '#6cc05f')
        d.line([x, y - 1, x + 5, y - 2], fill='#6ec0e4')
    hoanho(im, 23, 41, '#f8a9c4')
    hoanho(im, 63, 51, '#ffffff')
    for x, y in ((8, 30), (10, 28), (13, 31), (94, 26), (97, 29)):  # cỏ lau
        d.line([x, y - 12, x, y], fill='#3f8a44')
        d.rectangle([x - 1, y - 16, x, y - 11], fill='#8a5a3b')
    # cầu gỗ nhỏ bắc ra ao
    d.rectangle([84, 40, 104, 47], fill='#b07a4c', outline=V)
    for x in range(88, 104, 4):
        d.line([x, 41, x, 46], fill='#8a5a3b')
    for x in (84, 95):
        d.rectangle([x, 47, x + 1, 51], fill='#7a4b31')
    # thảm dã ngoại
    for j in range(16):
        for i in range(34):
            k = (i // 4 + j // 4) % 2
            px(im, [(166 + i - j // 3, 44 + j)], '#ffffff' if k else '#f27b86')
    d.rectangle([172, 43, 182, 50], fill='#c08a52', outline=V)
    d.arc([173, 37, 181, 48], 180, 360, fill=V)
    oval(d, 191, 52, 4, 2, '#ffffff', V)
    px(im, [(190, 51), (191, 50), (192, 51), (191, 51)], '#ff5d5d')
    # lửa trại
    d.line([146, 34, 156, 38], fill='#7a4b31', width=2)
    d.line([156, 34, 146, 38], fill='#7a4b31', width=2)
    for x in (143, 147, 151, 155, 159):
        oval(d, x, 39, 2, 1, '#a7a9b5', '#7b7d8a')
    # cây, bụi, nấm, hoa
    cay(im, 206, 34, 'dao')
    cay(im, 12, 78, 'dao')
    cay(im, 208, 92, 'xanh')
    cay(im, 174, 33, 'xanh')
    for x, y, r, m in ((98, 64, 5, '#f8c6d8'), (186, 74, 6, '#ffd95a'), (40, 78, 6, '#ffffff')):
        bui(im, x, y, r, m)
    nam(im, 132, 74, 5, '#e8554f')
    nam(im, 140, 76, 3, '#f0a04b')
    nam(im, 28, 84, 4, '#e8554f')
    for x, y, m in ((70, 74, '#f27baa'), (78, 77, '#ffffff'), (152, 72, '#b892f0'), (160, 76, '#ff8f7a'), (112, 78, '#f8a9c4')):
        hoa(im, x, y, m)
    for x, y, m in ((58, 76, '#ff6f91'), (64, 78, '#ffd95a'), (170, 78, '#f27baa')):
        tulip(im, x, y, m)
    if t:
        dem_hoa(im)
    # đáy tan dần bằng ô vuông trong suốt: hợp mọi màu giấy (trời tối mà app sáng vẫn khớp)
    im = im.convert('RGBA')
    bayer = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
    for y in range(84, H):
        k = (y - 84) / (H - 12 - 84)
        for x in range(W):
            if k * 16 > bayer[y % 4][x % 4]:
                im.putpixel((x, y), (0, 0, 0, 0))
    im.save(f'{OUT}/dong_{buoi}.png')
    return im


def nen(buoi):
    t = buoi == 'toi'
    rd = random.Random(5)
    N = 96
    im = Image.new('RGB', (N, N), GIAY[buoi])
    nhat, dam = ('#20323a', '#273b43') if t else ('#d8ecc3', '#cbe4b2')
    hoam = ['#3a4468', '#4a3d5c', '#4a4a3c'] if t else ['#fbdbe3', '#fff3c4', '#e6dcf5']

    def cham(x, y, m):
        px(im, [(x % N, y % N)], m)
    vt = []
    while len(vt) < 17:  # rải đều, không dính nhau
        x, y = rd.randrange(N), rd.randrange(N)
        if all(min(abs(x - a), N - abs(x - a)) + min(abs(y - b), N - abs(y - b)) > 18 for a, b in vt):
            vt.append((x, y))
    for i, (x, y) in enumerate(vt):
        k = i % 4
        if k == 0:
            for a, b in ((0, -1), (-1, 0), (1, 0), (0, 1)):
                cham(x + a, y + b, hoam[i // 4 % 3])
            cham(x, y, '#5a5a3c' if t else '#f3d98c')
        elif k in (1, 2):
            for a, b in ((0, 0), (-1, -1), (-2, -2), (1, -1), (2, -2), (0, -1), (0, -2)):
                cham(x + a, y + b, dam)
        else:
            for a in range(5):
                cham(x + a, y, nhat)
            for a in range(3):
                cham(x + 3 + a, y + 2, nhat)
    im.save(f'{OUT}/nen_{buoi}.png')
    return im


def chan(buoi):
    rd = random.Random(11)
    W, H = 220, 60
    KEY = (255, 0, 255)
    im = Image.new('RGB', (W, H), KEY)
    d = ImageDraw.Draw(im)
    # đồi cỏ lượn, liền mép trái phải
    for x in range(W):
        y = 40 + round(3 * math.sin(x / W * 4 * math.pi) + 2 * math.sin(x / W * 10 * math.pi))
        d.line([x, y, x, H], fill='#8fcf74')
        px(im, [(x, y)], '#6fb05a')
        if x % 5 == 0:
            px(im, [(x, y - 1), (x + 1, y - 2)], '#6fb05a')
    # hàng rào trắng ở giữa
    for x in range(72, 150, 9):
        d.rectangle([x, 28, x + 3, 46], fill='#fffaf0', outline=V)
        px(im, [(x + 1, 27), (x + 2, 27)], V)
    for y in (33, 40):
        d.rectangle([70, y, 152, y + 1], fill='#fffaf0')
        d.line([70, y + 2, 152, y + 2], fill='#d9c7ab')
    cay(im, 18, 50, 'dao')
    cay(im, 203, 51, 'xanh')
    for x, y, r, m in ((42, 48, 8, '#f8c6d8'), (176, 49, 8, '#ffffff'), (2, 56, 8, '#ffd95a'), (218, 57, 7, '#f27baa'), (112, 54, 6, '#ffffff')):
        bui(im, x, y, r, m)
    nam(im, 58, 55, 5, '#e8554f')
    nam(im, 65, 57, 3, '#f0a04b')
    mau = ['#ff6f91', '#ffd95a', '#b892f0', '#ffffff', '#ff8f7a', '#f8a9c4']
    for i, x in enumerate(list(range(76, 106, 6)) + list(range(122, 170, 6)) + [28, 34, 188, 194]):
        (tulip if i % 2 else hoa)(im, x, rd.randrange(51, 58), mau[i % 6])
    for _ in range(24):
        co(im, rd.randrange(W), rd.randrange(48, 60))
    mat = Image.new('L', (W, H), 0)
    for y in range(H):
        for x in range(W):
            if im.getpixel((x, y)) != KEY:
                mat.putpixel((x, y), 255)
    if buoi == 'toi':
        dem_hoa(im)
    im = im.convert('RGBA')
    im.putalpha(mat)
    im.save(f'{OUT}/chan_{buoi}.png')
    return im


if __name__ == '__main__':
    ds = {}
    for b in ('ngay', 'toi'):
        ds[b] = dong(b), nen(b), chan(b)
    if len(sys.argv) > 1:
        x = Image.new('RGB', (440, 430))
        for i, b in enumerate(('ngay', 'toi')):
            dg, n, c = ds[b]
            for yy in range(0, 430, 96):
                for xx in range(0, 220, 96):
                    x.paste(n.crop((0, 0, min(96, 220 - xx), 96)), (i * 220 + xx, yy))
            x.paste(Image.open(f'{OUT}/lang_{b}.png').convert('RGB'), (i * 220, 0))
            x.paste(dg, (i * 220, 190), dg)
            x.paste(c, (i * 220, 370), c)
        x.resize((x.width * 2, x.height * 2), 0).save(sys.argv[1])
