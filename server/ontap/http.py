"""HTTP/1.1 keep-alive: API /api/v1, SSE, và /web + /api/tiendo cũ (tương thích server.py)."""
import gzip
import hashlib
import hmac
import json
import mimetypes
import os
import re
import socket
import sys
import time
import urllib.parse
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

from . import cham as cham_mod
from . import xuat as xuat_mod
from . import khung as khung_mod
from . import turns
from .hoc import MONS
from .jobs import Job
from .util import VER, ApiError, jdump, jload

HEARTBEAT = 15  # giây, `: ping` khi luồng SSE im lặng
MAX_JSON = 5 * 1024 * 1024
MAX_ANH = 8 * 1024 * 1024
MAX_TEP = 30 * 1024 * 1024  # PDF/Word đề nhiều trang
mimetypes.add_type("text/javascript", ".js")
mimetypes.add_type("application/json", ".json")


class Server(ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = True
    request_queue_size = 32


def tao_handler(app, khoa=None):
    """`khoa`: cửa công khai (sau Cloudflare Tunnel). Không kèm đúng khóa thì mọi đường dẫn, mọi phương thức
    chỉ nhận HELLO WORLD!, không lộ gì về máy chủ."""
    class H(SimpleHTTPRequestHandler):
        protocol_version = "HTTP/1.1"
        app = None  # gán ngay sau khi định nghĩa lớp
        timeout = 90  # đóng kết nối keep-alive nhàn rỗi quá lâu

        def __init__(self, *a, **k):
            super().__init__(*a, directory=self.app.hoc.ht, **k)

        def setup(self):
            super().setup()
            try:
                self.connection.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            except OSError:
                pass

        def log_message(self, fmt, *args):
            if os.environ.get("ONTAP_LOG") or (args and str(args[1])[:1] == "5"):
                sys.stderr.write("%s %s\n" % (time.strftime("%H:%M:%S"), fmt % args))

        def _co_khoa(self):
            co = (getattr(self, "headers", None) or {}).get("X-Ontap-Key") or ""
            return hmac.compare_digest(co.encode("utf-8", "replace"), khoa.encode())

        def _hello(self):
            b = b"HELLO WORLD!"
            self.close_connection = True  # không đọc body của khách lạ
            if not hasattr(self, "request_version") or not self.request_version:
                self.request_version = "HTTP/1.1"
            self.send_response_only(200)
            for k, v in (("Content-Type", "text/plain; charset=utf-8"), ("Content-Length", str(len(b))),
                         ("Cache-Control", "no-store"), ("Cloudflare-CDN-Cache-Control", "no-store"),
                         ("X-Robots-Tag", "noindex"), ("Connection", "close")):
                self.send_header(k, v)
            SimpleHTTPRequestHandler.end_headers(self)
            if getattr(self, "command", None) != "HEAD":
                self.wfile.write(b)

        def send_error(self, code, message=None, explain=None):
            if khoa is not None and not self._co_khoa():
                return self._hello()
            super().send_error(code, message, explain)

        def end_headers(self):
            self.send_header("X-Ontap-Api", "1")
            if khoa is not None:  # Cloudflare không được giữ bản sao nội dung riêng ở biên
                self.send_header("Cloudflare-CDN-Cache-Control", "no-store")
            if not self.path.startswith("/api/v1") and (
                    self.path.startswith(("/web/data/", "/api/")) or self.path.split("?")[0].endswith(".html")):
                self.send_header("Cache-Control", "no-cache")
            super().end_headers()

        # ---------- trả lời ----------
        def _bytes(self, code, data, ctype, extra=None, gz_ok=True):
            """Gửi bytes; JSON > 1 KB thì gzip khi client nhận."""
            hdr = dict(extra or {})
            if gz_ok and len(data) > 1024 and "gzip" in (self.headers.get("Accept-Encoding") or ""):
                data = gzip.compress(data, 5, mtime=0)
                hdr["Content-Encoding"] = "gzip"
                hdr["Vary"] = "Accept-Encoding"
            self.send_response(code)
            self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(len(data)))
            for k, v in hdr.items():
                self.send_header(k, v)
            self.end_headers()
            if self.command != "HEAD":
                self.wfile.write(data)

        def _json(self, code, obj, extra=None):
            self._bytes(code, jdump(obj).encode("utf-8"), "application/json; charset=utf-8", extra)

        def _loi(self, code, loi, ma="loi"):
            self._json(code, {"loi": loi, "ma": ma})

        def _body(self, limit=MAX_JSON):
            n = int(self.headers.get("Content-Length") or 0)
            if n > limit:
                if n <= 4 * limit:  # đọc bỏ phần thừa để trả lời được và giữ kết nối
                    while n > 0:
                        chunk = self.rfile.read(min(n, 65536))
                        if not chunk:
                            break
                        n -= len(chunk)
                else:
                    self.close_connection = True
                raise ApiError(413, "Dữ liệu quá lớn", "qua_lon")
            return self.rfile.read(n) if n > 0 else b""

        def _json_body(self):
            raw = self._body()
            try:
                o = json.loads(raw.decode("utf-8")) if raw else {}
            except ValueError:
                raise ApiError(400, "JSON không hợp lệ", "json")
            if not isinstance(o, dict):
                raise ApiError(400, "Body phải là object JSON", "json")
            return o

        def _etag304(self, tag, data, ctype, gz_ok=True, extra=None):
            if tag and tag in [x.strip().removeprefix("W/") for x in (self.headers.get("If-None-Match") or "").split(",")]:
                self.send_response(304)
                self.send_header("ETag", tag)
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
            self._bytes(200, data, ctype, dict(extra or {}, ETag=tag), gz_ok)

        # ---------- SSE ----------
        def _sse(self, stream):
            # luồng toàn cục: nối mới thì chỉ nhận sự kiện từ giờ, không phát lại cả vòng đệm
            last = stream.cuoi() if stream.rolling else 0
            h = self.headers.get("Last-Event-ID")
            q = urllib.parse.parse_qs(urllib.parse.urlsplit(self.path).query)
            for v in (h, (q.get("last") or [None])[0]):
                if v and str(v).isdigit():
                    last = int(v)
                    break
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream; charset=utf-8")
            self.send_header("Cache-Control", "no-cache")
            self.send_header("Connection", "close")
            self.send_header("X-Accel-Buffering", "no")
            self.end_headers()
            self.close_connection = True
            try:
                self.wfile.write(b"retry: 2000\n\n")
                while True:
                    evs, closed = stream.wait(last, HEARTBEAT)
                    if evs:
                        self.wfile.write("".join(f"id: {s}\nevent: {t}\ndata: {d}\n\n" for s, t, d, _ in evs).encode("utf-8"))
                        last = evs[-1][0]
                    elif closed:
                        break
                    else:
                        self.wfile.write(b": ping\n\n")
            except (OSError, ValueError):
                pass  # client đã đi

        # ---------- định tuyến ----------
        def _route(self, method):
            u = urllib.parse.urlsplit(self.path)
            p, q = u.path, {k: v[0] for k, v in urllib.parse.parse_qs(u.query).items()}
            if p.startswith("/api/v1/") or p == "/api/v1":
                if self.app.key and self.headers.get("X-Ontap-Key") != self.app.key:
                    return self._loi(401, "Sai hoặc thiếu khóa", "khoa")
                sub = p[len("/api/v1"):] or "/"
                for m, rx, fn in ROUTES:
                    if m == method:
                        mt = rx.fullmatch(sub)
                        if mt:
                            return fn(self, mt, q)
                return self._loi(404, "Không có đường dẫn này", "khong_co")
            if p == "/api/tiendo" and method in ("GET", "PUT"):
                return (cu_get if method == "GET" else cu_put)(self)
            if method == "GET" and p in ("/", "/index.html"):
                self.send_response(302)
                self.send_header("Location", "/web/index.html")
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
            if method == "GET":
                return SimpleHTTPRequestHandler.do_GET(self)
            if method == "HEAD":
                return SimpleHTTPRequestHandler.do_HEAD(self)
            self._loi(404, "Không có đường dẫn này", "khong_co")

        def _chay(self, method):
            try:
                if khoa is not None and not self._co_khoa():
                    return self._hello()
                self._route(method)
            except ApiError as e:
                self._loi(e.code, e.loi, e.ma)
            except (BrokenPipeError, ConnectionError, TimeoutError):
                self.close_connection = True
            except Exception as e:  # không để lỗi làm chết kết nối trong im lặng
                sys.stderr.write(f"Lỗi {method} {self.path}: {e!r}\n")
                try:
                    self._loi(500, "Lỗi máy chủ", "noi_bo")
                except OSError:
                    self.close_connection = True

        def do_GET(self): self._chay("GET")
        def do_HEAD(self): self._chay("HEAD")
        def do_POST(self): self._chay("POST")
        def do_PUT(self): self._chay("PUT")
        def do_DELETE(self): self._chay("DELETE")
        def do_PATCH(self): self._chay("PATCH")
        def do_OPTIONS(self): self._chay("OPTIONS")

    H.app = app
    return H


