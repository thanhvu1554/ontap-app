"""Sinh sprite pixel của pet (lưới 32x40) -> On/Design/PetPixel.swift. Chạy ở ios/: python scripts/pet_pixel.py [anh_xem_truoc.png]
Ký hiệu màu: o viền lông, b lông, s bóng, h sáng, w bụng, d hoa văn; các chữ khác là màu cố định (MAU).
"""
import sys

W, H = 32, 40
MAU = {'k': '2A2233', 'W': 'FFFFFF', 'p': 'F29AA6', 'P': 'D9667A', 'n': 'E8707E', 'r': 'D8433B', 'R': 'A82D33',
       'y': 'F7C948', 'Y': 'CF8F22', 'g': '6BBF59', 'G': '3E8A43', 'u': '3F86DB', 'U': '285CA6', 'q': 'F2698C', 'Q': 'B93D66',
       'c': '4B5080', 'C': '343860', 'f': 'F0A030', 'F': 'B96D18', 'm': '8C2F45', 'l': 'DCEBFA', 'e': 'E9E4EE', 'v': 'B892F0'}
LONG = {  # o viền, b, s, h, w, d
    'cam': ('8A4B22', 'F2A356', 'D98440', 'FFC382', 'FFEFD6', 'C46F2E'),
    'kem': ('8F8377', 'F8F1E6', 'E0D4C5', 'FFFFFF', 'FFFFFF', 'CDBBA6'),
    'nau': ('54351F', 'A9774F', '8A5C39', 'C79669', 'EBD3B4', '6F4628'),
    'khoi': ('262A3B', '636A82', '4C5269', '848BA3', 'E4E7F0', '3B4055'),
    'hong': ('9C4A62', 'F5B5C5', 'E093A8', 'FFD5DF', 'FFF2F4', 'D57C95'),
    'tim': ('40376F', '9288CF', '7469B3', 'B4ABE6', 'ECE8FB', '5C5199'),
    'xanh': ('2E5E4A', '7FC0A0', '609F82', 'A7DCC1', 'F0FBF3', '4A8469'),
    'troi': ('2B4F7C', '84B7EA', '6496CE', 'B0D4F7', 'EEF6FE', '4C7CB5'),
}


def rong():
    return [['.'] * W for _ in range(H)]


def sel(cx, cy, rx, ry, n=2.0):
    return {(x, y) for x in range(W) for y in range(H) if abs((x - cx) / rx) ** n + abs((y - cy) / ry) ** n <= 1}


def poly(pts):
    s = set()
    for y in range(H):
        for x in range(W):
            px, py, ins = x + .5, y + .5, False
            j = len(pts) - 1
            for i in range(len(pts)):
                (xi, yi), (xj, yj) = pts[i], pts[j]
                if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi:
                    ins = not ins
                j = i
            if ins:
                s.add((x, y))
    return s


def rect(x0, y0, x1, y1):
    return {(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)}


def guong(s):
    return s | {(W - 1 - x, y) for x, y in s}


def mep(s):
    return {(x, y) for x, y in s if any((x + a, y + b) not in s for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))}


def to(g, s, ch):
    for x, y in s:
        if 0 <= x < W and 0 <= y < H:
            g[y][x] = ch


def khoi(g, s, nen, vien):
    to(g, s, nen)
    to(g, mep(s), vien)


def nguoc(s, dx=0, dy=0):
    return {(x + dx, y + dy) for x, y in s}


# ---------- thân và đầu ----------
DAU = sel(15.5, 21.5, 12.2, 8.7, 2.5)
THAN = sel(15.5, 33, 8.2, 6.2, 2.4)


