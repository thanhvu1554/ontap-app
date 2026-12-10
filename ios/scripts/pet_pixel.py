"""Sinh sprite pixel của pet (lưới 32x40) -> On/Design/PetPixel.swift. Chạy ở ios/: python scripts/pet_pixel.py [anh_xem_truoc.png]
Ký hiệu màu: o viền lông, b lông, s bóng, h sáng, w bụng, d hoa văn; các chữ khác là màu cố định (MAU).
"""
import sys

W, H = 32, 40
MAU = {'k': '2A2233', 'W': 'FFFFFF', 'p': 'F29AA6', 'P': 'D9667A', 'n': 'E8707E', 'r': 'D8433B', 'R': 'A82D33',
       'y': 'F7C948', 'Y': 'CF8F22', 'g': '6BBF59', 'G': '3E8A43', 'u': '3F86DB', 'U': '285CA6', 'q': 'F2698C', 'Q': 'B93D66',
       'c': '4B5080', 'C': '343860', 'f': 'F0A030', 'F': 'B96D18', 'm': '8C2F45', 'l': 'DCEBFA', 'e': 'E9E4EE'}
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
    else:
        t = guong(poly([(4, 20), (3, 10), (5, 10), (12, 15)]))
        khoi(g, t, 'b', 'o')
    khoi(g, DAU, 'b', 'o')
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


def ve_chung():
    ds = {}
    for l in ('meo', 'tho', 'gau', 'cu'):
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
    im = Image.new('RGB', (4 * 40 + 8, 2 * 46 + 8), '#BFE6F5')
    mau = [('meo', 'cam', 'van', '', ''), ('tho', 'kem', '', 'mam', 'khan'), ('gau', 'nau', '', 'len', ''), ('cu', 'tim', '', 'cuNhan', 'noCo'),
           ('meo', 'khoi', 'matNa', 'vuongMien', 'kinh'), ('tho', 'hong', 'mang', 'no', ''), ('gau', 'kem', 'mang', 'mam', 'kinh'), ('cu', 'xanh', '', '', 'khan')]
    for i, (l, m, hv, doi, deo) in enumerate(mau):
        ox, oy = 8 + (i % 4) * 40, 6 + (i // 4) * 46
        pal = dict(MAU)
        pal.update(zip('obshwd', LONG[m]))
        kieu = ['mo', 'mo', 'cuoi', 'mo', 'mo', 'nham', 'mo', 'cuoi'][i]
        for ten in (f'than_{l}_{i % 2}', f'deo_{deo}' if deo != 'kinh' else '', f'dau_{l}', f'hoa_{hv}', f'mat_{l}_{kieu}', f'deo_{deo}' if deo == 'kinh' else '', f'doi_{doi}'):
            for y, r in enumerate(ds.get(ten, [])):
                for x, ch in enumerate(r):
                    if ch != '.':
                        im.putpixel((ox + x, oy + y), tuple(int(pal[ch][j:j + 2], 16) for j in (0, 2, 4)))
    im.resize((im.width * 7, im.height * 7), 0).save(f)


if __name__ == '__main__':
    ds = ve_chung()
    xuat(ds)
    if len(sys.argv) > 1:
        xem(ds, sys.argv[1])
