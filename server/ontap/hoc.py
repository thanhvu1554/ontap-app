"""Dữ liệu học trong <root>/hethong: gói bundle (ETag), ma trận, mục lục thi, đề, câu luyện, ngữ cảnh chat."""
import copy
import glob
import gzip
import hashlib
import os
import re
import threading
import time

from .util import bo_hs_khoanh, jdump, jload, jsonl, now_ms

MONS = ("toan", "ly", "hoa", "anh")
LOAI = ("TN", "DS", "TLN", "TL")
MA_RE = re.compile(r"^[A-Za-z0-9_.\-]{1,40}$")
PV_TEN = {"trong_tam": "trọng tâm", "cu": "cũ", "ngoai": "ngoài"}
TEN_MON = {"toan": "Toán", "ly": "Vật lí", "hoa": "Hóa học", "anh": "Tiếng Anh"}

# Cấu trúc chung CV 7991 (12 TN · 2 Đ/S · 4 TLN · 3 TL, 90 phút): dùng khi cau_truc_de.json thiếu môn
# và cũng thiếu cả "chung"/"toan" để mượn.
CAU_TRUC_CHUNG = {"bgd_ck": {
    "ten": "Kiểm tra cuối kỳ I – chuẩn CV 7991", "thoi_gian": 90,
    "phan": [
        {"loai": "TN", "ten": "PHẦN I. Câu trắc nghiệm nhiều phương án lựa chọn", "so_cau": 12, "diem_cau": 0.25,
         "muc": {"NB": 8, "TH": 4}},
        {"loai": "DS", "ten": "PHẦN II. Câu trắc nghiệm đúng sai", "so_cau": 2, "diem_cau": 1,
         "muc_y": ["NB", "TH", "TH", "VD"]},
        {"loai": "TLN", "ten": "PHẦN III. Câu trắc nghiệm trả lời ngắn", "so_cau": 4, "diem_cau": 0.5,
         "muc": {"TH": 2, "VD": 2}},
        {"loai": "TL", "ten": "PHẦN IV. Tự luận", "so_cau": 3, "diem_cau": 1, "muc": {"TH": 1, "VD": 2}}],
    "luat": []}}


def _d(x):
    """Chỉ nhận dict (file môn mới tạo có thể là [] hoặc rỗng)."""
    return x if isinstance(x, dict) else {}


def dang_map(taxo):
    """taxonomy -> {ma: {ten, bai, cd, ...}}"""
    out = {}
    for cd, c in _d(taxo).items():
        for d in _d(c).get("dang", []):
            out[d["ma"]] = dict(d, cd=cd)
    return out


def _ghep(x):
    """Danh sách chuỗi hoặc một chuỗi -> một chuỗi."""
    if isinstance(x, str):
        return x
    return " ".join(str(i) for i in x) if isinstance(x, list) else ""


def so_chuong(cd):
    m = re.search(r"\d+", cd)
    return int(m.group()) if m else 0