def ve_than(loai, khung):
    g = rong()
    if loai == 'meo':
        d = [(23, 36), (24, 36), (25, 36), (26, 35), (27, 34), (27, 33), (27, 32), (28, 31)] if khung == 0 else \
            [(23, 36), (24, 36), (25, 35), (26, 34), (26, 33), (25, 32), (25, 31), (24, 30)]
        s = set()
        for x, y in d:
            s |= rect(x, y, x + 1, y + 1)
        v = {(x + a, y + b) for x, y in s for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))}
        to(g, v, 'o')
        to(g, s, 'b')
        x, y = d[-1]
        to(g, rect(x, y, x + 1, y), 'd')
    elif loai == 'tho':
        khoi(g, sel(24.5 + khung * .5, 34, 3, 3), 'w', 'o')
    elif loai == 'gau':
        khoi(g, sel(24, 35, 2.4, 2.4), 'b', 'o')
    elif loai == 'cao':
        d = sel(26.5, 32.5 - khung, 4, 4.6, 2.2)
        khoi(g, d, 'b', 'o')
        to(g, (sel(27.5, 29 - khung, 3.2, 2.2) & d) - mep(d), 'w')
    elif loai == 'chuot':
        khoi(g, sel(23.8, 36, 1.6, 1.6), 'p', 'o')
    khoi(g, THAN, 'b', 'o')
    trong = THAN - mep(THAN)
    to(g, {(x, y) for x, y in trong if y <= 30}, 's')
    to(g, {(x, y) for x, y in trong if x >= 21}, 's')
    to(g, sel(15.5, 35, 4.6, 4.2) & trong, 'w')
    # tay
    for t in (rect(9, 31, 9, 34) | {(10, 35), (11, 34)},):
        to(g, guong(t), 'o')
    if loai == 'cu':
        to(g, guong(rect(8, 31, 9, 34)), 's')
        to(g, {(14, 33), (17, 33), (13, 35), (16, 35), (18, 35), (15, 33 + 4)}, 'd')
    # chân
    ch = sel(11.5, 37.5, 3.4, 1.9, 2.4)
    ch = guong(ch)
    khoi(g, ch, 'b' if loai != 'cu' else 'f', 'o' if loai != 'cu' else 'F')
    return g


def ve_dau(loai):
    g = rong()
    if loai == 'meo':
        t = guong(poly([(4, 19), (4, 8), (5, 6.5), (7, 7), (14, 14)]))
        khoi(g, t, 'b', 'o')
        to(g, guong(poly([(6, 14), (6, 9.5), (10, 13.5), (8, 16)])), 'p')
    elif loai == 'tho':
        t = guong(sel(9.5, 8, 3.2, 8.2, 2.3))
        khoi(g, t, 'b', 'o')
        to(g, guong(sel(9.5, 8.5, 1.1, 5.5)), 'p')
    elif loai == 'gau':
        t = guong(sel(6.5, 14, 3.9, 3.9))
        khoi(g, t, 'b', 'o')
        to(g, guong(sel(6.5, 14, 1.8, 1.8)), 'p')
    elif loai == 'cao':
        t = guong(poly([(3, 20), (2, 6), (4, 5.5), (14, 14)]))
        khoi(g, t, 'b', 'o')
        to(g, guong(poly([(5, 15), (4, 9), (9.5, 14), (7, 17)])), 'w')
        to(g, guong({(2, 6), (3, 6), (3, 7), (4, 7), (3, 8)}), 'k')
    elif loai == 'ech':
        t = guong(sel(8.5, 13.5, 4.6, 4.6))
        khoi(g, t, 'b', 'o')
    elif loai == 'chuot':
        t = guong(sel(7.5, 13.2, 3.1, 3.1))
        khoi(g, t, 'b', 'o')
        to(g, guong(sel(7.5, 13.4, 1.4, 1.4)), 'p')
    else:
        t = guong(poly([(4, 20), (3, 10), (5, 10), (12, 15)]))
        khoi(g, t, 'b', 'o')
    khoi(g, DAU, 'b', 'o')
    if loai == 'ech':   # hai u mắt liền vào đầu
        to(g, guong(sel(8.5, 14.5, 3.6, 4)), 'b')
    tr = DAU - mep(DAU)
    phong = sel(14.6, 20.2, 12.0, 8.8, 2.5)
    to(g, tr - phong, 's')
    to(g, sel(9.5, 16, 2.6, 1.1) & tr, 'h')
    to(g, {(6, 18), (6, 19)} & tr, 'h')
    return g


