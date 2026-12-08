"""Tiện ích test: server thật trong tiến trình, claude giả, root tạm."""
import http.client
import json
import os
import shlex
import shutil
import sys
import tempfile
import threading
import gzip

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))

from ontap.app import App  # noqa: E402
from ontap.http import make_server  # noqa: E402

FAKE = os.path.join(HERE, "fake_claude.py")
FIXTURE = os.path.join(HERE, "fixture", "Ontap")


def _root_that():
    """Dữ liệu Ontap thật nếu có (chỉ đọc), không thì fixture nhỏ."""
    for c in (os.environ.get("ONTAP_TEST_ROOT"), os.path.expanduser("~/Ontap"),
              os.path.expanduser("~/Documents/Ontap")):
        if c and os.path.exists(os.path.join(c, "hethong", "toan", "taxonomy.json")):
            return c
    return FIXTURE


ROOT_THAT = _root_that()
os.environ["ONTAP_CLAUDE"] = shlex.join([sys.executable, FAKE])

# tập tối thiểu để dựng một root tạm
CAN = ["hethong/cau_truc_de.json", "hethong/web/index.html"] + [
    f"hethong/toan/{f}" for f in ("meta.json", "taxonomy.json", "pham_vi.json", "nguon.json",
                                   "sgk/muc_luc.json", "ma_tran/all.jsonl", "de/de01.json")]


def root_tam(nguon=None):
    """Copy tối thiểu vào thư mục tạm (test có ghi dùng cái này, không đụng root thật)."""
    nguon = nguon or ROOT_THAT
    d = tempfile.mkdtemp(prefix="ontap_test_")
    fs = list(CAN)
    kt = os.path.join(nguon, "hethong", "toan", "kienthuc")
    if os.path.isdir(kt):
        fs += [f"hethong/toan/kienthuc/{f}" for f in sorted(os.listdir(kt))[:3]]
    for f in fs:
        s = os.path.join(nguon, f)
        if os.path.exists(s):
            os.makedirs(os.path.dirname(os.path.join(d, f)), exist_ok=True)
            shutil.copy2(s, os.path.join(d, f))
    return d


class Srv:
    def __init__(self, root, key=None):
        self.root = root
        self.app = App(root, key)
        self.app.start()
        self.srv = make_server(self.app, "127.0.0.1", 0)
        self.port = self.srv.server_address[1]
        threading.Thread(target=self.srv.serve_forever, daemon=True).start()

    def stop(self):
        self.srv.shutdown()
        self.srv.server_close()
        self.app.stop()

    def conn(self, timeout=10):
        return http.client.HTTPConnection("127.0.0.1", self.port, timeout=timeout)

    def req(self, method, path, body=None, headers=None, conn=None, raw=False):
        """-> (status, headers, data). data: JSON đã parse (hoặc bytes nếu raw)."""
        c = conn or self.conn()
        h = dict(headers or {})
        if isinstance(body, (dict, list)):
            body = json.dumps(body).encode()
        c.request(method, path, body=body, headers=h)
        r = c.getresponse()
        data = r.read()
        hd = {k.lower(): v for k, v in r.getheaders()}
        if not conn:
            c.close()
        if raw:
            return r.status, hd, data
        if hd.get("content-encoding") == "gzip":
            data = gzip.decompress(data)
        ct = hd.get("content-type", "")
        if data and "json" in ct:
            data = json.loads(data)
        elif data and "text" in ct:
            data = data.decode("utf-8")
        return r.status, hd, data

    def sse(self, method, path, body=None, headers=None, dung=("done", "error"), toi_da=200, timeout=15):
        """Đọc SSE tới khi gặp event trong `dung` (hoặc hết). -> list (id, type, data|None); ping = (None,'ping',None)."""
        c = self.conn(timeout)
        h = {"Accept": "text/event-stream"}
        h.update(headers or {})
        if isinstance(body, dict):
            body = json.dumps(body).encode()
        c.request(method, path, body=body, headers=h)
        r = c.getresponse()
        out, cur = [], {}
        while len(out) < toi_da:
            line = r.fp.readline()
            if not line:
                break
            line = line.decode("utf-8").rstrip("\n")
            if line.startswith(": ping"):
                out.append((None, "ping", None))
                if "ping" in dung:
                    break
            elif line.startswith("id: "):
                cur["id"] = int(line[4:])
            elif line.startswith("event: "):
                cur["type"] = line[7:]
            elif line.startswith("data: "):
                cur["data"] = json.loads(line[6:])
            elif line == "" and cur:
                out.append((cur.get("id"), cur.get("type"), cur.get("data")))
                if cur.get("type") in dung:
                    break
                cur = {}
        c.close()
        return out
