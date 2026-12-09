"""Trạng thái chung của server: dữ liệu học, tiến độ, chat, runner Claude, job, luồng sự kiện."""
import os
import re
import threading
import time
import uuid

from . import claude_runner as cr
from .chats import ChatStore
from .hoc import MONS, Hoc
from .jobs import Jobs
from .streams import Hub
from .tiendo import Tiendo
from .util import VER, ApiError, jload

MODELS = {
    "chat": [{"id": "sonnet-medium", "ten": "Sonnet · vừa", "model": "sonnet", "effort": "medium", "mac_dinh": True},
             {"id": "haiku-high", "ten": "Haiku · nhanh", "model": "haiku", "effort": "high"}],
    "ra_de": [{"id": "haiku-high", "ten": "Haiku · high", "mac_dinh": True},
              {"id": "sonnet-medium", "ten": "Sonnet · medium"}],
    "luyen": [{"id": "haiku-high", "ten": "Haiku · high", "mac_dinh": True},
              {"id": "sonnet-medium", "ten": "Sonnet · medium"}],
    "nap": [{"id": "sonnet-medium", "ten": "Sonnet · medium", "mac_dinh": True},
            {"id": "haiku-xhigh", "ten": "Haiku · xhigh"}],
}
UPLOAD_RE = re.compile(r"^u_[0-9a-f]{8,}\.(jpg|png|webp)$")


def mem_mb():
    """RAM trống/tổng (MB) của máy chủ."""
    try:
        d = {}
        with open("/proc/meminfo") as f:
            for line in f:
                k, v = line.split(":")
                d[k] = int(v.split()[0]) // 1024
        return {"free": d.get("MemAvailable", d.get("MemFree", 0)), "total": d.get("MemTotal", 0)}
    except OSError:
        pass
    try:  # Windows (máy dev)
        import ctypes

        class MS(ctypes.Structure):
            _fields_ = [("l", ctypes.c_ulong), ("p", ctypes.c_ulong), ("tot", ctypes.c_ulonglong),
                        ("av", ctypes.c_ulonglong)] + [(f"x{i}", ctypes.c_ulonglong) for i in range(5)]
        m = MS()
        m.l = ctypes.sizeof(MS)
        ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(m))
        return {"free": m.av // 2**20, "total": m.tot // 2**20}
    except Exception:
        return {"free": 0, "total": 0}


class App:
    def __init__(self, root, key=None):
        self.root = os.path.abspath(root)
        self.key = key
        self.hoc = Hoc(self.root)
        self.tiendo = Tiendo(self.root)
        self.chats = ChatStore(self.root)
        self.hub = Hub()
        self.events = self.hub.events
        self.runner = cr.Runner(self.root, on_state=lambda busy, q: self.events.emit("claude", {"busy": busy, "queue": q}))
        self.jobs = Jobs(self)
        self.upload_dir = os.path.join(self.root, "du_lieu", "app", "upload")
        self._etag_cu = {}
        self._stop = threading.Event()

    # ---------- model ----------
    def models(self):
        return MODELS

    def mac_dinh(self, loai):
        return next(m["id"] for m in MODELS[loai] if m.get("mac_dinh"))

    # ---------- upload ----------
    def duong_upload(self, uid):
        if not UPLOAD_RE.match(uid or ""):
            return None
        p = os.path.join(self.upload_dir, uid)
        return p if os.path.exists(p) else None

    def luu_anh(self, data, ctype):
        ext = {"image/jpeg": "jpg", "image/jpg": "jpg", "image/png": "png", "image/webp": "webp"}.get(ctype)
        if not ext:
            raise ApiError(415, "Chỉ nhận ảnh JPEG/PNG/WebP", "dinh_dang")
        if data[:3] != b"\xff\xd8\xff" and ext == "jpg":
            raise ApiError(400, "File không phải JPEG", "dinh_dang")
        uid = f"u_{uuid.uuid4().hex[:10]}.{ext}"
        os.makedirs(self.upload_dir, exist_ok=True)
        with open(os.path.join(self.upload_dir, uid), "wb") as f:
            f.write(data)
        return uid

    # ---------- sức khỏe ----------
    def health(self):
        mons = self.hoc.mon_co_du_lieu()
        etags = {m: self.hoc.etag(m) for m in mons}
        # bundle_etag giữ cho app cũ (= Toán); mon / bundle_etags cho app đa môn
        ky = (self.hoc_meta() or {}).get("ky_thi")
        return {"ok": True, "ver": VER, "bundle_etag": etags.get("toan"), "mon": mons, "bundle_etags": etags,
                "mon_ho_tro": list(MONS), "claude": self.runner.status(), "mem_mb": mem_mb(), "ky_thi": ky,
                "cap_nhat": jload(os.path.expanduser("~/.ota.json"))}

    def hoc_meta(self):
        """meta của Toán (nếu có), không thì của môn có dữ liệu đầu tiên / môn đầu tiên có meta."""
        for m in ["toan"] + list(MONS):
            d = jload(os.path.join(self.hoc.ht, m, "meta.json"), {})
            if isinstance(d, dict) and d.get("ky_thi"):
                return d
        return {}

    # ---------- sự kiện toàn cục ----------
    def bao_bundle(self, force=False):
        for mon in MONS:
            if os.path.isdir(os.path.join(self.hoc.ht, mon)):
                tag = self.hoc.etag(mon, tuoi=0)
                if self._etag_cu.get(mon) != tag:
                    if mon in self._etag_cu:
                        self.events.emit("bundle", {"etag": tag, "mon": mon})
                    self._etag_cu[mon] = tag
                elif force:
                    self.events.emit("bundle", {"etag": tag, "mon": mon})

    def _quet(self):
        while not self._stop.wait(5):
            try:
                self.bao_bundle()
                self.hub.purge()
            except Exception:
                pass

    def start(self):
        self.bao_bundle()  # ghi etag ban đầu (chưa phát event)
        threading.Thread(target=self._quet, daemon=True, name="quet").start()

    def stop(self):
        self._stop.set()
        self.runner.dong()