# ---------- mặt ----------
def ve_mat(loai, kieu):
    """kieu: mo, nham, cuoi, an"""
    g = rong()
    if loai == 'cu':
        s = guong(sel(10.5, 22, 4.4, 4.4))
        khoi(g, s, 'w', 's')
    if kieu == 'mo':
        e = rect(9, 20, 11, 23)
        to(g, guong(e), 'k')
        to(g, {(10, 21), (21, 21)}, 'W')
        to(g, {(9, 23), (10, 23), (11, 23), (20, 23), (21, 23), (22, 23)}, 'C')
    elif kieu == 'nham':
        to(g, guong({(8, 22), (9, 23), (10, 23), (11, 23), (12, 22)}), 'k')
    else:
        to(g, guong({(8, 23), (9, 22), (10, 21), (11, 22), (12, 23)}), 'k')
    if loai == 'ech':
        cu = [h[:] for h in g]
        g = rong()
        to(g, guong(sel(8.5, 13.5, 3.2, 3.2)), 'W')
        for y in range(H):
            for x in range(W):
                if cu[y][x] in 'kC' and y >= 8:
                    g[y - 8][x - 1 if x < 16 else x + 1] = 'k'
        if kieu != 'mo':
            to(g, guong(sel(8.5, 13.5, 3.2, 3.2)), 'b')
            for y in range(H):
                for x in range(W):
                    if cu[y][x] == 'k':
                        g[y - 8][x - 1 if x < 16 else x + 1] = 'k'
        else:
            to(g, {(9, 13), (22, 13)}, 'W')
    if loai != 'cu':
        to(g, guong(rect(6, 24, 8, 25)), 'p')
    else:
        to(g, guong(rect(6, 26, 7, 26)), 'p')
    if loai == 'cu':
        khoi(g, {(14, 23), (15, 23), (16, 23), (17, 23), (14, 24), (15, 24), (16, 24), (17, 24), (15, 25), (16, 25)}, 'f', 'f')
        to(g, {(14, 24), (17, 24), (15, 25), (16, 25)}, 'F')
        if kieu == 'an':
            to(g, {(15, 26), (16, 26)}, 'm')
        return g
    if loai == 'gau':
        s = sel(15.5, 25, 3.6, 2.7)
        to(g, s, 'w')
    if loai == 'cao':
        to(g, (guong(sel(8, 27, 5, 3.4)) | sel(15.5, 27.5, 5, 2.6)) & (DAU - mep(DAU)), 'w')
        to(g, guong(rect(6, 24, 8, 25)), 'p')
    if loai == 'chuot':
        to(g, (guong(sel(8.5, 26, 4.6, 3.8)) | sel(15.5, 26, 4, 3)) & (DAU - mep(DAU)), 'w')
        to(g, guong(sel(7.5, 25.5, 2, 1.4)), 'p')
    if loai == 'ech':
        to(g, sel(15.5, 28, 8, 2.2) & (DAU - mep(DAU)), 'w')
        if kieu == 'an':
            to(g, rect(12, 25, 19, 26) | rect(13, 27, 18, 27), 'm')
        else:
            to(g, rect(11, 25, 20, 25) | guong({(10, 24)}), 'o')
        to(g, guong({(14, 22)}), 'o')
        return g
    mui = 'n' if loai in ('tho', 'meo') else 'k'
    to(g, {(15, 23), (16, 23)} | ({(14, 23), (17, 23), (15, 24), (16, 24)} if loai == 'gau' else set()), mui)
    if kieu == 'an':
        to(g, rect(14, 25, 17, 26) | rect(15, 27, 16, 27), 'm')
        to(g, {(15, 27), (16, 27)}, 'n')
    else:
        to(g, {(15, 24), (16, 24)}, mui if loai == 'gau' else 'k')
        to(g, guong({(13, 25), (14, 26), (15, 25)}) if loai != 'gau' else guong({(14, 26), (15, 26)}), 'k')
    if loai == 'tho' and kieu != 'an':
        to(g, {(15, 26), (16, 26)}, 'W')
    if loai == 'meo':
        to(g, guong({(2, 22), (3, 22), (4, 23), (2, 26), (3, 26), (4, 25)}), 'o')
    return g


