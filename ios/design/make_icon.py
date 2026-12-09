"""Vẽ icon app "Ôn": trang vở ô li, lề đỏ, parabol mực tím, viên bi bút đỏ nằm đáy parabol.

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
NET = 66
BI = (512, DINH - NET / 2 - 58, 50)  # viên bi: tâm x, y, bán kính

THEME = {
    "sang": dict(giay="#F3F4F8", o="#E4E8F3", o_dam="#CBD3EA", le="#E0646E", muc="#4B3BC9", bi="#D02A2A"),
    "toi": dict(giay="#14152A", o="#1C1F3A", o_dam="#272C52", le="#B84A57", muc="#A99DFF", bi="#FF6E6E"),
    "tinted": dict(giay="#000000", o="#161616", o_dam="#262626", le="#3A3A3A", muc="#FFFFFF", bi="#BDBDBD"),
}


def diem_parabol(n=200):
    return [(X0 + (X1 - X0) * i / n, DINH - A * (X0 + (X1 - X0) * i / n - 512) ** 2) for i in range(n + 1)]


def ve_png(t, path):
    s = SS
    img = Image.new("RGB", (N * s, N * s), t["giay"])
    d = ImageDraw.Draw(img)
    # Ô li: ô lớn 128, ba dòng mảnh ở giữa mỗi ô (kiểu vở 4 ô li).
    for k in range(0, N + 1, 32):
        dam = k % 128 == 0
        w = (5 if dam else 2) * s
        c = t["o_dam"] if dam else t["o"]
        d.line([(0, k * s), (N * s, k * s)], fill=c, width=w)
        if dam and k != 128:  # ô ngay lề đỏ bỏ vạch dọc, như vở thật
            d.line([(k * s, 0), (k * s, N * s)], fill=c, width=w)
    # Lề đỏ dọc.
    d.line([(150 * s, 0), (150 * s, N * s)], fill=t["le"], width=7 * s)
    # Parabol mực tím, đầu nét tròn.
    # Đóng dấu hình tròn dày đặc dọc đường cong: nét đều, đầu tròn, không răng cưa ở khớp.
    r = NET * s / 2
    for x, y in diem_parabol(1600):
        d.ellipse([x * s - r, y * s - r, x * s + r, y * s + r], fill=t["muc"])
    # Viên bi đỏ.
    bx, by, br = (v * s for v in BI)
    d.ellipse([bx - br, by - br, bx + br, by + br], fill=t["bi"])
    img.resize((N, N), Image.LANCZOS).save(path, optimize=True)


def ve_svg(t, path):
    ds = []
    for k in range(0, N + 1, 32):
        dam = k % 128 == 0
        c, w = (t["o_dam"], 5) if dam else (t["o"], 2)
        ds.append(f'<line x1="0" y1="{k}" x2="{N}" y2="{k}" stroke="{c}" stroke-width="{w}"/>')
        if dam and k != 128:  # ô ngay lề đỏ bỏ vạch dọc, như vở thật
            ds.append(f'<line x1="{k}" y1="0" x2="{k}" y2="{N}" stroke="{c}" stroke-width="{w}"/>')
    # Parabol đúng là một đường Bezier bậc 2: điểm điều khiển ở (512, 2*DINH - MIEP).
    cy = 2 * DINH - MIEP
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {N} {N}" width="{N}" height="{N}">
<rect width="{N}" height="{N}" fill="{t["giay"]}"/>
{chr(10).join(ds)}
<line x1="150" y1="0" x2="150" y2="{N}" stroke="{t["le"]}" stroke-width="7"/>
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
