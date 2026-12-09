"""Lưu hội thoại: <root>/du_lieu/app/chats/<id>.json."""
import os
import re
import threading
import uuid

from .util import ApiError, ghi_json, jload, now_ms

ID_RE = re.compile(r"^c_[0-9a-f]{4,16}$")


class ChatStore:
    def __init__(self, root):
        self.dir = os.path.join(root, "du_lieu", "app", "chats")
        self.lock = threading.RLock()

    def _p(self, cid):
        if not ID_RE.match(cid or ""):
            raise ApiError(404, "Không có hội thoại này", "khong_co")
        return os.path.join(self.dir, cid + ".json")

    def ds(self):
        out = []
        if os.path.isdir(self.dir):
            for f in os.listdir(self.dir):
                if f.endswith(".json"):
                    c = jload(os.path.join(self.dir, f))
                    if isinstance(c, dict) and "id" in c:
                        out.append({**{k: c.get(k) for k in ("id", "tieu_de", "cap_nhat", "model", "boi_canh")},
                                    "mon": c.get("mon") or "toan"})
        return sorted(out, key=lambda c: c.get("cap_nhat") or 0, reverse=True)

    def get(self, cid):
        c = jload(self._p(cid))
        if not isinstance(c, dict):
            raise ApiError(404, "Không có hội thoại này", "khong_co")
        return c

    def tao(self, model, boi_canh=None, mon="toan"):
        c = {"id": "c_" + uuid.uuid4().hex[:8], "tieu_de": "Hội thoại mới", "cap_nhat": now_ms(),
             "model": model, "mon": mon, "boi_canh": boi_canh, "session_id": None, "tin": []}
        return c

    def luu(self, c):
        with self.lock:
            c["cap_nhat"] = now_ms()
            ghi_json(self._p(c["id"]), c)

    def them_tin(self, c, vai, noi_dung, **extra):
        """Nối tin vào chat (chưa lưu đĩa). Trả tin."""
        t = {"id": f"m{len(c['tin']) + 1}", "vai": vai, "noi_dung": noi_dung, "ts": now_ms()}
        t.update({k: v for k, v in extra.items() if v})
        c["tin"].append(t)
        return t

    def xoa(self, cid):
        with self.lock:
            p = self._p(cid)
            if not os.path.exists(p):
                raise ApiError(404, "Không có hội thoại này", "khong_co")
            os.remove(p)

    def doi_ten(self, cid, tieu_de):
        with self.lock:
            c = self.get(cid)
            c["tieu_de"] = str(tieu_de)[:120]
            self.luu(c)
            return c