# ---------- hoa văn (chỉ vẽ lên lông) ----------
def ve_hoa(kieu):
    g = rong()
    tr = DAU - mep(DAU)
    if kieu == 'van':
        to(g, (rect(15, 13, 16, 17) | guong(rect(12, 13, 12, 16)) | guong(rect(4, 20, 6, 20) | rect(4, 22, 5, 22))) & tr, 'd')
    elif kieu == 'mang':
        to(g, (poly([(16, 10), (30, 10), (30, 30), (23, 27), (18, 24), (18, 18)])) & tr, 'd')
    elif kieu == 'matNa':
        to(g, (sel(15.5, 27, 8.5, 5.5) | rect(14, 16, 17, 22) | rect(15, 14, 16, 16)) & tr, 'w')
    return g


# ---------- đồ ----------
def ve_doi(kieu):
    g = rong()
    if kieu == 'mam':
        to(g, rect(15, 9, 16, 14), 'G')
        khoi(g, guong(poly([(15, 10), (9, 9), (6, 5), (6, 3), (11, 4), (15, 8)])), 'g', 'G')
    elif kieu == 'no':
        khoi(g, poly([(19, 9), (20, 8), (24, 11), (24, 14), (20, 17), (19, 16)]), 'q', 'Q')
        khoi(g, poly([(31, 9), (30, 8), (26, 11), (26, 14), (30, 17), (31, 16)]), 'q', 'Q')
        khoi(g, rect(23, 11, 26, 14), 'q', 'Q')
    elif kieu == 'len':
        khoi(g, sel(15.5, 13.5, 9.8, 8.5) & rect(0, 0, 31, 13), 'r', 'R')
        to(g, {(x, y) for x in (9, 13, 18, 22) for y in range(8, 12)}, 'R')
        khoi(g, sel(15.5, 4.5, 3, 3), 'W', 'e')
        khoi(g, rect(5, 12, 26, 15) - {(5, 12), (26, 12), (5, 15), (26, 15)}, 'W', 'e')
        to(g, {(x, y) for x in range(7, 26, 3) for y in (13, 14)}, 'e')
    elif kieu == 'cuNhan':
        khoi(g, rect(8, 10, 23, 14), 'C', 'k')
        khoi(g, poly([(16, 2), (31, 7.5), (16, 13), (1, 7.5)]), 'c', 'k')
        to(g, rect(15, 7, 16, 7) | {(x, 7) for x in range(17, 27)} | {(27, 8), (27, 9), (27, 10), (27, 11)}, 'y')
        to(g, rect(26, 12, 28, 14), 'y')
        to(g, rect(26, 14, 28, 14), 'Y')
    elif kieu == 'vuongMien':
        s = poly([(7, 15), (7, 6), (11.5, 10.5), (16, 4), (20.5, 10.5), (25, 6), (25, 15)])
        khoi(g, s, 'y', 'Y')
        to(g, rect(15, 11, 16, 12), 'r')
        to(g, guong(rect(10, 12, 10, 12)), 'u')
    return g


def ve_deo(kieu):
    g = rong()
    if kieu == 'khan':
        khoi(g, rect(19, 30, 22, 36), 'r', 'R')
        to(g, rect(20, 33, 21, 33), 'W')
        khoi(g, sel(15.5, 30, 9.4, 2.4, 3), 'r', 'R')
        to(g, {(x, y) for x in (10, 14, 18) for y in (29, 30)}, 'W')
    elif kieu == 'noCo':
        khoi(g, guong(poly([(9, 28), (10, 28), (15, 30), (15, 32), (10, 34), (9, 34)])), 'u', 'U')
        khoi(g, rect(14, 29, 17, 32), 'u', 'U')
    elif kieu == 'kinh':
        s = guong(rect(7, 19, 13, 25) - {(7, 19), (13, 19), (7, 25), (13, 25)})
        to(g, mep(s) | rect(14, 21, 17, 21) | guong(rect(4, 21, 6, 21)), 'k')
        to(g, guong({(12, 20), (11, 20)}), 'W')
    return g


