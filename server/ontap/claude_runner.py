"""Chạy Claude Code (`claude -p` stream-json) ở chế độ "ấm": giữ 1 tiến trình, hàng đợi 1 việc, chat ưu tiên hơn job."""
import json
import os
import shlex
import shutil
import signal
import subprocess
import sys
import threading
import time
from pathlib import Path

# id model của app -> (model, effort) của claude CLI
MODELS = {"sonnet-medium": ("sonnet", "medium"), "haiku-high": ("haiku", "high"), "haiku-xhigh": ("haiku", "xhigh")}
# Chat: chỉ đọc trong thư mục Ontap (cwd) và chỉ chạy máy tính tinh.py, không có python3 tùy ý.
TINH = "python3 " + str(Path(__file__).resolve().with_name("tinh.py"))
TOOLS_CHAT = f"Read(./**),Grep(./**),Glob(./**),Bash({TINH}:*)"  # Grep/Glob trần thì đọc được cả ~/.claude
TOOLS_JOB = "Read,Grep,Glob,Write,Edit,Bash(python3:*),Bash(cp:*),Bash(mv:*),Bash(mkdir:*),Bash(ls:*)"
IDLE_S = float(os.environ.get("ONTAP_IDLE", "300"))  # rảnh 5 phút thì đóng
PRIO = {"chat": 0, "job": 1}


def tim_claude():
    """Lệnh chạy claude (list argv) hoặc None. ONTAP_CLAUDE ghi đè (có thể kèm đối số, vd script giả khi test)."""
    env = os.environ.get("ONTAP_CLAUDE")
    if env:
        return shlex.split(env)
    p = shutil.which("claude")
    if p:
        return [p]
    for n in ("claude", "claude.exe"):
        q = Path.home() / ".local" / "bin" / n
        if q.exists():
            return [str(q)]
    return None


NEW = "*moi*"


def _noop(*a, **k):
    pass


class Task:
    """Một việc cho Claude. Callback được gọi từ luồng của runner."""

    def __init__(self, kind, key, model_id, prompt, system_file, tools, session_fn=None,
                 fallback_prompt=None, timeout=600):
        self.kind, self.key, self.model_id = kind, key, model_id
        self.prompt, self.system_file, self.tools = prompt, system_file, tools
        self.session_fn = session_fn  # () -> session_id để --resume (đọc lúc chạy, không lúc xếp hàng)
        self.fallback_prompt = fallback_prompt  # dùng khi resume thất bại
        self.timeout = timeout
        self.cancelled = False
        self.on_queue = self.on_start = self.on_delta = self.on_tool = self.on_done = self.on_error = _noop


class Proc:
    def __init__(self, cmd, cwd, key):
        self.key = key
        self.p = subprocess.Popen(cmd, cwd=cwd, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  stderr=subprocess.PIPE, start_new_session=True)
        self.err = []
        threading.Thread(target=self._drain, daemon=True).start()

    def _drain(self):
        try:
            for raw in self.p.stderr:
                self.err.append(raw.decode("utf-8", "replace"))
                del self.err[:-20]
        except Exception:
            pass

    def alive(self):
        return self.p.poll() is None

    def gui(self, text):
        msg = {"type": "user", "message": {"role": "user", "content": [{"type": "text", "text": text}]}}
        self.p.stdin.write((json.dumps(msg, ensure_ascii=False) + "\n").encode("utf-8"))
        self.p.stdin.flush()

    def dong(self):
        try:
            self.p.stdin.close()
        except Exception:
            pass
        if self.p.poll() is None:
            self.p.terminate()
            try:
                self.p.wait(3)
            except subprocess.TimeoutExpired:
                pass
        self.kill()  # dọn cả tiến trình con (python3 do Bash của Claude mở)
        for s in (self.p.stdout, self.p.stderr):
            try:
                s.close()
            except Exception:
                pass

    def kill(self):
        """Giết cả nhóm tiến trình: chỉ giết claude thì python3 nó mở sẽ mồ côi và ăn hết RAM."""
        try:
            if hasattr(os, "killpg"):
                os.killpg(self.p.pid, signal.SIGKILL)  # start_new_session: pid cũng là id nhóm
            else:
                self.p.kill()
        except Exception:
            pass
        try:
            self.p.wait(2)
        except Exception:
            pass