class Hoc:
    def __init__(self, root):
        self.root = root
        self.ht = os.path.join(root, "hethong")
        self.app_dir = os.path.join(root, "du_lieu", "app")
        self.luyen_dir = os.path.join(self.app_dir, "luyen")
        self.lock = threading.RLock()
        self._sig = {}  # mon -> (t, etag)
        self._cache = {}  # mon -> {etag, gz, derived}
        self.an = set()  # id đề đang ra dở: chưa kiểm xong thì chưa cho thấy
        self._de = {}  # path -> (mtime, size, tom_tat)

    # ---------- đường dẫn / nguồn ----------
    def co_mon(self, mon):
        """Môn hợp lệ (toan/ly/hoa/anh). Chưa có thư mục/dữ liệu vẫn hợp lệ: bundle rỗng."""
        return mon in MONS

    def co_du_lieu(self, mon):
        """Môn đã có ít nhất một dạng trong taxonomy.json."""
        return bool(dang_map(jload(self._p(mon, "taxonomy.json"), {})))

    def mon_co_du_lieu(self):
        return [m for m in MONS if self.co_du_lieu(m)]

    def ten_mon(self, mon):
        return _d(jload(self._p(mon, "meta.json"), {})).get("ten") or TEN_MON.get(mon, mon)

    def cau_truc(self, mon):
        """(cấu trúc đề của môn, ghi chú|None). Thiếu môn trong cau_truc_de.json thì dùng cấu trúc chung CV 7991."""
        f = _d(jload(os.path.join(self.ht, "cau_truc_de.json"), {}))
        if isinstance(f.get(mon), dict) and f[mon]:
            return f[mon], None
        base = f.get("chung") if isinstance(f.get("chung"), dict) and f.get("chung") else None
        base = base or (f.get("toan") if isinstance(f.get("toan"), dict) and f.get("toan") else None)
        ghi = (f"Môn {self.ten_mon(mon)} chưa có cấu trúc đề riêng trong cau_truc_de.json: "
               "dùng cấu trúc chung CV 7991 (12 TN · 2 Đ/S · 4 TLN · 3 TL, 90 phút).")
        return copy.deepcopy(base or CAU_TRUC_CHUNG), ghi

    def _p(self, mon, *a):
        return os.path.join(self.ht, mon, *a)

    def _nguon(self, mon):
        fs = [self._p(mon, f) for f in ("meta.json", "pham_vi.json", "nguon.json", "taxonomy.json")]
        fs += [self._p(mon, "sgk", "muc_luc.json"), self._p(mon, "ma_tran", "all.jsonl"),
               os.path.join(self.ht, "cau_truc_de.json")]
        fs += sorted(glob.glob(self._p(mon, "kienthuc", "*.json")))
        fs += sorted(glob.glob(self._p(mon, "tom_tat", "*.json")))
        fs += sorted(glob.glob(self._p(mon, "de", "*.json")))
        fs += sorted(glob.glob(os.path.join(self.luyen_mon(mon), "*.json")))
        return fs

    def etag(self, mon, tuoi=1.0):
        """ETag = hash (đường dẫn, mtime, size) của mọi file nguồn. tuoi=0 buộc quét lại."""
        now = time.time()
        with self.lock:
            c = self._sig.get(mon)
            if c and now - c[0] < tuoi:
                return c[1]
        h = hashlib.sha1()
        for f in self._nguon(mon):
            try:
                st = os.stat(f)
            except OSError:
                continue
            if os.path.basename(f)[:-5] in self.an:
                continue
            h.update(f"{os.path.relpath(f, self.root)}|{st.st_mtime_ns}|{st.st_size}\n".encode())
        tag = '"b-%s"' % h.hexdigest()[:8]
        with self.lock:
            self._sig[mon] = (now, tag)
        return tag

    def invalidate(self):
        with self.lock:
            self._sig.clear()

    # ---------- đề ----------
    def ds_de(self, mon):
        out = []
        for f in sorted(glob.glob(self._p(mon, "de", "*.json"))):
            if os.path.basename(f)[:-5] in self.an:
                continue
            try:
                st = os.stat(f)
            except OSError:
                continue
            c = self._de.get(f)
            if not c or c[0] != st.st_mtime_ns or c[1] != st.st_size:
                d = jload(f)
                if not isinstance(d, dict) or "id" not in d:
                    continue
                c = (st.st_mtime_ns, st.st_size, {
                    "id": d["id"], "ten": d.get("ten", d["id"]), "so_cau": len(d.get("cau", [])),
                    "thoi_gian": d.get("thoi_gian", 0), "tao_luc": int(st.st_mtime * 1000),
                    "nguon": "claude" if d.get("cau_truc") else "tay"}, f)
                self._de[f] = c
            out.append(c[2])
        return out

    def duong_de(self, mon, de_id):
        if not MA_RE.match(de_id) or de_id in self.an:
            return None
        for f in glob.glob(self._p(mon, "de", "*.json")):
            if os.path.basename(f)[:-5] == de_id or (jload(f, {}) or {}).get("id") == de_id:
                return f
        return None

    def id_de_ke(self, mon, da_giu=()):
        """toan-dNN kế tiếp chưa dùng (xét file đề, file khung và id đã giữ chỗ)."""
        so = 0
        pat = re.compile(re.escape(mon) + r"-d(\d+)")
        for d in self.ds_de(mon):
            m = pat.fullmatch(d["id"])
            so = max(so, int(m.group(1)) if m else 0)
        for f in glob.glob(self._p(mon, "de", "khung", "*.json")):
            m = pat.fullmatch(os.path.basename(f)[:-5])
            so = max(so, int(m.group(1)) if m else 0)
        for x in da_giu:
            m = pat.fullmatch(x)
            so = max(so, int(m.group(1)) if m else 0)
        return f"{mon}-d{so + 1:02d}"

    # ---------- câu luyện ----------
    def luyen_mon(self, mon):
        """Toán giữ chỗ cũ du_lieu/app/luyen/<ma>.json; môn khác: du_lieu/app/luyen/<mon>/<ma>.json (mã dạng có thể trùng giữa các môn)."""
        return self.luyen_dir if mon == "toan" else os.path.join(self.luyen_dir, mon)

    def file_luyen(self, ma, mon="toan"):
        return os.path.join(self.luyen_mon(mon), f"{ma}.json") if MA_RE.match(ma) and mon in MONS else None

    def luyen_dem(self, mon="toan"):
        out = {}
        for f in glob.glob(os.path.join(self.luyen_mon(mon), "*.json")):
            d = jload(f, {})
            n = len(d.get("cau", [])) if isinstance(d, dict) else 0
            if n:
                out[os.path.basename(f)[:-5]] = {"so_cau": n}
        return out

    def luyen(self, ma, mon="toan"):
        f = self.file_luyen(ma, mon)
        d = jload(f, None) if f else None
        return {"ma": ma, "cau": d.get("cau", []) if isinstance(d, dict) else []}

    # ---------- thống kê ----------
    def _nap(self, mon):
        taxo = _d(jload(self._p(mon, "taxonomy.json"), {}))
        return {
            "taxo": taxo, "dm": dang_map(taxo),
            "pv": _d(jload(self._p(mon, "pham_vi.json"), {})),
            "ng": _d(jload(self._p(mon, "nguon.json"), {})),
            "rows": jsonl(self._p(mon, "ma_tran", "all.jsonl")),
        }

    @staticmethod
    def tan_suat(d):
        """Chỉ trang 'de' theo nguon.json mới là đề thật (NguonDe); phiếu chỉ cộng vào 'tong'."""
        src = d["ng"].get("nguon", {})
        out = {ma: {"de_that": 0, "tong": 0, "theo_loai": dict.fromkeys(LOAI, 0)} for ma in d["dm"]}
        for r in d["rows"]:
            s = out.get(r.get("ma"))
            if s is None:
                continue
            s["tong"] += 1
            if r.get("trang") in src.get(r.get("src"), {}).get("de", []):
                s["de_that"] += 1
                if r.get("phan") in s["theo_loai"]:
                    s["theo_loai"][r["phan"]] += 1
        return out

    @staticmethod
    def pham_vi_dang(d, ma):
        x = d["dm"][ma]
        c = d["pv"].get("chuong", {}).get(x["cd"], {"muc": "trong_tam", "trong_so": 1.0})
        return d["pv"].get("ngoai_khung", {}).get(ma, c["muc"]), c

    def _co_kt(self, mon):
        out = set()
        for f in glob.glob(self._p(mon, "kienthuc", "*.json")):
            k = jload(f, {})
            for x in k.get("dang", []) if isinstance(k, dict) else []:
                if x.get("cach_lam"):
                    out.add(x.get("id"))
        return out

    def _dan_xuat(self, mon):
        """Phần tính từ nguồn, cache theo ETag: tan_suat, ma trận, mục lục thi."""
        tag = self.etag(mon)
        with self.lock:
            c = self._cache.get(mon)
            if c and c["etag"] == tag and "derived" in c:
                return c["derived"]
        d = self._nap(mon)
        ts = self.tan_suat(d)
        luyen = self.luyen_dem(mon)
        der = {"tan_suat": ts, "matran": self._matran(mon, d, ts, luyen, self._co_kt(mon)),
               "mucluc_thi": self._mucluc(mon, d, ts, vang=self._vang(mon)), "luyen": luyen}
        with self.lock:
            self._cache[mon] = {"etag": tag, "derived": der}
        return der

    # ---------- ma trận ----------
    @staticmethod
    def _matran(mon, d, ts, luyen, co_kt):
        hang = []
        for cd in sorted(d["taxo"], key=so_chuong):
            c = d["taxo"][cd]
            cv = d["pv"].get("chuong", {}).get(cd, {"muc": "trong_tam", "trong_so": 1.0})
            dang = []
            for x in c.get("dang", []):
                ma = x["ma"]
                s = ts[ma]
                dang.append({"ma": ma, "ten": x["ten"], "bai": x.get("bai"), "de_that": s["de_that"],
                             "theo_loai": s["theo_loai"], "co_kien_thuc": ma in co_kt,
                             "so_luyen": luyen.get(ma, {}).get("so_cau", 0),
                             "pham_vi": Hoc.pham_vi_dang(d, ma)[0]})
            hang.append({"cd": cd, "ten": c.get("ten", cd), "pham_vi": cv["muc"],
                         "trong_so": cv.get("trong_so", 1.0), "dang": dang})
        return {"hang": hang, "cot": list(LOAI)}

    def matran(self, mon):
        return self._dan_xuat(mon)["matran"]

    def _vang(self, mon):
        """Mã các dạng hạng 'vang' trên toàn đề (tóm tắt 80/20)."""
        out = set()
        for f in glob.glob(self._p(mon, "tom_tat", "*.json")):
            for x in _d(jload(f, {})).get("dang", []):
                if x.get("hang") == "vang":
                    out.add(x.get("ma"))
        return out

    # ---------- mục lục kiến thức thi (≤ 6 KB) ----------
    @staticmethod
    def _mucluc(mon, d, ts, gioi_han=6000, vang=frozenset()):
        meta_ky = d["pv"].get("ky_thi", "")
        for ten_max in (60, 48, 40, 32, 24):
            dong = [f"# Mục lục kiến thức thi ({mon}) · {meta_ky}",
                    "Mỗi dạng: mã Tên [bài SGK · số lần ra trong ĐỀ THẬT/tổng câu đã chép]. "
                    "Phạm vi: trọng tâm = học sau giữa kỳ (vào cả tự luận); cũ = đã thi giữa kỳ (chủ yếu TN); ngoài = không thi. "
                    "★ = dạng vàng theo 80/20 (20% dạng mang nhiều điểm nhất): ưu tiên khi gợi ý ôn."]
            for cd in sorted(d["taxo"], key=so_chuong):
                c = d["taxo"][cd]
                cv = d["pv"].get("chuong", {}).get(cd, {"muc": "trong_tam"})
                bai = ",".join(str(b) for b in c.get("bai", []))
                dong.append(f"## {cd} {c.get('ten', '')} · {PV_TEN.get(cv['muc'], cv['muc'])} · SGK bài {bai}")
                for x in c.get("dang", []):
                    s = ts[x["ma"]]
                    pv = Hoc.pham_vi_dang(d, x["ma"])[0]
                    ten = x["ten"] if len(x["ten"]) <= ten_max else x["ten"][:ten_max - 1] + "…"
                    # chỉ ghi phạm vi riêng khi khác phạm vi của chương
                    ghi = f" ({PV_TEN.get(pv, pv)})" if pv != cv["muc"] else ""
                    sao = "★" if x["ma"] in vang else ""
                    dong.append(f"{sao}{x['ma']} {ten}{ghi} [b{x.get('bai')} · {s['de_that']}/{s['tong']}]")
            txt = "\n".join(dong) + "\n"
            if len(txt.encode("utf-8")) <= gioi_han:
                return txt
        return txt.encode("utf-8")[:gioi_han].decode("utf-8", "ignore")

    def mucluc_thi(self, mon="toan"):
        return self._dan_xuat(mon)["mucluc_thi"]

    # ---------- bundle ----------
    def bundle(self, mon):
        """(etag, gzip bytes). Nén một lần, giữ RAM tới khi nguồn đổi."""
        tag = self.etag(mon)
        with self.lock:
            c = self._cache.get(mon)
            if c and c["etag"] == tag and "gz" in c:
                return tag, c["gz"]
        d = self._nap(mon)
        der = self._dan_xuat(mon)
        ct, ct_ghi = self.cau_truc(mon)
        kt = {}
        for f in sorted(glob.glob(self._p(mon, "kienthuc", "*.json"))):
            kt[os.path.basename(f)[:-5]] = jload(f, {})
        tt = {}  # tóm tắt 80/20 (tools/tom_tat_8020.py)
        for f in sorted(glob.glob(self._p(mon, "tom_tat", "*.json"))):
            tt[os.path.basename(f)[:-5]] = jload(f, {})
        that = []
        for r in d["rows"]:
            x = {k: r.get(k) for k in ("id", "ma", "phan", "muc_do", "tom_tat", "src", "trang")}
            if not bo_hs_khoanh(r.get("dap_an")):
                x["dap_an"] = r["dap_an"]
            if r.get("hinh"):
                x["hinh"] = True
            that.append(x)
        obj = {"etag": tag, "mon": mon, "tao_luc": now_ms(),
               "meta": _d(jload(self._p(mon, "meta.json"), {})),
               "muc_luc": jload(self._p(mon, "sgk", "muc_luc.json"), {}),
               "pham_vi": d["pv"], "cau_truc": ct, "cau_truc_ghi_chu": ct_ghi, "co_du_lieu": bool(d["dm"]),
               "taxonomy": d["taxo"],
               "tan_suat": der["tan_suat"], "kienthuc": kt, "tom_tat": tt, "cau_that": that,
               "de": self.ds_de(mon), "luyen": der["luyen"]}
        gz = gzip.compress(jdump(obj).encode("utf-8"), 6)
        with self.lock:
            old = self._cache.get(mon, {})
            self._cache[mon] = dict(old, etag=tag, gz=gz, derived=der)
        return tag, gz

    # ---------- ngữ cảnh cho chat ----------
    def ngu_canh(self, mon, ma=None, cau_id=None, che_do=None):
        """Văn bản chèn vào lượt user: nội dung dạng/câu học sinh đang xem."""
        out = []
        if ma:
            dm = dang_map(jload(self._p(mon, "taxonomy.json"), {}))
            x = dm.get(ma)
            if x:
                out.append(f"Dạng {ma}: {x['ten']} (SGK bài {x.get('bai')}, chương {x['cd']})")
                k = _d(jload(self._p(mon, "kienthuc", f"{x['cd']}.json"), {}))
                for dg in k.get("dang", []):
                    if _d(dg).get("id") == ma:
                        vd = _d(dg.get("vi_du"))
                        bits = ["Cách làm: " + _ghep(dg.get("cach_lam")),
                                "Lỗi hay sai: " + _ghep(dg.get("loi_hay_sai")),
                                f"Ví dụ: {vd.get('de', '')} → {vd.get('giai', '')}"]
                        out.append("\n".join(bits)[:2500])
                tt = _d(jload(self._p(mon, "tom_tat", f"{x['cd']}.json"), {}))
                for dg in tt.get("dang", []):
                    if _d(dg).get("ma") == ma:  # phần chốt 80/20 của dạng
                        out.append(f"Chốt 80/20 (hạng {dg.get('hang')}): " + _ghep(dg.get("chot"))
                                   + f" Mẹo: {dg.get('meo', '')} Bẫy: {dg.get('bay', '')}")
        if cau_id and MA_RE.match(cau_id):
            r = next((r for r in jsonl(self._p(mon, "ma_tran", "all.jsonl")) if r.get("id") == cau_id), None)
            if r:
                out.append(f"Câu thật {cau_id} (dạng {r.get('ma')}, mức {r.get('muc_do')}): {r.get('tom_tat')}")
            else:
                for c in self.luyen(ma or "", mon).get("cau", []):
                    if c.get("id") == cau_id:
                        out.append(f"Câu luyện {cau_id}: {c.get('de')} {c.get('pa', '')}")
        if not out:
            return ""
        return "[Bối cảnh học sinh đang xem" + (f", chế độ {che_do}" if che_do else "") + "]\n" + "\n".join(out)