# ===================== các handler =====================
def mon_of(h, q):
    mon = q.get("mon") or "toan"
    if not h.app.hoc.co_mon(mon):
        raise ApiError(404, f"Chưa có môn {mon}", "mon")
    return mon


def r_health(h, m, q):
    h._json(200, h.app.health())


def r_models(h, m, q):
    h._json(200, h.app.models())


def r_bundle(h, m, q):
    mon = mon_of(h, q)
    tag, gz = h.app.hoc.bundle(mon)
    if tag in [x.strip().removeprefix("W/") for x in (h.headers.get("If-None-Match") or "").split(",")]:
        h.send_response(304)
        h.send_header("ETag", tag)
        h.send_header("Content-Length", "0")
        h.end_headers()
        return
    hdr = {"ETag": tag, "Cache-Control": "no-cache"}
    if "gzip" in (h.headers.get("Accept-Encoding") or ""):
        hdr.update({"Content-Encoding": "gzip", "Vary": "Accept-Encoding"})
        h._bytes(200, gz, "application/json; charset=utf-8", hdr, gz_ok=False)
    else:
        h._bytes(200, gzip.decompress(gz), "application/json; charset=utf-8", hdr, gz_ok=False)


def r_de(h, m, q):
    hoc = h.app.hoc
    de_id = m.group(1)
    if not q.get("mon"):  # id dạng <mon>-dNN tự cho biết môn
        pre = de_id.split("-", 1)[0]
        q = dict(q, mon=pre if pre in MONS else "toan")
    f = hoc.duong_de(mon_of(h, q), de_id)
    if not f:
        raise ApiError(404, "Không có đề này", "khong_co")
    st = os.stat(f)
    tag = '"d-%s"' % hashlib.sha1(f"{f}|{st.st_mtime_ns}|{st.st_size}".encode()).hexdigest()[:8]
    with open(f, "rb") as fh:
        h._etag304(tag, fh.read(), "application/json; charset=utf-8")