def ve_vat(kieu):
    g = rong()
    if kieu == 'ca':
        khoi(g, sel(6, 4, 5.4, 3.2), 'u', 'U')
        khoi(g, poly([(10, 4), (15, 0), (15, 9)]), 'u', 'U')
        to(g, {(3, 3)}, 'k')
        to(g, {(6, 2), (7, 2)}, 'l')
    elif kieu == 'tim':
        for y, r in enumerate(['.rr.rr.', 'rWrrrrr', 'rrrrrrr', '.rrrrr.', '..rrr..', '...r...']):
            for x, ch in enumerate(r):
                g[y][x] = {'r': 'q', 'W': 'W', '.': '.'}[ch]
    return g


# ---------- chibi 20x22 cho bản đồ làng (gốc ở góc trên trái lưới) ----------
LOAI = ('meo', 'tho', 'gau', 'cu', 'cao', 'ech', 'chuot')


def g20(s):
    return s | {(19 - x, y) for x, y in s}


def ve_mini(loai, khung):
    """khung 0/1: hai nhịp bước."""
    g = rong()
    dau = sel(9.5, 10, 7.6, 5.7, 2.5)
    than = sel(9.5, 17, 4.6, 4, 2.4)
    if loai in ('meo', 'cao'):
        d = {(15, 18), (16, 17), (17, 16 - khung), (17, 15 - khung)}
        if loai == 'cao':
            d = sel(16.5, 16.5 - khung, 2.3, 2.8)
        to(g, {(x + a, y + b) for x, y in d for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))}, 'o')
        to(g, d, 'b')
        if loai == 'cao':
            to(g, {(16, 14 - khung), (17, 14 - khung), (17, 15 - khung)}, 'w')
    khoi(g, than, 'b', 'o')
    to(g, sel(9.5, 18, 2.6, 2.6) & (than - mep(than)), 'w')
    c = {(6, 20), (7, 20), (6, 21), (7, 21)} if khung == 0 else {(6, 19), (7, 19), (6, 20), (7, 20)}
    p = {(12, 20), (13, 20), (12, 21), (13, 21)} if khung == 1 else {(12, 19), (13, 19), (12, 20), (13, 20)}
    to(g, c | p, 'o' if loai != 'cu' else 'F')
    tai = {'meo': poly([(2, 9), (2, 1), (4, 1), (8, 6)]), 'cao': poly([(1, 9), (1, 0), (3, 0), (8, 6)]),
           'tho': sel(6, 3, 2, 4.6), 'gau': sel(3.5, 5, 2.6, 2.6), 'cu': poly([(1, 9), (1, 2), (3, 3), (8, 6)]),
           'ech': sel(5, 5, 3, 3), 'chuot': sel(4, 5, 2.1, 2.1)}[loai]
    khoi(g, g20(tai), 'b', 'o')
    trong = {'meo': {(4, 4), (4, 5), (5, 5)}, 'cao': {(3, 4), (3, 5), (4, 5)}, 'tho': {(6, 1), (6, 2), (6, 3), (6, 4)},
             'gau': {(3, 5), (4, 5), (3, 4)}, 'chuot': {(4, 5), (4, 4)}}.get(loai, set())
    to(g, g20(trong), 'p' if loai != 'cao' else 'w')
    khoi(g, dau, 'b', 'o')
    tr = dau - mep(dau)
    to(g, {(4, 7), (5, 6), (6, 6)} & tr, 'h')
    to(g, {(x, y) for x, y in tr if y >= 14}, 's')
    if loai == 'ech':
        to(g, g20(sel(5, 5.5, 2.2, 2.4)), 'b')
        to(g, sel(9.5, 14, 5, 1.2) & tr, 'w')
    if loai == 'cao':
        to(g, (g20(sel(5, 13.4, 3.4, 2.2)) | sel(9.5, 13.6, 3, 1.8)) & tr, 'w')
    if loai == 'chuot':
        to(g, (g20(sel(5.5, 12.6, 3, 2.4)) | sel(9.5, 12.6, 2.4, 2)) & tr, 'w')
    if loai == 'cu':
        to(g, g20(sel(6, 10, 2.9, 2.9)) & tr, 'w')
    if loai == 'gau':
        to(g, sel(9.5, 12.5, 2.4, 1.8) & tr, 'w')
    return g


