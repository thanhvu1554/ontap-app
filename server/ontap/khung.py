"""Lập KHUNG đề (CV 7991) tức thì, không gọi Claude.

Cùng thuật toán với Ontap/hethong/tools/khung_de.py (script đó chỉ có main() nên không import được:
ở đây chép phần lõi thành hàm, không ghi file). Chọn dạng theo phạm vi thi × tần suất trong ĐỀ THẬT
× tỉ lệ sai của học sinh, không lặp dạng, hạn chế dồn một chương.
"""
import collections
import os
import random

from .hoc import LOAI, MONS, dang_map
from .util import ApiError, jload, jsonl

SO_CAU_MAC_DINH = {"TN": 5, "DS": 0, "TLN": 0, "TL": 0}


def _thong_ke(rows, dm, pv, ng):
    """Giống build.thong_ke: điểm ưu tiên gốc (phạm vi thi quan trọng hơn số lần xuất hiện)."""
    w_loai = ng.get("trong_so", {"de": 1, "phieu": 0.25})
    src = ng.get("nguon", {})
    st = {ma: {"n": 0, "w": 0.0, "n_de": 0, "loai": {}, "muc": {}} for ma in dm}
    for r in rows:
        s = st.get(r.get("ma"))
        if s is None:
            continue
        la_de = r.get("trang") in src.get(r.get("src"), {}).get("de", [])
        s["n"] += 1
        s["n_de"] += la_de
        s["w"] += w_loai["de" if la_de else "phieu"]
        s["loai"][r["phan"]] = s["loai"].get(r["phan"], 0) + 1
        s["muc"][r.get("muc_do")] = s["muc"].get(r.get("muc_do"), 0) + 1
    wmax = max([s["w"] for s in st.values()] + [1])
    chuong = pv.get("chuong", {})
    for ma, s in st.items():
        x = dm[ma]
        c = chuong.get(x["cd"], {"muc": "trong_tam", "trong_so": 1})
        muc = pv.get("ngoai_khung", {}).get(ma, c["muc"])
        s["pham_vi"] = muc
        s["w"] = round(s["w"], 2)
        s["uu_tien"] = 0 if muc == "ngoai" else round(c["trong_so"] * (0.6 + 0.4 * s["w"] / wmax), 3)
    return st


def mon_cua_lan_lam(a):
    """Môn của một lần làm: trường mon, không có thì đoán theo tiền tố deId (ly-d01), cuối cùng là toán (dữ liệu cũ)."""
    if a.get("mon") in MONS:
        return a["mon"]
    pre = str(a.get("deId") or a.get("de_id") or "").split("-", 1)[0]
    return pre if pre in MONS else "toan"


def ti_le_sai(path, mon):
    """{ma: tỉ lệ sai} của môn `mon` từ du_lieu/tiendo.json (cả kiểu cũ có items và kiểu v1 phẳng)."""
    out = collections.defaultdict(lambda: [0, 0])
    for a in (jload(path, {}) or {}).get("attempts", []):
        if mon_cua_lan_lam(a) != mon:
            continue
        its = a.get("items")
        if its is not None:
            pairs = [(it.get("dang"), it.get("dung")) for it in its]
        else:
            pairs = [(a.get("ma"), a.get("dung"))]
        for ma, dung in pairs:
            if ma and dung is not None:
                out[ma][0] += 1
                out[ma][1] += 0 if dung else 1
    return {k: v[1] / v[0] for k, v in out.items() if v[0]}


def _o(i, p, L, muc, ma, x, s, sai, mau):
    return {"id": str(i + 1), "loai": L, "muc": muc, "muc_y": p.get("muc_y") if L == "DS" else None,
            "diem": p["diem_cau"], "dang": ma, "ten_dang": x["ten"], "cd": x["cd"], "bai_sgk": x.get("bai"),
            "pham_vi": s["pham_vi"], "ti_le_sai": round(sai.get(ma, 0), 2),
            "mau": (mau[(ma, L)] or mau[(ma, "*")])[:3]}


def _don_phan(phan, st, dm, chuong):
    """Phần mà không chương nào trong phạm vi thi có loại câu đó (vd Đ/S, TLN của Anh) thì bỏ, dồn điểm sang TN.

    Trả (phần còn lại, ghi chú|None)."""
    co = set()
    for m, s in st.items():
        if s["pham_vi"] != "ngoai":
            loai = chuong.get(dm[m]["cd"], {"loai": LOAI})["loai"]
            co.update(x for x in loai if s["pham_vi"] != "cu" or x in ("TN", "DS"))
    bo = [p for p in phan if p["loai"] not in co]
    tn = next((p for p in phan if p["loai"] == "TN" and "TN" in co), None)
    if not bo or not tn:
        return phan, None
    them = round(sum(p["so_cau"] * p["diem_cau"] for p in bo) / tn["diem_cau"])
    con = [dict(p, so_cau=p["so_cau"] + them) if p is tn else p for p in phan if p not in bo]
    return con, (f"Môn này không có dạng cho câu {', '.join(p['loai'] for p in bo)}: "
                 f"thay bằng {them} câu trắc nghiệm (cấu trúc tạm, chờ đề thật).")