def r_luyen(h, m, q):
    ma = m.group(1)
    mon = mon_of(h, q)
    if not h.app.hoc.file_luyen(ma, mon):
        raise ApiError(400, "Mã dạng không hợp lệ", "ma")
    h._json(200, h.app.hoc.luyen(ma, mon))


def r_matran(h, m, q):
    h._json(200, h.app.hoc.matran(mon_of(h, q)))


def r_mucluc(h, m, q):
    h._bytes(200, h.app.hoc.mucluc_thi(mon_of(h, q)).encode("utf-8"), "text/markdown; charset=utf-8")


def r_khung(h, m, q):
    b = h._json_body()
    mon = mon_of(h, dict(mon=b.get("mon")))
    if b.get("che_do") not in ("tong", "dang"):
        raise ApiError(400, 'che_do phải là "tong" hoặc "dang"', "che_do")
    seed = b.get("seed")
    h._json(200, khung_mod.lap(h.app.hoc, h.app.root, mon, b["che_do"], b.get("ma"), b.get("so_cau"),
                               seed if isinstance(seed, int) else None))


# ---- tiến độ ----
def r_tiendo_post(h, m, q):
    b = h._json_body()
    if not isinstance(b.get("attempts"), list):
        raise ApiError(400, "Thiếu attempts[]", "attempts")
    ok = [a for a in b["attempts"] if isinstance(a, dict) and isinstance(a.get("ts"), (int, float))]
    o = h.app.tiendo.gop_vao({"attempts": ok})
    h._json(200, {"ok": True, "n": len(o["attempts"])})


