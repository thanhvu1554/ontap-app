"""Bút vẽ cảnh dọc 220×478 cho Máy nhạc (phủ kín màn hình). Chân nhân vật ở y = 322; dưới đó là chỗ của nút bấm."""
import math, random
import numpy as np
from PIL import Image, ImageDraw

W, H, CHAN = 220, 478, 322
V = '#3a2a35'
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16


def hx(c):
    if len(c) == 4: c = '#' + ''.join(x * 2 for x in c[1:])
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))


def luoi(h, w): return np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]


class But:
    def __init__(s, dem, ngay, toi, chan=290, sao=90):
        """ngay/toi: danh sách màu trời từ đỉnh xuống chân trời."""
        s.n = dem; s.r = random.Random(7); s.den_ = []; s.rs = 0.0
        s.ox = s.oy = 0.0; s.kx = s.ky = 1.0
        mau = [hx(c) for c in (toi if dem else ngay)]
        n = len(mau) - 1; bac = 5 * n
        t = np.clip(np.arange(H) / chan, 0, 1) * bac
        q = np.minimum(bac, np.floor(t)[:, None] + (((t % 1)[:, None]) > luoi(H, W)))
        a = np.zeros((H, W, 3))
        for i in range(3): a[..., i] = np.interp(q / 5, range(n + 1), [m[i] for m in mau])
        s.im = Image.fromarray(a.astype('uint8')); s.d = ImageDraw.Draw(s.im)
        if dem:
            for _ in range(sao):
                x, y = s.r.randrange(W), int(s.r.random() ** 1.3 * (chan - 50))
                s.d.point((x, y), s.r.choice(['#ffffff', '#c9d2ff', '#a9b4ec']))
                if s.r.random() < .14: s.d.point([(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)], '#8f9ae0')

    # --- toạ độ: at(x, y, kx, ky) đặt gốc và tỉ lệ cho các nét sau
    def at(s, ox=0, oy=0, k=1, ky=None): s.ox, s.oy, s.kx, s.ky = ox, oy, k, ky or k; return s
    def x(s, v): return math.floor(s.ox + v * s.kx + .001)
    def y(s, v): return math.floor(s.oy + v * s.ky + .001)
    def p(s, ds): return [(s.x(a), s.y(b)) for a, b in ds]

    def c(s, c):
        r, g, b = hx(c)
        if not s.n: return r, g, b
        t = (r * .40 + 20, g * .42 + 22, b * .56 + 52); k = s.rs   # rs: được đèn rọi (0..1)
        return tuple(int(u * (1 - k) + v * k) for u, v in zip(t, (r, g, b)))

    def R(s, x, y, w, h, c, v=None, tho=False):
        a, b = s.x(x), s.y(y); e, f = max(a, s.x(x + w) - 1), max(b, s.y(y + h) - 1)
        k = (lambda m: hx(m)) if tho else s.c
        s.d.rectangle((a, b, e, f), fill=k(c), outline=k(v) if v and e - a > 1 and f - b > 1 else None)
    def P(s, ds, c, v=None):
        q = s.p(ds); s.d.polygon(q, fill=s.c(c))
        if v: s.d.line(q + [q[0]], fill=s.c(v))
    def E(s, x, y, rx, ry, c, v=None, tho=False):
        k = (lambda m: hx(m)) if tho else s.c
        s.d.ellipse((s.x(x - rx), s.y(y - ry), s.x(x + rx), s.y(y + ry)), fill=k(c), outline=k(v) if v else None)
    def L(s, ds, c, w=1): s.d.line(s.p(ds), fill=s.c(c), width=max(1, round(w * s.kx)))
    def G(s, x, y, w, h, day='#7fa7c4', den='#ffd970', quang=0):
        s.R(x, y, w, h, den if s.n else day, tho=s.n)
        if s.n and quang: s.den(s.x(x + w / 2), s.y(y + h / 2), quang, den, .35, that=True)
    def N(s, x, y, w, h, c, quang=16, v=None):
        """Đèn neon: sáng cả ngày lẫn đêm."""
        s.R(x, y, w, h, c, v, tho=True)
        if quang: s.den(s.x(x + w / 2), s.y(y + h / 2), quang * max(s.kx, 1), c, .5 if s.n else .16, that=True)
    def vom(s, q, a, b, c, v=None): s.d.pieslice((s.x(q[0]), s.y(q[1]), s.x(q[2]), s.y(q[3])), a, b, fill=s.c(c), outline=s.c(v) if v else None)
    def cung(s, q, a, b, c, w): s.d.arc((s.x(q[0]), s.y(q[1]), s.x(q[2]), s.y(q[3])), a, b, fill=s.c(c), width=max(1, round(w * s.kx)))

    # --- ánh sáng
    def den(s, x, y, r, c, m=.5, that=False):
        """Quầng sáng: chấm kiểu pixel, cộng ngay vào ảnh lúc xuat()."""
        s.den_.append((x, y, r, hx(c), m))
    def sang(s, ds=None):
        """Đổ các quầng sáng đã gom xuống ảnh."""
        a = np.asarray(s.im).astype(float); bl = luoi(H, W)
        yy, xx = np.mgrid[0:H, 0:W]; tong = np.zeros_like(a)
        for x, y, r, c, m in s.den_:
            x0, x1, y0, y1 = max(0, int(x - r)), min(W, int(x + r) + 1), max(0, int(y - r)), min(H, int(y + r) + 1)
            if x0 >= x1 or y0 >= y1: continue
            d = np.hypot(xx[y0:y1, x0:x1] - x, yy[y0:y1, x0:x1] - y) / r
            f = np.clip(1 - d, 0, 1) ** 1.5 * m
            tong[y0:y1, x0:x1] += f[..., None] * np.array(c)
        k = 18.0; tong = np.floor(tong / k + bl[..., None] * .95) * k
        a = 255 - (255 - a) * (255 - np.clip(tong, 0, 255)) / 255
        s.den_ = []; s.im = Image.fromarray(a.astype('uint8')); s.d = ImageDraw.Draw(s.im)

    def troi(s, x, y, r=20, m='#ffd95a', sang='#fff0ae', quang=None):
        s.at()
        if s.n:
            r = min(r, 17); s.E(x, y, r, r, '#fdf3c4', tho=True)
            for a, b, q in ((-.4, -.35, .2), (.3, .25, .26), (-.1, .55, .12)): s.E(x + a * r, y + b * r, q * r, q * r, '#e6d9a0', tho=True)
            s.den(x, y, r * 4.5, '#b9b4ff', .5)
        else:
            s.E(x, y, r, r, m, tho=True); s.E(x - r * .12, y - r * .12, r * .76, r * .76, sang, tho=True)
            s.den(x, y, r * 4, quang or m, .75)
    def may(s, x, y, k=1.0, m='#ffffff', bong='#d5e4f4'):
        s.at()
        for dy, c in ((3 * k, bong), (0, m)):
            for a, b, r in ((0, 0, 8), (12, -6, 11), (27, -3, 10), (40, 1, 7)): s.E(x + a * k, y + b * k + dy, r * k, r * k * .78, c)
        s.R(x - 7 * k, y, 53 * k, 8 * k, m); s.R(x - 3 * k, y + 8 * k, 45 * k, 2 * k, bong)
    def doi(s, y, bien, c, chu=60, pha=0, vien=None, day=H):
        s.at(); p = [(x, y + bien * math.sin(x / chu + pha) + bien * .4 * math.sin(x / chu * 2.3 + pha)) for x in range(-2, W + 4, 2)]
        s.P(p + [(W + 4, day), (-2, day)], c)
        if vien: s.L(p, vien, 2)
    def nui(s, x, y, w, h, m, toi, tuyet='#ffffff', tt='#d3dff3', k=.34):
        """Núi có mặt sáng, mặt tối, chỏm tuyết."""
        s.at(); r = random.Random(int(x * 7 + h)); dinh = (x, y - h)
        def canh(dau):
            ds = []
            for i in range(1, 7):
                t = i / 6; ds.append((x + dau * w * t ** 1.05 + (r.uniform(-.04, .04) * w if i < 6 else 0), y - h * (1 - t)))
            return ds
        t, p = canh(-1), canh(1); giua = [(x + w * .10, y - h * .6), (x - w * .04, y - h * .38), (x + w * .14, y)]
        s.P([dinh] + t + list(reversed(p)), m); s.P([dinh] + p + list(reversed(giua)), toi)
        if tuyet:
            def o(dau, q): return (x + dau * w * q ** 1.05, y - h + h * q)
            rang = [o(-1, k), (x - w * k * .6, y - h * (1 - k * .75)), (x - w * k * .35, y - h * (1 - k * 1.25)), (x - w * .02, y - h * (1 - k * .85)), (x + w * k * .3, y - h * (1 - k * 1.3)), (x + w * k * .6, y - h * (1 - k * .8)), o(1, k)]
            s.P([dinh] + rang, tuyet); s.P([dinh] + rang[3:], tt)
    def nuoc(s, y, h, c, song, mo=.5, n=60, lech=2.0):
        """Mặt nước soi bóng cảnh phía trên."""
        s.at(); s.sang(); a = np.asarray(s.im).astype(float); cm = np.array(s.c(c), float); ra = a.copy()
        for i in range(h):
            nguon = y - 1 - int(i * 1.15)
            if nguon < 0: break
            dx = int(round(math.sin(i * .9) * lech * min(1, i / 8)))
            k = mo * max(.35, 1 - i / (h * 1.3))
            ra[y + i] = np.roll(a[nguon], dx, 0) * k + cm * (1 - k)
        s.im = Image.fromarray(np.clip(ra, 0, 255).astype('uint8')); s.d = ImageDraw.Draw(s.im)
        for _ in range(n):
            b = s.r.randrange(y + 1, y + h); s.R(s.r.randrange(W), b, 3 + (b - y) // 8 + s.r.randint(0, 6), 1, song)

    # --- cây cỏ
    def co(s, y, c, d, h, hoa=('#ffffff', '#ffd25e', '#f58fb0'), day=H):
        s.at(); s.R(0, y, W, day - y, c)
        for i in range(0, W, 3): s.R(i, y - s.r.randint(1, 3), 2, 4, c)
        s.R(0, y + 1, W, 2, h)
        for _ in range(170):
            a, b = s.r.randrange(W), s.r.randrange(y + 6, day); s.L([(a, b), (a + 1, b - 3)], d); s.L([(a + 3, b), (a + 2, b - 2)], h)
        for _ in range(44):
            a, b = s.r.randrange(W), s.r.randrange(y + 8, day); m = s.r.choice(hoa); s.R(a - 1, b, 3, 1, m); s.R(a, b - 1, 1, 3, m); s.R(a, b, 1, 1, '#ffe07a')
    def cay(s, x, y, r, m, mt, ms):
        s.at(); s.R(x - r * .12, y - r * .3, r * .26, r * .7, '#7a5138'); s.R(x + r * .04, y - r * .3, r * .1, r * .7, '#5e3c2a')
        for a, b, q in ((-.62, 0, .66), (.62, 0, .66), (0, -.5, .88), (0, .12, .8)): s.E(x + a * r, y - r + b * r, q * r, q * r, mt)
        for a, b, q in ((-.62, -.04, .56), (.52, -.08, .5), (-.04, -.54, .74)): s.E(x + a * r, y - r + b * r - 1, q * r, q * r, m)
        rr = random.Random(int(x * 3 + y))
        for _ in range(int(r * 1.1)):
            g, q = rr.uniform(0, 6.28), rr.uniform(0, .95); s.R(x + math.cos(g) * q * r * .95 - 1, y - r * 1.2 + math.sin(g) * q * r * .7, 3, 2, ms)
    def anh(s, x, y, r): s.cay(x, y, r, '#fbb3d0', '#e07fa8', '#ffe0ec')
    def xanh(s, x, y, r): s.cay(x, y, r, '#5fae58', '#3c8348', '#93d17a')
    def thong(s, x, y, h, m='#3f7d58', t='#2b5c45', tuyet=False):
        s.at(); s.R(x - 2, y - 5, 4, 8, '#6b4630')
        for i in range(5):
            w = h * (.11 + .075 * i); a = y - h + i * h * .165
            s.P([(x, a), (x + w, a + h * .31), (x - w, a + h * .31)], t); s.P([(x, a), (x + w * .25, a + h * .29), (x - w, a + h * .29)], m)
            if tuyet: s.P([(x, a), (x + w * .5, a + h * .16), (x + w * .1, a + h * .13), (x - w * .55, a + h * .18)], '#ffffff')
    def canh_hoa(s, goc, huong, m=('#fbb3d0', '#ffd6e6', '#ee8fb5'), cay='#6b4436', dai=96):
        """Cành cây vươn vào từ góc trên."""
        s.at(); x, y = goc; a = .30; nhanh = []
        while dai > 0:
            nx, ny = x + huong * 8 * math.cos(a), y + 8 * math.sin(a); s.L([(x, y), (nx, ny)], cay, max(2, dai // 20)); x, y = nx, ny
            a += s.r.uniform(-.3, .27); dai -= 8; nhanh.append((x, y))
            if s.r.random() < .5:
                g = a + s.r.choice((-1, 1)) * .8; q = s.r.randint(8, 20); s.L([(x, y), (x + huong * q * math.cos(g), y + q * math.sin(g))], cay, 2); nhanh.append((x + huong * q * math.cos(g), y + q * math.sin(g)))
        for u, v in nhanh:
            for _ in range(7): s.E(u + s.r.randint(-9, 9), v + s.r.randint(-7, 7), s.r.randint(2, 5), s.r.randint(2, 4), s.r.choice(m))
    def long(s, x, y, k, c):
        """Đèn lồng."""
        s.at(); s.L([(x, y - 4 * k), (x, y)], '#4a342c'); s.R(x - 3 * k, y, 6 * k, 2 * k, '#4a342c')
        for q, m in ((0, c),):
            s.E(x, y + 8 * k, 9 * k, 7 * k, m, '#4a342c', tho=s.n)
        s.E(x - 2 * k, y + 7 * k, 4 * k, 5 * k, '#fff3b8', tho=True)
        s.R(x - 3 * k, y + 14 * k, 6 * k, 2 * k, '#4a342c'); s.R(x - k * .5, y + 16 * k, max(1, k), 7 * k, '#ffd23f')
        s.den(x, y + 8 * k, 22 * k, c, .6 if s.n else .14)
    def lat(s, y, w0, h0, cs, vien, day=H):
        """Nền lát gạch, càng gần càng to."""
        s.at(); i = 0
        while y < day:
            w = w0 * (1 + i * .09); h = max(4, h0 * (1 + i * .11)); x = -(i % 2) * w / 2 - 4
            while x < W: s.R(x, y, w - 1, h - 1, s.r.choice(cs)); s.R(x, y + h - 1, w, 1, vien); s.R(x + w - 1, y, 1, h, vien); x += w
            y += h; i += 1
    def van(s, y, cs, vien, sang, day=H):
        """Sàn gỗ chạy dọc về phía người xem."""
        s.at()
        for i in range(-9, 10):
            a, b = 110 + i * 20, 110 + i * 44
            s.P([(a, y), (a + 20, y), (b + 44, day), (b, day)], cs[i % len(cs)]); s.L([(a, y), (b, day)], vien)
        s.R(0, y, W, 4, sang); s.R(0, y + 4, W, 2, vien)
    def xuat(s): s.at(); s.sang(); return s.im