def ve_mini_mat(loai, kieu):
    g = rong()
    if loai == 'ech':
        if kieu == 'mo':
            to(g, g20(rect(4, 4, 6, 6)), 'W')
            to(g, g20({(5, 4), (5, 5), (6, 4), (6, 5)}), 'k')
        else:
            to(g, g20({(4, 5), (5, 5), (6, 5)} if kieu == 'nham' else {(4, 5), (5, 4), (6, 5)}), 'k')
        to(g, rect(7, 12, 12, 12), 'o')
    else:
        if kieu == 'mo':
            to(g, g20(rect(5, 9, 6, 11)), 'k')
            to(g, {(5, 9), (13, 9)}, 'W')
        elif kieu == 'nham':
            to(g, g20({(4, 10), (5, 11), (6, 11), (7, 10)}), 'k')
        else:
            to(g, g20({(4, 11), (5, 10), (6, 10), (7, 11)}), 'k')
        if loai == 'cu':
            to(g, {(9, 11), (10, 11), (9, 12), (10, 12)}, 'f')
        else:
            to(g, {(9, 11), (10, 11)}, 'n' if loai in ('meo', 'tho') else 'k')
            to(g, {(8, 12), (9, 13), (10, 13), (11, 12)}, 'k')
    to(g, g20({(3, 12), (4, 12)}), 'p')
    return g


def ve_mini_doi(k):
    g = rong()
    if k == 'mam':
        to(g, {(9, 2), (10, 2), (9, 3), (10, 3), (9, 4), (10, 4)}, 'G')
        khoi(g, g20(sel(6, 1, 2.6, 1.4)), 'g', 'G')
    elif k == 'no':
        khoi(g, rect(11, 2, 13, 6) | rect(16, 2, 18, 6), 'q', 'Q')
        khoi(g, rect(13, 3, 16, 5), 'q', 'Q')
    elif k == 'len':
        khoi(g, sel(9.5, 5, 6, 4.6) & rect(0, 0, 19, 5), 'r', 'R')
        to(g, rect(3, 5, 16, 6), 'W')
        to(g, rect(9, 0, 10, 1), 'W')
    elif k == 'cuNhan':
        to(g, rect(5, 4, 14, 6), 'C')
        khoi(g, poly([(10, 0), (19, 3), (10, 6.5), (1, 3)]), 'c', 'k')
        to(g, {(17, 4), (17, 5), (17, 6), (17, 7)}, 'y')
    elif k == 'vuongMien':
        khoi(g, poly([(5, 6), (5, 1), (7.5, 3), (10, 0), (12.5, 3), (15, 1), (15, 6)]), 'y', 'Y')
        to(g, {(9, 4), (10, 4)}, 'r')
    return g


def ve_mini_deo(k):
    g = rong()
    if k == 'khan':
        to(g, rect(4, 15, 15, 16), 'r')
        to(g, rect(12, 17, 13, 19), 'R')
    elif k == 'noCo':
        to(g, rect(7, 15, 8, 17) | rect(11, 15, 12, 17) | rect(9, 16, 10, 16), 'u')
    elif k == 'kinh':
        to(g, g20(mep(rect(3, 8, 8, 12))) | rect(9, 10, 10, 10), 'k')
    return g


