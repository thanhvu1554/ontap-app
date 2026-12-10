"""Luồng sự kiện SSE: mỗi luồng giữ event trong RAM 10 phút để nối lại bằng Last-Event-ID."""
import json
import threading
import time
import uuid

RING_S = 600  # giữ 10 phút


class Stream:
    def __init__(self, sid, rolling=False):
        self.id = sid
        self.rolling = rolling  # luồng toàn cục: không bao giờ đóng, tự cắt event cũ
        self.ev = []  # (seq, type, json_line, ts)
        self.seq = 0
        self.closed = False
        self.t_close = 0.0
        self.cond = threading.Condition()

    def cuoi(self):
        with self.cond:
            return self.seq

    def emit(self, typ, data):
        line = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
        now = time.time()
        with self.cond:
            self.seq += 1
            self.ev.append((self.seq, typ, line, now))
            if self.rolling:
                while len(self.ev) > 1000 or (self.ev and now - self.ev[0][3] > RING_S):
                    self.ev.pop(0)
            self.cond.notify_all()
            return self.seq

    def close(self):
        with self.cond:
            self.closed = True
            self.t_close = time.time()
            self.cond.notify_all()

    def _after(self, last):
        if last > self.seq:  # client giữ số của lần chạy trước: server đã khởi động lại, đếm lại từ đầu
            last = 0
        first = self.seq - len(self.ev) + 1
        return self.ev[max(0, last - first + 1):]

    def wait(self, last, timeout):
        """Trả (các event có seq > last, đã đóng). Chờ tối đa timeout giây nếu chưa có gì."""
        with self.cond:
            evs = self._after(last)
            if not evs and not self.closed:
                self.cond.wait(timeout)
                evs = self._after(last)
            return list(evs), self.closed


class Hub:
    """Sổ đăng ký luồng + đối tượng (turn/job) theo id."""

    def __init__(self):
        self.lock = threading.Lock()
        self.streams = {}
        self.objs = {}
        self.events = Stream("events", rolling=True)

    def new(self, prefix, obj=None):
        sid = f"{prefix}_{uuid.uuid4().hex[:8]}"
        s = Stream(sid)
        with self.lock:
            self.streams[sid] = s
            self.objs[sid] = obj
        self.purge()
        return sid, s

    def get(self, sid):
        with self.lock:
            return self.streams.get(sid), self.objs.get(sid)

    def purge(self):
        now = time.time()
        with self.lock:
            for sid in [k for k, s in self.streams.items() if s.closed and now - s.t_close > RING_S]:
                self.streams.pop(sid, None)
                self.objs.pop(sid, None)
