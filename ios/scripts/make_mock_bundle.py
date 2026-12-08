#!/usr/bin/env python3
"""Sinh ios/On/Resources/mock-bundle.json từ dữ liệu Ontap thật (chạy ở laptop, không chạy trên CI).

Dùng: python -X utf8 ios/scripts/make_mock_bundle.py [đường dẫn tới Ontap/hethong]
Gói mẫu có đúng kiểu của GET /api/v1/bundle, thêm khóa `_mock` (đề đầy đủ, câu luyện mẫu) cho MockTransport.
"""
import json
import os
import sys
from collections import Counter

HT = sys.argv[1] if len(sys.argv) > 1 else r"C:\Users\Beluga\Documents\Ontap\hethong"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "On", "Resources", "mock-bundle.json")


def load(*p):
    with open(os.path.join(HT, *p), encoding="utf8") as f:
        return json.load(f)


def main():
    meta = load("toan", "meta.json")
    muc_luc = load("toan", "sgk", "muc_luc.json")
    pham_vi = load("toan", "pham_vi.json")
    cau_truc = load("cau_truc_de.json")["toan"]
    taxo = load("toan", "taxonomy.json")
    nguon = load("toan", "nguon.json")
    rows = []
    with open(os.path.join(HT, "toan", "ma_tran", "all.jsonl"), encoding="utf8") as f:
        for line in f:
            line = line.strip()
            if line:
                rows.append(json.loads(line))

    # Tần suất: chỉ trang "de" tính là đề thật (nguon.json).
    trang_de = {k: set(v.get("de", [])) for k, v in nguon["nguon"].items()}
    tan_suat = {}
    for r in rows:
        ts = tan_suat.setdefault(r["ma"], {"de_that": 0, "tong": 0, "theo_loai": Counter()})
        ts["tong"] += 1
        ts["theo_loai"][r["phan"]] += 1
        if r.get("trang") in trang_de.get(r.get("src"), set()):
            ts["de_that"] += 1
    for ts in tan_suat.values():
        ts["theo_loai"] = {k: ts["theo_loai"].get(k, 0) for k in ("TN", "DS", "TLN", "TL")}

    kienthuc = {cd: load("toan", "kienthuc", cd + ".json") for cd in ("C4", "C5", "C8", "C9")}
    tom_tat = {}
    for fn in sorted(os.listdir(os.path.join(HT, "toan", "tom_tat"))):
        if fn.endswith(".json"):
            tom_tat[fn[:-5]] = load("toan", "tom_tat", fn)

    # ~30 câu thật, rải các chương trọng tâm; bỏ đáp án (HS khoanh).
    chon, theo_ma = [], Counter()
    for r in rows:
        if r["cd"] not in ("C4", "C5", "C8", "C9", "C10", "C7"):
            continue
        if theo_ma[r["ma"]] >= 2:
            continue
        theo_ma[r["ma"]] += 1
        chon.append({
            "id": r["id"], "ma": r["ma"], "phan": r["phan"], "muc_do": r.get("muc_do"),
            "tom_tat": r["tom_tat"], "src": r.get("src"), "trang": r.get("trang"),
        })
        if len(chon) >= 60:
            break

    de01 = load("toan", "de", "de01.json")
    de01.setdefault("cau_truc", "bgd_ck")
    de_list = [
        {"id": de01["id"], "ten": de01["ten"], "so_cau": len(de01["cau"]), "thoi_gian": de01["thoi_gian"],
         "tao_luc": 0, "nguon": "tay"},
    ]

    luyen_mau = {
        "C5.2": [
            {"id": "L-C5.2-1", "loai": "TN", "dang": "C5.2", "muc": "NB",
             "de": "Đỉnh của parabol $y=x^2-4x+3$ là",
             "pa": ["$I(2;-1)$", "$I(-2;-1)$", "$I(2;1)$", "$I(4;3)$"], "dap_an": "A",
             "loi_giai": "$x_I=-\\dfrac{b}{2a}=2$, $y_I=4-8+3=-1$. Vậy $I(2;-1)$. Chọn A."},
            {"id": "L-C5.2-2", "loai": "TLN", "dang": "C5.2", "muc": "TH",
             "de": "Hoành độ đỉnh của parabol $y=2x^2-6x+1$ bằng bao nhiêu?",
             "dap_an": "1,5|3/2",
             "loi_giai": "$x_I=-\\dfrac{-6}{2\\cdot 2}=\\dfrac{3}{2}=1{,}5$."},
        ],
        "C5.3": [
            {"id": "L-C5.3-1", "loai": "TN", "dang": "C5.3", "muc": "TH",
             "de": "Parabol $y=ax^2+bx+c$ có bề lõm hướng xuống, cắt $Oy$ tại điểm có tung độ dương và trục đối xứng nằm bên phải $Oy$. Khẳng định đúng là",
             "pa": ["$a<0,\\ b>0,\\ c>0$", "$a>0,\\ b<0,\\ c>0$", "$a<0,\\ b<0,\\ c>0$", "$a<0,\\ b>0,\\ c<0$"],
             "dap_an": "A",
             "loi_giai": "Bề lõm xuống nên $a<0$. Cắt $Oy$ tại $(0;c)$ với $c>0$. Trục đối xứng $x=-\\\\dfrac{b}{2a}>0$ mà $a<0$ nên $b>0$. Chọn A."},
            {"id": "L-C5.3-3", "loai": "DS", "dang": "C5.3", "muc": "TH",
             "de": "Parabol $y=ax^2+bx+c$ có bề lõm hướng xuống, cắt $Oy$ tại điểm có tung độ dương, đỉnh nằm bên phải $Oy$. Xét tính đúng/sai:",
             "y": [
                 {"t": "a) $a<0$.", "d": True, "gt": "Bề lõm xuống."},
                 {"t": "b) $c>0$.", "d": True, "gt": "Giao $Oy$ là $(0;c)$ nằm phía trên gốc $O$."},
                 {"t": "c) $b<0$.", "d": False, "gt": "$-\\dfrac{b}{2a}>0$ mà $a<0$ nên $b>0$."},
                 {"t": "d) $abc>0$.", "d": False, "gt": "$a<0$, $b>0$, $c>0$ nên $abc<0$."},
             ],
             "loi_giai": "Từ hình: $a<0$, $c>0$, $b>0$. Vậy a) Đúng, b) Đúng, c) Sai, d) Sai vì $abc<0$."},
            {"id": "L-C5.3-2", "loai": "TLN", "dang": "C5.3", "muc": "VD",
             "de": "Parabol $y=ax^2+bx+c$ có $a=2$ và trục đối xứng $x=\\dfrac{3}{4}$. Tính $b$.",
             "dap_an": "-3",
             "loi_giai": "Trục đối xứng $x=-\\dfrac{b}{2a}=\\dfrac{3}{4}$ nên $b=-2a\\cdot\\dfrac{3}{4}=-2\\cdot2\\cdot\\dfrac{3}{4}=-3$."},
        ],
        "C5.6": [
            {"id": "L-C5.6-1", "loai": "TLN", "dang": "C5.6", "muc": "VD",
             "de": "Giá trị lớn nhất của hàm số $y=-x^2+4x+1$ bằng bao nhiêu?",
             "dap_an": "5",
             "loi_giai": "$a=-1<0$ nên có GTLN tại đỉnh: $x_I=2$, $y_I=-4+8+1=5$."},
        ],
        "C5.8": [
            {"id": "L-C5.8-1", "loai": "DS", "dang": "C5.8", "muc": "TH",
             "de": "Cho hàm số $y=x^2-2x-3$ có đồ thị $(P)$. Xét tính đúng/sai của các khẳng định:",
             "y": [
                 {"t": "a) $(P)$ có bề lõm hướng lên.", "d": True, "gt": "a=1>0", "dang": "C5.2"},
                 {"t": "b) Đỉnh của $(P)$ là $I(1;-4)$.", "d": True, "gt": "x_I=1, y_I=1-2-3=-4", "dang": "C5.2"},
                 {"t": "c) Hàm số nghịch biến trên khoảng $(1;+\\infty)$.", "d": False, "gt": "a>0 nên đồng biến trên (1;+∞)", "dang": "C5.7"},
                 {"t": "d) $(P)$ cắt trục $Oy$ tại điểm $(0;-3)$.", "d": True, "gt": "x=0 ⇒ y=-3", "dang": "C5.8"},
             ],
             "loi_giai": "$a=1>0$ → a) Đúng. $I(1;-4)$ → b) Đúng. Vì $a>0$ nên hàm số đồng biến trên $(1;+\\infty)$ → c) Sai. Với $x=0$ thì $y=-3$ → d) Đúng."},
        ],
    }
    luyen = {ma: {"so_cau": len(v)} for ma, v in luyen_mau.items()}

    goi = {
        "etag": "\"mock-1\"", "mon": "toan", "tao_luc": 1765200000000,
        "meta": meta, "muc_luc": muc_luc, "pham_vi": pham_vi, "cau_truc": cau_truc, "taxonomy": taxo,
        "tan_suat": tan_suat, "kienthuc": kienthuc, "tom_tat": tom_tat, "cau_that": chon, "de": de_list, "luyen": luyen,
        "_mock": {"de": {de01["id"]: de01}, "luyen": luyen_mau},
    }
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf8") as f:
        json.dump(goi, f, ensure_ascii=False, separators=(",", ":"))
    print("ghi", os.path.normpath(OUT), os.path.getsize(OUT) // 1024, "KB;", len(chon), "câu thật;",
          len(tan_suat), "dạng có tần suất")


if __name__ == "__main__":
    main()