# ---------- động tác học: vẽ đè lên pet 32x40, hai nhịp ----------
def ve_viec(mon, khung):
    g = rong()
    tay = lambda x, y: khoi(g, sel(x, y, 2.4, 2.2), 'b', 'o')
    if mon == 'toan':      # giơ phấn viết bảng
        y = 25 - khung * 4
        khoi(g, poly([(21, 31), (27, y + 1), (30, y + 3), (25, 36), (21, 36)]), 'b', 'o')
        tay(28, y + 2)
        to(g, rect(30, y - 2, 31, y + 1), 'W')
        to(g, rect(30, y - 3, 31, y - 3), 'e')
    elif mon == 'ly':      # đỡ kính thiên văn
        khoi(g, poly([(21, 31), (27, 26 - khung), (30, 29 - khung), (25, 36), (21, 36)]), 'b', 'o')
        tay(28, 27 - khung)
    elif mon == 'hoa':     # lắc ống nghiệm, đeo kính bảo hộ
        s = rect(6, 19, 14, 24) | rect(17, 19, 25, 24)
        to(g, mep(rect(6, 19, 14, 24)) | mep(rect(17, 19, 25, 24)) | rect(15, 21, 16, 21) | rect(4, 21, 5, 21) | rect(26, 21, 27, 21), 'U')
        to(g, {(8, 20), (9, 20), (19, 20), (20, 20)}, 'l')
        x = 27 + khung
        to(g, rect(x, 22, x + 4, 31) & rect(0, 0, 31, 39), 'k')
        to(g, rect(x + 1, 23, x + 3, 30), 'W')
        to(g, rect(x + 1, 26 - khung, x + 3, 30), 'q' if khung else 'g')
        tay(x, 31)
    elif mon == 'anh':     # cầm sách mở
        khoi(g, poly([(5, 30), (15.5, 32), (16.5, 32), (27, 30), (27, 38), (16.5, 40), (15.5, 40), (5, 38)]), 'u', 'U')
        to(g, poly([(7, 31), (15, 32.5), (15, 38), (7, 36.5)]) | poly([(17, 32.5), (25, 31), (25, 36.5), (17, 38)]), 'W')
        to(g, {(x, y) for x in (8, 9, 10, 11, 12, 13, 19, 20, 21, 22, 23) for y in (33 + khung, 35)}, 'e')
        if khung:
            to(g, poly([(16, 32), (19, 28), (22, 28), (17, 38)]), 'W')
            to(g, {(19, 28), (20, 28), (21, 28), (18, 29), (17, 30), (16, 31)}, 'e')
        to(g, guong({(5, 34), (6, 34), (5, 35), (6, 35)}), 'b')
        to(g, guong({(4, 34), (4, 35), (5, 33), (6, 33), (5, 36), (6, 36)}), 'o')
    else:                  # tai nghe
        vong = sel(15.5, 20, 13.2, 10.5) - sel(15.5, 20, 11.6, 9)
        to(g, {(x, y) for x, y in vong if y <= 16}, 'k')
        khoi(g, guong(rect(1, 17, 4, 24)), 'q', 'Q')
        to(g, guong({(2, 18), (2, 19)}), 'W')
    return g


def ve_hoa_vuon(k):
    """Luống hoa trên bản đồ: mầm (dạng đang học), nụ, hoa (dạng đã thạo)."""
    g = rong()
    if k == 'mam':
        to(g, {(3, 5), (3, 6), (3, 7)}, 'G')
        to(g, {(1, 4), (2, 5), (4, 5), (5, 4)}, 'g')
    else:
        m, n = {'no1': 'qy', 'no2': 'yr', 'no3': 'Wy', 'no4': 'vy'}[k]
        to(g, {(3, 5), (3, 6), (3, 7), (2, 6)}, 'G')
        to(g, rect(2, 0, 4, 4) | rect(1, 1, 5, 3), m)
        to(g, rect(3, 2, 3, 2), n)
    return g


def ve_chung():
    ds = {}
    for l in LOAI:
        ds[f'than_{l}_0'] = ve_than(l, 0)
        ds[f'than_{l}_1'] = ve_than(l, 1)
        ds[f'dau_{l}'] = ve_dau(l)
        for k in ('mo', 'nham', 'cuoi', 'an'):
            ds[f'mat_{l}_{k}'] = ve_mat(l, k)
    for k in ('van', 'mang', 'matNa'):
        ds[f'hoa_{k}'] = ve_hoa(k)
    for k in ('mam', 'no', 'len', 'cuNhan', 'vuongMien'):
        ds[f'doi_{k}'] = ve_doi(k)
    for k in ('khan', 'noCo', 'kinh'):
        ds[f'deo_{k}'] = ve_deo(k)
    for l in LOAI:
        for k in (0, 1):
            ds[f'mini_{l}_{k}'] = ve_mini(l, k)
        for k in ('mo', 'nham', 'cuoi'):
            ds[f'minimat_{l}_{k}'] = ve_mini_mat(l, k)
    for k in ('mam', 'no', 'len', 'cuNhan', 'vuongMien'):
        ds[f'minidoi_{k}'] = ve_mini_doi(k)
    for k in ('khan', 'noCo', 'kinh'):
        ds[f'minideo_{k}'] = ve_mini_deo(k)
    for m in ('toan', 'ly', 'hoa', 'anh', 'nn'):
        for k in (0, 1):
            ds[f'viec_{m}_{k}'] = ve_viec(m, k)
    for k in ('mam', 'no1', 'no2', 'no3', 'no4'):
        ds[f'luong_{k}'] = ve_hoa_vuon(k)
    for k in ('ca', 'tim'):
        ds[f'vat_{k}'] = ve_vat(k)
    return ds