class Runner:
    def __init__(self, root, on_state=None):
        self.root = root
        self.on_state = on_state or _noop  # (busy, queue_len)
        self.cv = threading.Condition()
        self.q = []
        self.cur = None
        self.proc = None
        self.last_used = time.time()
        self.started = False
        self._state = None

    # ---------- API cho bên ngoài ----------
    def status(self):
        with self.cv:
            return {"ok": tim_claude() is not None, "busy": self.cur is not None or bool(self.q), "queue": len(self.q),
                    "warm": 1 if self.proc and self.proc.alive() else 0}

    def submit(self, t):
        """Xếp hàng. Trả số việc đứng trước (0 = chạy ngay)."""
        with self.cv:
            if not self.started:
                self.started = True
                threading.Thread(target=self._loop, daemon=True, name="claude-runner").start()
            self.q.append(t)
            self.q.sort(key=lambda x: PRIO[x.kind])  # sort ổn định: cùng ưu tiên giữ thứ tự đến
            ahead = self.q.index(t) + (1 if self.cur else 0)
            self.cv.notify_all()
        self._bao_trang_thai()
        return ahead

    def cancel(self, t):
        with self.cv:
            if t in self.q:
                self.q.remove(t)
                huy_ngay = True
            else:
                huy_ngay = False
                t.cancelled = True
                if self.cur is t and self.proc:
                    self.proc.kill()
        if huy_ngay:
            t.on_error("Đã hủy", "da_huy")
            self._bao_trang_thai()

    def dong(self):
        with self.cv:
            p, self.proc = self.proc, None
        if p:
            p.dong()

    def warm(self, chat_id, model_id, system_file, tools, sid=None):
        """Mở sẵn tiến trình Claude (bỏ ~2,5 s khởi động khỏi lượt đầu). Chỉ khi rảnh. chat_id=None: chat mới."""
        key = ("chat", chat_id or NEW, model_id, system_file)  # system_file khác = môn khác
        with self.cv:
            if self.cur is not None or self.q:
                return "ban"
            p = self.proc
            if p and p.key == key and p.alive():
                self.last_used = time.time()
                return "da_am"
            self.proc = None
        if p:
            p.dong()
        try:
            np = self._spawn(Task("chat", chat_id or NEW, model_id, "", system_file, tools), sid)
        except OSError:
            return "khong_co_claude"
        with self.cv:
            if self.proc is None and self.cur is None:
                self.proc, self.last_used = np, time.time()
                np = None
        if np:
            np.dong()
            return "ban"
        if not self.started:  # vòng lặp lo việc đóng khi rảnh 5 phút
            with self.cv:
                if not self.started:
                    self.started = True
                    threading.Thread(target=self._loop, daemon=True, name="claude-runner").start()
        return "dang_am"

    # ---------- nội bộ ----------
    def _bao_trang_thai(self):
        with self.cv:
            s = (self.cur is not None or bool(self.q), len(self.q))
            if s == self._state:
                return
            self._state = s
        self.on_state(*s)

    def _loop(self):
        while True:
            with self.cv:
                while not self.q:
                    if self.proc is not None:
                        con = IDLE_S - (time.time() - self.last_used)
                        if con <= 0 or not self.proc.alive():
                            p, self.proc = self.proc, None
                            self.cv.release()
                            try:
                                p.dong()
                            finally:
                                self.cv.acquire()
                            continue
                        self.cv.wait(min(con, 30))
                    else:
                        self.cv.wait(30)
                t = self.q.pop(0)
                self.cur = t
                dang_cho = list(enumerate(self.q, 1))
            for i, x in dang_cho:
                x.on_queue(i)
            self._bao_trang_thai()
            try:
                self._chay(t)
            except Exception as e:  # lỗi không lường trước: báo, không để luồng chết
                try:
                    t.on_error(f"Lỗi nội bộ: {e}", "noi_bo")
                except Exception as e2:  # kể cả báo lỗi cũng hỏng: luồng này chết là mọi chat và job treo
                    sys.stderr.write(f"Không báo được lỗi của việc {t.key}: {e2!r}\n")
            finally:
                with self.cv:
                    self.cur = None
                    self.last_used = time.time()
                self._bao_trang_thai()

    def _spawn(self, t, sid):
        base = tim_claude()
        if not base:
            raise FileNotFoundError("Không tìm thấy lệnh claude trên máy chủ")
        m, e = MODELS[t.model_id]
        cmd = base + ["-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
                      "--include-partial-messages", "--model", m, "--effort", e,
                      "--append-system-prompt-file", t.system_file, "--allowedTools", t.tools,
                      # Cắt ngữ cảnh thừa: không MCP/connector, không skill, chỉ tool cần dùng.
                      # Đo trên box: 81k → ~12k token đầu vào mỗi lượt, nhanh gấp ~4 lần.
                      "--strict-mcp-config", "--disable-slash-commands", "--setting-sources", "project",
                      "--exclude-dynamic-system-prompt-sections",
                      "--tools", ",".join(dict.fromkeys(x.split("(")[0].strip() for x in t.tools.split(",") if x.strip()))]
        if sid:
            cmd += ["--resume", sid]
        return Proc(cmd, self.root, (t.kind, t.key, t.model_id, t.system_file) if t.kind == "chat" else None)

    def _lay_proc(self, t, sid):
        """Tái dùng tiến trình ấm nếu đúng chat + model; không thì đóng cái cũ, mở cái mới."""
        key = (t.kind, t.key, t.model_id, t.system_file)
        with self.cv:
            p, self.proc = self.proc, None
        moi = ("chat", NEW, t.model_id, t.system_file)  # tiến trình làm ấm sẵn cho chat mới: chat mới nào cũng nhận được
        if p and t.kind == "chat" and not sid and p.key == moi and p.alive():
            p.key = key
        if not (p and t.kind == "chat" and p.key == key and p.alive()):
            if p:
                p.dong()
            p = self._spawn(t, sid)
        with self.cv:
            self.proc = p
        return p

    def _chay(self, t):
        if t.cancelled:
            return t.on_error("Đã hủy", "da_huy")
        t.on_start()
        for lan in (0, 1):
            sid = t.session_fn() if (t.session_fn and lan == 0) else None
            if lan == 1:
                t.prompt = t.fallback_prompt or t.prompt
            try:
                p = self._lay_proc(t, sid)
            except OSError as e:
                return t.on_error(f"Không chạy được claude: {e}", "khong_co_claude")
            kq = self._luot(p, t, co_the_thu_lai=bool(lan == 0 and sid and t.fallback_prompt))
            if t.kind != "chat" or kq != "ok":  # job dùng xong là đóng; chat lỗi thì bỏ tiến trình
                with self.cv:
                    if self.proc is p:
                        self.proc = None
                p.dong()
            if kq != "chet_som":
                return

    def _luot(self, p, t, co_the_thu_lai):
        """Gửi 1 lượt và đọc stream-json tới `result`. Trả 'ok' | 'loi' | 'chet_som' | 'chet'."""
        got_delta = False
        tools_thay = set()
        co_ra = False
        session = None
        qua_han = []

        def het_gio():
            qua_han.append(1)
            p.kill()

        timer = threading.Timer(t.timeout, het_gio)
        timer.daemon = True
        timer.start()
        try:
            if t.cancelled:
                p.kill()
            try:
                p.gui(t.prompt)
            except OSError:
                return self._chet(p, t, False, co_the_thu_lai, qua_han)
            for raw in p.p.stdout:
                try:
                    o = json.loads(raw)
                except ValueError:
                    continue
                ty = o.get("type")
                if o.get("session_id"):
                    session = o["session_id"]
                if ty == "stream_event":
                    ev = o.get("event", {})
                    et = ev.get("type")
                    if et == "content_block_delta":
                        dl = ev.get("delta", {})
                        if dl.get("type") == "text_delta" and dl.get("text"):
                            got_delta = co_ra = True
                            t.on_delta(dl["text"])
                    elif et == "content_block_start":
                        cb = ev.get("content_block", {})
                        if cb.get("type") == "tool_use" and cb.get("id") not in tools_thay:
                            tools_thay.add(cb.get("id"))
                            co_ra = True
                            t.on_tool(cb.get("name", "?"), cb.get("input") or {})
                elif ty == "assistant":
                    for b in o.get("message", {}).get("content", []):
                        if b.get("type") == "tool_use" and b.get("id") not in tools_thay:
                            tools_thay.add(b.get("id"))
                            co_ra = True
                            t.on_tool(b.get("name", "?"), b.get("input") or {})
                        elif b.get("type") == "text" and not got_delta and b.get("text"):
                            co_ra = True
                            t.on_delta(b["text"])
                elif ty == "result":
                    if t.cancelled:
                        break
                    if o.get("is_error") or str(o.get("subtype", "success")) != "success":
                        t.on_error(str(o.get("result") or o.get("subtype") or "Claude báo lỗi"), "claude_loi")
                        return "loi"
                    u = o.get("usage") or {}
                    vao = sum(int(u.get(k) or 0) for k in
                              ("input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens"))
                    t.on_done({"text": o.get("result") or "", "co_delta": got_delta, "session_id": session,
                               "usage": {"in": vao, "out": int(u.get("output_tokens") or 0)}})
                    return "ok"
            return self._chet(p, t, co_ra, co_the_thu_lai, qua_han)
        finally:
            timer.cancel()

    def _chet(self, p, t, co_ra, co_the_thu_lai, qua_han):
        """Hết stdout mà chưa có result: bị hủy, quá hạn, hoặc tiến trình chết."""
        if t.cancelled:
            t.on_error("Đã hủy", "da_huy")
            return "chet"
        try:
            p.p.wait(2)
        except subprocess.TimeoutExpired:
            pass
        if qua_han:
            t.on_error("Quá thời gian chờ Claude", "het_gio")
            return "chet"
        if co_the_thu_lai and not co_ra:
            return "chet_som"  # resume hỏng: chạy lại 1 lần không resume
        tail = "".join(p.err).strip()[-300:]
        t.on_error("Claude dừng bất ngờ" + (f": {tail}" if tail else ""), "claude_chet")
        return "chet"
