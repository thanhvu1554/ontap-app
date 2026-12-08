#!/usr/bin/env python3
"""Vẽ icon app Ôn: parabol (cái bát) + chấm, nền đất nung. Chạy: python ios/design/make_icon.py"""
import os
from PIL import Image, ImageDraw

S = 1024
K = 4  # siêu lấy mẫu
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "On", "Resources", "Assets.xcassets", "AppIcon.appiconset")
GIAY, DAT, MUC = (245, 243, 236), (200, 100, 59), (31, 30, 27)


def ve(nen, net, cham, ten):
    W = S * K
    im = Image.new("RGB", (W, W), nen)
    d = ImageDraw.Draw(im)
    if nen == DAT:  # gradient rất nhẹ: sáng ở trên, đậm ở dưới
        top, bot = (211, 114, 72), (187, 91, 53)
        for y in range(W):
            t = y / W
            d.line([(0, y), (W, y)], fill=tuple(int(top[i] * (1 - t) + bot[i] * t) for i in range(3)))
    cx, y_dinh, cao, rong = 512, 700, 380, 306
    k = cao / (rong ** 2)
    r = 31 * K  # nửa bề nét
    # Nét parabol: đóng dấu hình tròn dày đặc dọc đường cong (mép mịn, đầu nét tròn)
    n = 1400
    for j in range(n + 1):
        i = -rong + 2 * rong * j / n
        x, y = (cx + i) * K, (y_dinh - k * i * i) * K
        d.ellipse([x - r, y - r, x + r, y + r], fill=net)
    rc = 56 * K
    cyc = (y_dinh - 31 - 34 - 56) * K  # trên đỉnh: nửa bề nét + khe + bán kính chấm
    d.ellipse([cx * K - rc, cyc - rc, cx * K + rc, cyc + rc], fill=cham)
    im = im.resize((S, S), Image.LANCZOS)
    im.save(os.path.join(OUT, ten))


def main():
    os.makedirs(OUT, exist_ok=True)
    ve(DAT, GIAY, GIAY, "icon.png")
    ve(MUC, (217, 122, 82), GIAY, "icon-dark.png")
    ve((60, 60, 60), (235, 235, 235), (235, 235, 235), "icon-tinted.png")
    print("xong", os.path.normpath(OUT))


if __name__ == "__main__":
    main()