def r_tiendo_get(h, m, q):
    try:
        since = int(q.get("since") or 0)
    except ValueError:
        raise ApiError(400, "since phải là số", "since")
    h._json(200, h.app.tiendo.moi_hon(since))


def cu_get(h):
    h._json(200, h.app.tiendo.lay())


def cu_put(h):
    b = h._json_body()
    if not isinstance(b.get("attempts", []), list):
        raise ApiError(400, "JSON không hợp lệ", "json")
    h._json(200, h.app.tiendo.gop_vao(b))


# ---- chat ----
def r_chats(h, m, q):
    h._json(200, h.app.chats.ds())


def r_chat_get(h, m, q):
    c = h.app.chats.get(m.group(1))
    h._json(200, {k: c.get(k) for k in ("id", "tieu_de", "cap_nhat", "model", "boi_canh", "tin")}
            | {"mon": c.get("mon") or "toan"})


def r_chat_del(h, m, q):
    h.app.chats.xoa(m.group(1))
    h._json(200, {"ok": True})


def r_chat_patch(h, m, q):
    b = h._json_body()
    if "tieu_de" not in b:
        raise ApiError(400, "Thiếu tieu_de", "tieu_de")
    c = h.app.chats.doi_ten(m.group(1), b["tieu_de"])
    h._json(200, {"id": c["id"], "tieu_de": c["tieu_de"]})


def r_turn(h, m, q):
    b = h._json_body()
    turn = turns.bat_dau(h.app, m.group(1), b)
    if "text/event-stream" in (h.headers.get("Accept") or ""):
        return h._sse(turn.stream)
    h._json(202, {"chat_id": turn.chat_id, "turn_id": turn.tid, "stream": f"/api/v1/stream/{turn.tid}"})


def r_warm(h, m, q):
    b = h._json_body() if int(h.headers.get("Content-Length") or 0) else {}
    h._json(200, {"trang_thai": turns.lam_am(h.app, m.group(1), b)})


def r_stream(h, m, q):
    s, _ = h.app.hub.get(m.group(1))
    if not s:
        raise ApiError(404, "Luồng không còn (quá 10 phút hoặc sai id)", "het_han")
    h._sse(s)


def r_cancel(h, m, q):
    s, o = h.app.hub.get(m.group(1))
    if not s:
        raise ApiError(404, "Luồng không còn", "het_han")
    if o is not None and not s.closed:
        h.app.jobs.huy(o) if isinstance(o, Job) else o.huy()
    h._json(200, {"ok": True})


def r_events(h, m, q):
    h._sse(h.app.events)


# ---- upload ----
def r_upload(h, m, q):
    data = h._body(MAX_TEP)
    if not data:
        raise ApiError(400, "Tệp rỗng", "rong")
    ct = (h.headers.get("Content-Type") or "").split(";")[0].strip().lower()
    h._json(200, {"id": h.app.luu_anh(data, ct)})


