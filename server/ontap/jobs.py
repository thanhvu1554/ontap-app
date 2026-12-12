"""Job dài: ra_de, luyen, nap. Dựng prompt cho Claude, theo dõi tiến trình, kiểm file đầu ra."""
import os
import re
import shutil
import threading
import time

from . import claude_runner as cr
from . import tep
from . import khung as khung_mod
from .hoc import LOAI, MA_RE
from .prompts import SYSTEM_JOB, ghi_neu_doi, job_luyen, job_nap, job_ra_de
from .util import ApiError, ghi_json, jload, now_ms

BUOC = {"Bash": "Đang kiểm đáp số bằng Python", "Write": "Đang ghi file", "Edit": "Đang ghi file",
        "Read": "Đang đọc tài liệu", "Grep": "Đang tìm dữ liệu", "Glob": "Đang tìm dữ liệu"}
TOI_DA_JOB = 4  # job chờ + chạy cùng lúc: bấm lặp hay mất mạng gửi lại cũng không đốt hết quota
MUC = ("NB", "TH", "VD", "VDC")


def kiem_cau(c, ma_doi=None):
    """Trả danh sách lỗi của một câu (kiểu Cau trong SCHEMA.md)."""
    if not isinstance(c, dict):
        return ["câu không phải object"]
    e = []
    for k in ("id", "loai", "dang", "muc", "de", "loi_giai"):
        if not isinstance(c.get(k), str) or not c[k].strip():
            e.append(f"thiếu {k}")
    L = c.get("loai")
    if L not in LOAI:
        e.append("loai sai")
    if c.get("muc") not in MUC:
        e.append("muc sai")
    if ma_doi and c.get("dang") != ma_doi:
        e.append(f"dang phải là {ma_doi}")
    if L == "TN" and not (isinstance(c.get("pa"), list) and len(c["pa"]) == 4 and c.get("dap_an") in tuple("ABCD")):
        e.append("TN cần pa (4) và dap_an A-D")
    if L == "DS" and not (isinstance(c.get("y"), list) and len(c["y"]) == 4 and
                          all(isinstance(y, dict) and isinstance(y.get("d"), bool) and y.get("t") for y in c["y"])):
        e.append("DS cần y gồm 4 ý {t,d,gt}")
    if L == "TLN" and not (isinstance(c.get("dap_an"), str) and c["dap_an"].strip()):
        e.append("TLN cần dap_an")
    return [f"câu {c.get('id', '?')}: {x}" for x in e]


class Job:
    def __init__(self, jid, stream, loai, model, params):
        self.id, self.stream, self.loai, self.model, self.params = jid, stream, loai, model, params
        self.trang_thai = "cho"
        self.tao_luc = now_ms()
        self.ket_qua = None
        self.loi = None
        self.task = None
        self.n_tool = 0
        self.t0 = time.time()

    def tom_tat(self):
        d = {"id": self.id, "loai": self.loai, "model": self.model, "trang_thai": self.trang_thai,
             "tao_luc": self.tao_luc, "stream": f"/api/v1/stream/{self.id}"}
        if self.ket_qua:
            d["ket_qua"] = self.ket_qua
        if self.loi:
            d["loi"] = self.loi
        return d