def xuat(ds):
    out = ['// SINH TỰ ĐỘNG bởi scripts/pet_pixel.py, đừng sửa tay.', '', 'enum PetPixel {',
           '    /// Mỗi lớp: 32 cột, các hàng cách nhau bằng "/"; hàng trống ghi rỗng, đuôi "." bị cắt.',
           '    static let lop: [String: String] = [']
    for k, g in ds.items():
        hang = [''.join(r).rstrip('.') for r in g]
        while hang and not hang[-1]:
            hang.pop()
        out.append(f'        "{k}": "{"/".join(hang)}",')
    out += ['    ]', '', '    /// Màu cố định.', '    static let mau: [Character: UInt32] = [']
    out += [f'        "{k}": 0x{v},' for k, v in MAU.items()]
    out += ['    ]', '', '    /// Sáu sắc của mỗi màu lông: o viền, b lông, s bóng, h sáng, w bụng, d hoa văn.', '    static let long: [String: [UInt32]] = [']
    out += [f'        "{k}": [{", ".join("0x" + x for x in v)}],' for k, v in LONG.items()]
    out += ['    ]', '}', '']
    open('On/Design/PetPixel.swift', 'w', encoding='utf-8', newline='\n').write('\n'.join(out))


def xem(ds, f):
    from PIL import Image
    im = Image.new('RGB', (8 * 36, 46 + 46 + 26 + 46), '#BFE6F5')
    def dat(ten, ox, oy, m):
        pal = dict(MAU)
        pal.update(zip('obshwd', LONG[m]))
        for y, h in enumerate(ds.get(ten, [])):
            for x, ch in enumerate(h):
                if ch != '.' and 0 <= ox + x < im.width and 0 <= oy + y < im.height:
                    im.putpixel((ox + x, oy + y), tuple(int(pal[ch][j:j + 2], 16) for j in (0, 2, 4)))
    ml = ('cam', 'kem', 'nau', 'tim', 'cam', 'xanh', 'kem')
    for i, l in enumerate(LOAI):
        for j, kieu in enumerate(('mo', 'cuoi')):
            for t in (f'than_{l}_{j}', f'dau_{l}', f'mat_{l}_{kieu}'):
                dat(t, i * 36 + 2, 2 + j * 44, ml[i])
        for t in (f'mini_{l}_{i % 2}', f'minimat_{l}_mo', f"minideo_{['khan', 'noCo', 'kinh', '', '', '', ''][i]}", f"minidoi_{['mam', 'no', 'len', 'cuNhan', 'vuongMien', '', ''][i]}"):
            dat(t, i * 36 + 6, 92, ml[i])
    for i, m in enumerate(('toan', 'ly', 'hoa', 'anh', 'nn')):
        l, k = LOAI[i], i % 2
        for t in (f'than_{l}_0', f'dau_{l}', f'mat_{l}_mo', f'viec_{m}_{k}'):
            dat(t, i * 36 + 2, 118, ml[i])
    for i, k in enumerate(('mam', 'no1', 'no2', 'no3', 'no4')):
        dat(f'luong_{k}', 190 + i * 9, 130, 'cam')
    im.resize((im.width * 6, im.height * 6), 0).save(f)


if __name__ == '__main__':
    ds = ve_chung()
    xuat(ds)
    if len(sys.argv) > 1:
        xem(ds, sys.argv[1])
