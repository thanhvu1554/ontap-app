"""Vẽ icon app "Ôn": nền tím phẳng một màu, parabol trắng nét dày, viên bi vàng nằm đáy parabol.

Cùng một hình học xuất ra hai dạng: app-icon.svg (bản gốc để xem/sửa) và 3 PNG 1024 cho AppIcon
(sáng, tối, tinted). Chạy: python ios/design/make_icon.py
"""
import math
import pathlib

from PIL import Image, ImageDraw

N = 1024
SS = 4  # vẽ gấp 4 rồi thu nhỏ để mịn
HERE = pathlib.Path(__file__).parent
OUT = HERE.parent / "On/Resources/Assets.xcassets/AppIcon.appiconset"

# Parabol y = a(x - 512)^2 + dinh, từ x=232 tới x=792.
X0, X1, DINH, MIEP = 232, 792, 742, 300
A = (DINH - MIEP) / (512 - X0) ** 2
NET = 78
BI = (512, DINH - NET / 2 - 66, 58)  # viên bi: tâm x, y, bán kính

THEME = {
    "sang": dict(nen="#4B3BC9", muc="#FFFFFF", bi="#FFC83D"),
    "toi": dict(nen="#17162E", muc="#A99DFF", bi="#FFC83D"),
    "tinted": dict(nen="#000000", muc="#FFFFFF", bi="#9A9A9A"),
}


def diem_parabol(n=200):
    return [(X0 + (X1 - X0) * i / n, DINH - A * (X0 + (X1 - X0) * i / n - 512) ** 2) for i in range(n + 1)]


def ve_png(t, path):
    s = SS
    img = Image.new("RGB", (N * s, N * s), t["nen"])
    d = ImageDraw.Draw(img)
    # Đóng dấu hình tròn dày đặc dọc đường cong: nét đều, đầu tròn, không răng cưa.
    r = NET * s / 2
    for x, y in diem_parabol(1600):
        d.ellipse([x * s - r, y * s - r, x * s + r, y * s + r], fill=t["muc"])
    bx, by, br = (v * s for v in BI)
    d.ellipse([bx - br, by - br, bx + br, by + br], fill=t["bi"])
    img.resize((N, N), Image.LANCZOS).save(path, optimize=True)


def ve_svg(t, path):
    # Parabol đúng là một đường Bezier bậc 2: điểm điều khiển ở (512, 2*DINH - MIEP).
    cy = 2 * DINH - MIEP
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {N} {N}" width="{N}" height="{N}">
<rect width="{N}" height="{N}" fill="{t["nen"]}"/>
<path d="M{X0} {MIEP} Q512 {cy} {X1} {MIEP}" fill="none" stroke="{t["muc"]}" stroke-width="{NET}" stroke-linecap="round"/>
<circle cx="{BI[0]}" cy="{BI[1]}" r="{BI[2]}" fill="{t["bi"]}"/>
</svg>
'''
    path.write_text(svg, encoding="utf8")


if __name__ == "__main__":
    ve_png(THEME["sang"], OUT / "icon.png")
    ve_png(THEME["toi"], OUT / "icon-dark.png")
    ve_png(THEME["tinted"], OUT / "icon-tinted.png")
    ve_svg(THEME["sang"], HERE / "app-icon.svg")
    print("xong")