class Jobs:
    def __init__(self, app):
        self.app = app
        self.lock = threading.Lock()
        self.ds = []
        self.giu = app.hoc.an  # id đề đang ra dở: giữ chỗ và ẩn khỏi app tới khi kiểm xong

    def list(self):
        with self.lock:
            return [j.tom_tat() for j in reversed(self.ds[-50:])]

    # ---------- tạo job ----------
    def tao(self, body, theo=None):
        """`theo(su_kien, data)`: báo progress/xong/loi cho người gọi (vd lượt chat)."""
        app = self.app
        loai = body.get("loai")
        if loai not in ("ra_de", "luyen", "nap"):
            raise ApiError(400, "Loại job không hợp lệ", "loai")
        model = body.get("model") or app.mac_dinh(loai)
        if model not in {m["id"] for m in app.models()[loai]}:
            raise ApiError(400, f"Model không hợp lệ: {model}", "model")
        with self.lock:
            if sum(j.trang_thai in ("cho", "chay") for j in self.ds) >= TOI_DA_JOB:
                raise ApiError(429, "Đang có nhiều việc chờ rồi, đợi xong bớt đã nhé", "qua_nhieu")
        mon = body.get("mon") or "toan"
        if not app.hoc.co_mon(mon):
            raise ApiError(404, "Không có môn này", "mon")
        chuan = getattr(self, "_" + loai)(body, mon)  # -> (prompt, params, kiem_tra)
        prompt, params, kiem = chuan
        jid, stream = app.hub.new("j")
        params["mon"] = mon
        job = Job(jid, stream, loai, model, params)
        job.theo = theo
        app.hub.objs[jid] = job
        with self.lock:
            self.ds.append(job)
        stream.emit("start", {"job_id": jid, "loai": loai, "model": model})
        sf = ghi_neu_doi(os.path.join(app.hoc.app_dir, "prompt", "job.md"), SYSTEM_JOB)
        t = cr.Task("job", jid, model, prompt, sf, cr.TOOLS_JOB, timeout=1500)
        job.task = t
        t.on_queue = lambda n: stream.emit("queue", {"vi_tri": n})
        t.on_start = lambda: self._doi(job, "chay")
        t.on_tool = lambda name, inp: self._tool(job, name)
        t.on_done = lambda res: self._xong(job, res, kiem)
        t.on_error = lambda loi, ma: self._loi(job, loi, ma)
        ahead = app.runner.submit(t)
        if ahead:
            stream.emit("queue", {"vi_tri": ahead})
        self._doi(job, "cho")
        return job

    def _ra_de(self, body, mon):
        kh = body.get("khung")
        o = kh.get("o") if isinstance(kh, dict) else None
        dm = self.app.hoc._nap(mon)["dm"]
        if not isinstance(o, list) or not 1 <= len(o) <= 60 or not all(
                isinstance(x, dict) and x.get("loai") in LOAI and x.get("dang") in dm for x in o):
            raise ApiError(400, "Khung không hợp lệ (cần o[] có loai và dang đúng taxonomy)", "khung")
        with self.lock:
            de_id = self.app.hoc.id_de_ke(mon, self.giu)
            self.giu.add(de_id)
        kh = dict(kh, id=de_id, mon=mon)
        ghi_json(os.path.join(self.app.hoc.ht, mon, "de", "khung", f"{de_id}.json"), kh, indent=1)
        path = os.path.join(self.app.hoc.ht, mon, "de", f"{de_id}.json")

        def kiem(res):
            d = jload(path)
            if not isinstance(d, dict):
                return f"Chưa thấy file đề {de_id}.json hoặc JSON hỏng"
            if d.get("id") != de_id:
                return f"id trong đề là {d.get('id')}, cần {de_id}"
            cau = d.get("cau")
            if not isinstance(cau, list) or len(cau) != len(o):
                return f"Đề có {len(cau) if isinstance(cau, list) else 0} câu, khung có {len(o)} ô"
            e = [x for c in cau for x in kiem_cau(c)]
            for c, ob in zip(cau, o):
                if isinstance(c, dict) and c.get("loai") != ob["loai"]:
                    e.append(f"câu {c.get('id')}: loại {c.get('loai')} khác ô ({ob['loai']})")
            if e:
                return "Đề chưa hợp lệ: " + "; ".join(e[:5])
            # trường đầu đề mà app bắt buộc: Claude quên thì lấy từ khung, khỏi bỏ cả đề
            du = {"mon": mon, "ten": kh.get("ten") or f"Đề {de_id}", "thoi_gian": kh.get("thoi_gian") or 90,
                  "diem": kh.get("diem") or {}, "cau_truc": kh.get("cau_truc") or "bgd_ck"}
            kieu = {"thoi_gian": int, "diem": dict}
            sua = {k: v for k, v in du.items() if not d.get(k) or not isinstance(d[k], kieu.get(k, str))}
            if sua:
                ghi_json(path, {**d, **sua}, indent=1)
            return {"de_id": de_id}

        return job_ra_de(de_id, kh.get("cau_truc", "bgd_ck"), mon), {"de_id": de_id}, kiem

    def _luyen(self, body, mon):
        ma = str(body.get("ma") or "")
        x = self.app.hoc._nap(mon)["dm"].get(ma)
        if not x:
            raise ApiError(400, f"Không có dạng {ma}", "ma")
        try:
            so = int(body.get("so_cau") or 8)
        except (TypeError, ValueError):
            so = 0
        if not 1 <= so <= 20:
            raise ApiError(400, "so_cau phải từ 1 đến 20", "so_cau")
        muc = [m for m in (body.get("muc") or ["TH", "VD"]) if m in MUC] or ["TH", "VD"]
        lc = [m for m in (body.get("loai_cau") or ["TN", "TLN"]) if m in LOAI] or ["TN", "TLN"]
        f = self.app.hoc.file_luyen(ma, mon)
        truoc = self.app.hoc.luyen(ma, mon)["cau"]
        if os.path.exists(f):  # sao lưu trước khi nối thêm
            bak = os.path.join(os.path.dirname(f), ".bak")
            os.makedirs(bak, exist_ok=True)
            shutil.copy2(f, os.path.join(bak, f"{ma}_{int(time.time())}.json"))
        ids = {c.get("id") for c in truoc}

        def kiem(res):
            sau = self.app.hoc.luyen(ma, mon)["cau"]
            moi = [c for c in sau if c.get("id") not in ids]
            if len(sau) < len(truoc) or not moi:
                return "Claude chưa thêm câu nào vào file luyện"
            e = [m for c in moi for m in kiem_cau(c, ma)]
            if e:
                return "Câu luyện chưa hợp lệ: " + "; ".join(e[:5])
            return {"ma": ma, "them": len(moi)}

        return job_luyen(ma, x["ten"], so, muc, lc, len(truoc), mon), {"ma": ma, "mon": mon}, kiem

    def _nap(self, body, mon):
        anh = [a for a in (body.get("anh") or []) if isinstance(a, str)]
        if not anh:
            raise ApiError(400, "Chưa có ảnh hay tệp nào", "thieu_anh")
        kieu = body.get("kieu") if body.get("kieu") in ("vo", "de") else "vo"
        inbox = os.path.join(self.app.root, "inbox")
        os.makedirs(inbox, exist_ok=True)
        ngay, ds = time.strftime("%Y%m%d"), []
        for i, a in enumerate(anh, 1):
            src = self.app.duong_upload(a)
            if not src:
                raise ApiError(400, f"Không có tệp {a}", "anh")
            ten = f"{mon}_app_{ngay}_{int(time.time()) % 100000}_{i:02d}{os.path.splitext(a)[1]}"
            dich = os.path.join(inbox, ten)
            shutil.copy2(src, dich)
            ds.append("inbox/" + ten)
            if not ten.endswith((".jpg", ".png", ".webp")):  # PDF/Word: kèm ảnh trang + chữ đã trích
                try:
                    ds += ["  ↳ " + os.path.relpath(x, self.app.root) if os.path.isabs(x) else "  ↳ " + x for x in tep.chuan_bi(dich)]
                except Exception as e:
                    raise ApiError(400, f"Không đọc được tệp {a}: {e}", "dinh_dang")

        def kiem(res):
            return {"tom_tat": (res.get("text") or "").strip()[:800] or "Đã xử lý xong."}

        return job_nap(mon, kieu, ds, str(body.get("ghi_chu") or "")[:500]), {"anh": ds}, kiem

    # ---------- callback ----------
    def _doi(self, job, tt):
        job.trang_thai = tt
        self.app.events.emit("job", {"job_id": job.id, "trang_thai": tt})

    def _tool(self, job, name):
        job.n_tool += 1
        job.stream.emit("think", {"t": f"Đang dùng {name}…"})
        p = {"buoc": BUOC.get(name, f"Đang dùng {name}"), "phan_tram": min(90, 5 + 5 * job.n_tool)}
        job.stream.emit("progress", p)
        self._bao(job, "progress", p)

    def _xong(self, job, res, kiem):
        try:
            r = kiem(res)
        except Exception as e:  # đầu ra méo kiểu gì cũng phải báo lỗi, không để job treo
            r = f"Không kiểm được đầu ra: {e}"
        if isinstance(r, str):
            return self._loi(job, r, "dau_ra_hong")
        job.ket_qua = r
        self._hien(job)
        job.trang_thai = "xong"
        job.stream.emit("progress", {"buoc": "Xong", "phan_tram": 100})
        job.stream.emit("done", {"ket_qua": r, "giay": round(time.time() - job.t0, 1)})
        job.stream.close()
        self.app.events.emit("job", {"job_id": job.id, "trang_thai": "xong"})
        self.app.hoc.invalidate()
        self.app.bao_bundle(force=True)
        self._bao(job, "xong", r)

    def _loi(self, job, loi, ma):
        if job.trang_thai in ("xong", "loi"):
            return
        job.trang_thai, job.loi = "loi", loi
        self._cat_de_hong(job)
        job.stream.emit("error", {"loi": loi, "ma": ma})
        job.stream.close()
        self.app.events.emit("job", {"job_id": job.id, "trang_thai": "loi"})
        self._bao(job, "loi", loi)

    @staticmethod
    def _bao(job, su_kien, data):
        f = getattr(job, "theo", None)
        if f:
            try:
                f(su_kien, data)
            except Exception:
                pass

    def _hien(self, job):
        """Thôi giữ chỗ/ẩn đề của job (kiểm đạt, hoặc file hỏng đã cất đi)."""
        if job.loai == "ra_de":
            with self.lock:
                self.giu.discard(job.params.get("de_id"))
            self.app.hoc.invalidate()

    def _cat_de_hong(self, job):
        """Đề không đạt: cất vào de/.hong/ (không xóa) để không lọt vào danh sách đề."""
        if job.loai != "ra_de":
            return
        f = os.path.join(self.app.hoc.ht, job.params["mon"], "de", f"{job.params['de_id']}.json")
        if os.path.exists(f):
            d = os.path.join(os.path.dirname(f), ".hong")
            try:
                os.makedirs(d, exist_ok=True)
                os.replace(f, os.path.join(d, f"{job.params['de_id']}.{int(time.time())}.json"))
            except OSError:
                return  # không cất được thì cứ để ẩn
        self._hien(job)

    def huy(self, job):
        self.app.runner.cancel(job.task)