def r_upload_get(h, m, q):
    p = h.app.duong_upload(m.group(1))
    if not p:
        raise ApiError(404, "Không có ảnh", "khong_co")
    with open(p, "rb") as f:
        h._bytes(200, f.read(), mimetypes.guess_type(p)[0] or "image/jpeg", {"Cache-Control": "max-age=86400"}, gz_ok=False)


# ---- xuất Word ----
def r_xuat(h, m, q):
    p, ten = xuat_mod.docx(h.app.root, q.get("mon") or "toan", m.group(1), q.get("kieu") or "de")
    with open(p, "rb") as f:
        h._bytes(200, f.read(), "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
                 {"Content-Disposition": f'attachment; filename="{ten}"', "Cache-Control": "no-store"}, gz_ok=False)


# ---- chấm phát âm (chuyển sang Space ZeroGPU) ----
def r_cham(h, m, q):
    cau = (q.get("cau") or "").strip()
    data = h._body(MAX_ANH)
    if not cau or not data:
        raise ApiError(400, "Thiếu câu hoặc file ghi âm", "rong")
    mau = None
    ten = os.path.basename(q.get("mau") or "")
    if ten:
        p = os.path.join(h.app.root, "hethong", "web", "audio", q.get("lang") or "en", ten)
        if re.fullmatch(r"[0-9a-f]{8,64}\.mp3", ten) and os.path.exists(p):
            with open(p, "rb") as f:
                mau = f.read()
    try:
        kq = cham_mod.cham(data, "ghi." + (q.get("duoi") or "m4a"), cau, mau)
    except Exception as e:
        sys.stderr.write(f"cham: {e!r}\n")
        kq = {"loi": "Không gọi được máy chấm, thử lại sau"}
    h._json(200, kq)


# ---- job ----
def r_jobs_post(h, m, q):
    job = h.app.jobs.tao(h._json_body())
    h._json(202, {"job_id": job.id, "stream": f"/api/v1/stream/{job.id}"})


def r_jobs_get(h, m, q):
    h._json(200, h.app.jobs.list())


ID = r"([A-Za-z0-9_.\-]+)"
ROUTES = [(m, re.compile(rx), fn) for m, rx, fn in [
    ("GET", r"/health", r_health), ("GET", r"/models", r_models), ("GET", r"/bundle", r_bundle),
    ("GET", r"/de/" + ID, r_de), ("GET", r"/luyen/" + ID, r_luyen),
    ("POST", r"/tiendo", r_tiendo_post), ("GET", r"/tiendo", r_tiendo_get),
    ("GET", r"/chats", r_chats), ("GET", r"/chats/" + ID, r_chat_get),
    ("DELETE", r"/chats/" + ID, r_chat_del), ("PATCH", r"/chats/" + ID, r_chat_patch),
    ("POST", r"/chats/" + ID + r"/turn", r_turn), ("POST", r"/chats/" + ID + r"/warm", r_warm),
    ("GET", r"/stream/" + ID, r_stream), ("POST", r"/stream/" + ID + r"/cancel", r_cancel),
    ("POST", r"/upload", r_upload), ("GET", r"/upload/" + ID, r_upload_get),
    ("POST", r"/jobs", r_jobs_post), ("GET", r"/jobs", r_jobs_get),
    ("GET", r"/matran", r_matran), ("POST", r"/khung", r_khung), ("GET", r"/mucluc_thi", r_mucluc),
    ("GET", r"/events", r_events), ("POST", r"/cham", r_cham),
    ("GET", r"/xuat/" + ID + r"\.docx", r_xuat),
]]


def make_server(app, host="127.0.0.1", port=8080, khoa=None):
    return Server((host, port), tao_handler(app, khoa))