def lap(hoc, root, mon="toan", che_do="tong", ma=None, so_cau=None, seed=None, id=None, cau_truc="bgd_ck"):
    ht = hoc.ht
    d = hoc._nap(mon)
    cts, ghi_chu = hoc.cau_truc(mon)  # thiếu cấu trúc riêng thì dùng cấu trúc chung CV 7991 (ghi_chu báo điều đó)
    ct = cts.get(cau_truc)
    if not ct or not d["dm"]:
        raise ApiError(404, "Môn này chưa có cấu trúc đề hoặc dạng", "khong_co_du_lieu")
    dm, pv = d["dm"], d["pv"]
    st = _thong_ke(d["rows"], dm, pv, d["ng"])
    sai = ti_le_sai(os.path.join(root, "du_lieu", "tiendo.json"), mon)
    chuong = pv.get("chuong", {})
    mau = collections.defaultdict(list)
    for r in d["rows"]:
        mau[(r["ma"], r["phan"])].append(r["id"])
        mau[(r["ma"], "*")].append(r["id"])
    rnd = random.Random(seed)
    id = id or hoc.id_de_ke(mon)
    o = []

    def mucs_cua(p, n):
        ms = []
        for m, k in (p.get("muc") or {}).items():
            ms += [m] * k
        if ms and che_do == "tong":
            rnd.shuffle(ms)
        return [ms[i % len(ms)] for i in range(n)] if ms else [None] * n

    if che_do == "dang":
        ds = [m for m in (ma or []) if m in dm]
        if not ds:
            raise ApiError(400, "Chưa chọn dạng nào hợp lệ", "thieu_dang")
        try:
            sc = dict(SO_CAU_MAC_DINH, **{k: int(v) for k, v in (so_cau or {}).items() if k in LOAI})
        except (TypeError, ValueError, AttributeError):
            raise ApiError(400, "so_cau không hợp lệ", "so_cau")
        if not so_cau:
            sc["TN"] = max(len(ds), SO_CAU_MAC_DINH["TN"])
        if sum(sc.values()) <= 0 or sum(sc.values()) > 60:
            raise ApiError(400, "Số câu phải từ 1 đến 60", "so_cau")
        k = 0
        for p in ct["phan"]:
            L = p["loai"]
            n = sc.get(L, 0)
            mucs = mucs_cua(p, n)
            for i in range(n):
                m = ds[k % len(ds)]
                k += 1
                o.append(_o(i, p, L, mucs[i], m, dm[m], st[m], sai, mau))
    else:
        dung, cu_dem = set(), collections.Counter()
        phan, ghi_don = _don_phan(ct["phan"], st, dm, chuong)
        ghi_chu = " ".join(x for x in (ghi_chu, ghi_don) if x) or None
        for p in phan:
            L = p["loai"]
            mucs = mucs_cua(p, p["so_cau"]) if p.get("muc") else []
            cd_dem = collections.Counter()
            trong_phan = set()

            def ung_vien(i, da):
                cand = []
                for m, s in st.items():
                    x = dm[m]
                    c = chuong.get(x["cd"], {"muc": "trong_tam", "loai": list(LOAI)})
                    if s["pham_vi"] == "ngoai" or m in da or L not in c["loai"]:
                        continue
                    if s["pham_vi"] == "cu" and (L in ("TLN", "TL") or (L == "TN" and cu_dem[L] >= 4)
                                                 or (L == "DS" and cu_dem[L] >= 1)):
                        continue
                    w = s["uu_tien"]
                    w *= 1.5 if s["loai"].get(L) else (0.7 if L in ("TN", "DS") else 0.35)
                    if mucs and s["muc"]:
                        w *= 1.4 if s["muc"].get(mucs[i]) else 0.5
                    w *= 1 + 1.5 * sai.get(m, 0)
                    w *= 0.5 ** cd_dem[x["cd"]]
                    cand.append((m, w))
                return cand

            for i in range(p["so_cau"]):
                # hết dạng mới thì cho lặp dạng của phần khác, rồi lặp trong cùng phần: thà lặp còn hơn không ra được đề
                cand = ung_vien(i, dung) or ung_vien(i, trong_phan) or ung_vien(i, ())
                if not cand:
                    raise ApiError(409, f"Hết dạng hợp lệ cho ô {L} {i + 1}: nới pham_vi.json", "het_dang")
                m = rnd.choices([c[0] for c in cand], [c[1] for c in cand])[0]
                dung.add(m)
                trong_phan.add(m)
                cd_dem[dm[m]["cd"]] += 1
                if st[m]["pham_vi"] == "cu":
                    cu_dem[L] += 1
                o.append(_o(i, p, L, mucs[i] if mucs else None, m, dm[m], st[m], sai, mau))
    return {"id": id, "mon": mon, "cau_truc": cau_truc, "ten": ct["ten"], "thoi_gian": ct["thoi_gian"],
            "diem": {p["loai"]: p["diem_cau"] for p in ct["phan"]}, "luat": ct.get("luat", []), "o": o,
            "ghi_chu": ghi_chu}
