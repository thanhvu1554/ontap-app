"""Tiến độ học: du_lieu/tiendo.json, gộp (không ghi đè). Giữ tương thích web cũ (PUT /api/tiendo)."""
import os
import shutil
import threading
import time

from .util import ghi_json, jload, now_ms


def _khoa(x):
    # kiểu cũ: ts|deId (giữ nguyên để không nhân đôi dữ liệu cũ); kiểu v1 thêm cauId (nhiều câu cùng ts)
    # app iOS gửi snake_case (de_id, cau_id), web cũ camelCase: nhận cả hai, không thì cả đề gộp còn một câu
    de, cau = x.get("deId", x.get("de_id")), x.get("cauId", x.get("cau_id"))
    k = f"{x['ts']}|{de}"
    return k + f"|{cau}" if cau is not None else k


def _kieu_v1(x):
    """Bản ghi phẳng của app (web cũ ghi cả đề trong `items`, app không giải mã được)."""
    return bool(x.get("ma")) and x.get("cauId", x.get("cau_id")) is not None


def gop(a, b):
    reset = max(a.get("reset") or 0, b.get("reset") or 0)
    m = {}
    for x in (a.get("attempts") or []) + (b.get("attempts") or []):
        if isinstance(x, dict) and isinstance(x.get("ts"), (int, float)) and x["ts"] >= reset:
            m[_khoa(x)] = x
    out = {"attempts": sorted(m.values(), key=lambda x: x["ts"])}
    if reset:
        out["reset"] = reset
    return out


class Tiendo:
    def __init__(self, root):
        self.dir = os.path.join(root, "du_lieu")
        self.path = os.path.join(self.dir, "tiendo.json")
        self.lock = threading.Lock()

    def doc(self):
        d = jload(self.path, None)
        if isinstance(d, dict) and isinstance(d.get("attempts"), list):
            return d
        if os.path.exists(self.path):  # file hỏng: cất riêng, không để lần ghi sau đè mất
            os.replace(self.path, f"{self.path}.hong-{int(time.time())}")
        return {"attempts": []}

    def _ghi(self, o):
        if os.path.exists(self.path):  # sao lưu mỗi ngày 1 bản
            bak = os.path.join(self.dir, "bak", f'tiendo_{time.strftime("%Y%m%d")}.json')
            if not os.path.exists(bak):
                os.makedirs(os.path.dirname(bak), exist_ok=True)
                shutil.copy2(self.path, bak)
        ghi_json(self.path, o)

    def gop_vao(self, moi):
        with self.lock:
            o = gop(self.doc(), moi)
            self._ghi(o)
            return o

    def moi_hon(self, since):
        with self.lock:
            return {"attempts": [a for a in self.doc()["attempts"] if a["ts"] > since and _kieu_v1(a)], "now": now_ms()}

    def lay(self):
        with self.lock:
            return self.doc()
