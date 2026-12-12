"""Lượt chat: Emitter (gộp delta 30 ms, tách thẻ card) + vòng đời một lượt."""
import os
import re
import threading
import time

from . import claude_runner as cr
from . import khung as khung_mod
from . import tep
from .prompts import ghi_neu_doi, system_chat
from .util import ApiError, now_ms

CARD = re.compile(r"^\s*\[\[card:(dang|cau|de|xuat|luyen|mo|tai|rade):([^\]\s]{1,64})\]\]\s*$")
VIEC = {"rade"}  # thẻ việc: máy chủ tự làm, không gửi xuống app
TAG = "[[card:"
CUA_SO = 0.03  # gộp delta theo cửa sổ 30 ms


class Emitter:
    """Nhận chữ từ Claude -> phát `delta` (gộp 30 ms) và `card` (dòng riêng [[card:kind:id]]) lên stream."""

    def __init__(self, stream, cua_so=CUA_SO):
        self.stream, self.cua_so = stream, cua_so
        self.lock = threading.Lock()
        self.buf = []
        self.hold = ""  # đầu dòng có thể là thẻ: giữ lại tới khi biết chắc
        self.dau_dong = True
        self.timer = None
        self.last = 0.0
        self.text = []  # chữ đã phát (không có dòng thẻ)
        self.cards = []
        self.viec = []  # [(kind, id)] việc bot giao cho máy chủ

    def _co_the_la_the(self, s):
        t = s.lstrip()
        return t == "" or TAG.startswith(t) or (t.startswith(TAG) and len(s) < 120)

    def _flush(self):
        if self.buf:
            t = "".join(self.buf)
            self.buf.clear()
            self.text.append(t)
            self.last = time.time()
            self.stream.emit("delta", {"t": t})

    def _card(self, m):
        k = {"kind": m.group(1), "id": m.group(2)}
        if k["kind"] in VIEC:
            if (k["kind"], k["id"]) not in self.viec:
                self.viec.append((k["kind"], k["id"]))
            return
        if k not in self.cards:
            self._flush()
            self.cards.append(k)
            self.stream.emit("card", k)

    def delta(self, text):
        with self.lock:
            s, self.hold = self.hold + text, ""
            dau = self.dau_dong
            while s:
                i = s.find("\n")
                if i >= 0:
                    dong, s = s[:i + 1], s[i + 1:]
                    m = CARD.match(dong) if dau else None
                    if m:
                        self._card(m)
                    else:
                        self.buf.append(dong)
                    dau = True
                else:
                    if dau and self._co_the_la_the(s):
                        self.hold = s
                    else:
                        self.buf.append(s)
                        dau = False
                    s = ""
            self.dau_dong = dau
            self._hen()

    def _hen(self):
        if not self.buf or self.timer:
            return
        cho = self.last + self.cua_so - time.time()
        if cho <= 0:
            self._flush()
        else:
            self.timer = threading.Timer(cho, self._het_gio)
            self.timer.daemon = True
            self.timer.start()

    def _het_gio(self):
        with self.lock:
            self.timer = None
            self._flush()

    def event(self, typ, data):
        """Sự kiện khác (think...): xả chữ đang đệm trước để giữ đúng thứ tự."""
        with self.lock:
            self._flush()
            self.stream.emit(typ, data)

    def end(self):
        with self.lock:
            if self.timer:
                self.timer.cancel()
                self.timer = None
            if self.hold:
                m = CARD.match(self.hold)
                if m:
                    self._card(m)
                else:
                    self.buf.append(self.hold)
                self.hold = ""
            self._flush()

    def van_ban(self):
        return "".join(self.text)


class Turn:
    """Một lượt chat đang chạy."""

    def __init__(self, app, chat_id, stream, model_id):
        self.app, self.chat_id, self.stream, self.model_id = app, chat_id, stream, model_id
        self.em = Emitter(stream)
        self.t0 = time.time()
        self.task = None
        self.xong = False
        self.chay = False
        self.job = None  # job máy chủ làm theo thẻ việc của bot

    def _luu_bot(self, text, extra=None):
        ch = self.app.chats
        with ch.lock:
            c = ch.get(self.chat_id)
            if extra and extra.get("session_id"):
                c["session_id"] = extra["session_id"]
            tin = None
            if text.strip():
                tin = ch.them_tin(c, "bot", text, the=self.em.cards)
            ch.luu(c)
            return tin

    def _luu_neu_con(self, text, extra=None):
        """Hội thoại có thể bị xóa khi bot đang trả lời: khi đó không còn gì để lưu."""
        try:
            return self._luu_bot(text, extra)
        except ApiError:
            return None

    def _chot(self, typ, data):
        self.xong = True
        self.stream.emit(typ, data)
        self.stream.close()

    # callback của Task
    def on_queue(self, vi_tri):
        if not self.chay:  # bỏ qua báo hàng đợi muộn khi lượt đã chạy
            self.stream.emit("queue", {"vi_tri": vi_tri})

    def on_start(self):
        self.chay = True

    def on_delta(self, t):
        self.em.delta(t)

    def on_tool(self, name, inp):
        self.em.event("think", {"t": f"Đang dùng {name}…"})

    def on_done(self, res):
        if not res["co_delta"] and res["text"]:
            self.em.delta(res["text"])
        self.em.end()
        tin = self._luu_neu_con(self.em.van_ban(), res)
        if self.em.viec:
            return self._lam_viec(res)
        self._chot("done", {"tin_id": tin["id"] if tin else None, "usage": res["usage"],
                            "giay": round(time.time() - self.t0, 1)})

    # ---- việc bot giao: máy chủ làm luôn, lượt chat giữ mở để hiện tiến độ rồi trả nút tải ----
    def _lam_viec(self, res):
        kind, arg = self.em.viec[0]
        mon = arg if self.app.hoc.co_mon(arg) else "toan"
        try:
            kh = khung_mod.lap(self.app.hoc, self.app.root, mon, "tong", None, None, None)
            job = self.app.jobs.tao({"loai": "ra_de", "mon": mon, "khung": kh}, theo=self._theo_job)
        except Exception as e:
            loi = getattr(e, "loi", None) or str(e)
            return self._ket_viec(f"Không bắt đầu ra đề được: {loi}", [])
        self.job = job
        self.em.event("think", {"t": f"Đang ra đề {job.params.get('de_id')} (vài phút)…"})

    def _theo_job(self, su_kien, data):
        if self.xong:
            return
        if su_kien == "progress":
            self.em.event("think", {"t": f"Ra đề: {data.get('buoc', '')} · {data.get('phan_tram', 0)}%"})
        elif su_kien == "xong":
            d = data.get("de_id")
            the = [{"kind": "tai", "id": f"{d}.de"}, {"kind": "tai", "id": f"{d}.dapan"}, {"kind": "de", "id": d}]
            self._ket_viec(f"Xong đề **{d}**: bấm nút dưới để tải file Word (đề, đáp án), hoặc làm luôn trên app.", the)
        elif su_kien == "loi":
            self._ket_viec(f"Ra đề bị lỗi: {data}. Nhắn lại để thử lần nữa.", [])

    def _ket_viec(self, text, the):
        for k in the:
            self.em.cards.append(k)
            self.stream.emit("card", k)
        self.em.event("delta", {"t": "\n\n" + text})
        ch = self.app.chats
        try:
            with ch.lock:
                c = ch.get(self.chat_id)
                cuoi = c["tin"][-1] if c.get("tin") else None
                if cuoi and cuoi.get("vai") == "bot":
                    cuoi["noi_dung"] = (cuoi.get("noi_dung") or "") + "\n\n" + text
                    cuoi["the"] = list(self.em.cards)
                else:
                    ch.them_tin(c, "bot", text, the=the)
                ch.luu(c)
        except ApiError:
            pass
        self._chot("done", {"giay": round(time.time() - self.t0, 1)})

    def on_error(self, loi, ma):
        if self.xong:
            return
        self.em.end()
        self._luu_neu_con(self.em.van_ban())  # giữ phần chữ đã nhận (vd bị hủy giữa chừng)
        self._chot("error", {"loi": loi, "ma": ma})

    def huy(self):
        if self.job:
            self.app.jobs.huy(self.job)
            if not self.xong:
                self._chot("done", {"giay": round(time.time() - self.t0, 1), "huy": True})
            return
        self.app.runner.cancel(self.task)


def lich_su_ngan(c, n=6):
    """Đoạn hội thoại gần nhất, dùng khi mất session và phải mở lại từ đầu."""
    ds = [f"{'Học sinh' if t['vai'] == 'user' else 'Gia sư'}: {t['noi_dung'][:400]}" for t in c["tin"][-n - 1:-1]]
    return "[Hội thoại trước đó]\n" + "\n".join(ds) + "\n\n" if ds else ""


def chat_prompt(app, mon):
    """File system prompt của môn (chat_<mon>.md; Toán giữ tên cũ chat.md)."""
    ten = "chat.md" if mon == "toan" else f"chat_{mon}.md"
    return ghi_neu_doi(os.path.join(app.hoc.app_dir, "prompt", ten), system_chat(app.hoc.mucluc_thi(mon), mon))


def bat_dau(app, chat_id, body):
    """Tạo/mở chat, lưu tin user, xếp việc cho Claude. Trả Turn."""
    text = str(body.get("text") or "").strip()
    anh = [a for a in (body.get("anh") or []) if isinstance(a, str)]
    if not text and not anh:
        raise ApiError(400, "Tin nhắn trống", "thieu_text")
    model_id = body.get("model") or app.mac_dinh("chat")
    if model_id not in {m["id"] for m in app.models()["chat"]}:
        raise ApiError(400, f"Model không hợp lệ: {model_id}", "model")
    paths = []
    for a in anh:
        p = app.duong_upload(a)
        if not p:
            raise ApiError(400, f"Không có tệp {a}", "anh")
        try:
            paths += tep.chuan_bi(p)
        except Exception as e:
            raise ApiError(400, f"Không đọc được tệp {a}: {e}", "dinh_dang")
    bc = body.get("boi_canh") if isinstance(body.get("boi_canh"), dict) else None
    ch = app.chats
    mon_req = body.get("mon") or (bc or {}).get("mon")
    if mon_req and not app.hoc.co_mon(mon_req):
        raise ApiError(404, f"Chưa có môn {mon_req}", "mon")
    with ch.lock:
        if chat_id == "new":
            c = ch.tao(model_id, bc, mon_req or "toan")
            c["tieu_de"] = (text or "Ảnh")[:40]
        else:
            c = ch.get(chat_id)
        mon = c.setdefault("mon", mon_req or "toan")  # môn của hội thoại cố định từ lúc tạo (chat cũ = toan)
        doi_bc = bool(bc) and bc != c.get("boi_canh")
        if bc:
            c["boi_canh"] = bc
        c["model"] = model_id
        ch.them_tin(c, "user", text, anh=anh)
        ch.luu(c)
        cid = c["id"]
        ngu = app.hoc.ngu_canh(mon, bc.get("ma"), bc.get("cau_id"), bc.get("che_do")) if (bc and (doi_bc or chat_id == "new")) else ""
        hist = lich_su_ngan(c)
    nho = ("Tệp học sinh gửi (ảnh trang, chữ trích từ PDF/Word; xem bằng Read):\n" + "\n".join(f"- {p}" for p in paths) + "\n") if paths else ""
    prompt = "\n".join(x for x in (ngu, nho, text) if x)
    tid, stream = app.hub.new("t")
    turn = Turn(app, cid, stream, model_id)
    app.hub.objs[tid] = turn
    stream.emit("start", {"turn_id": tid, "chat_id": cid, "model": model_id})
    sf = chat_prompt(app, mon)
    t = cr.Task("chat", cid, model_id, prompt, sf, cr.TOOLS_CHAT,
                session_fn=lambda: ch.get(cid).get("session_id"),
                fallback_prompt=hist + "\n".join(x for x in (ngu or app.hoc.ngu_canh(mon, (c.get("boi_canh") or {}).get("ma")), nho, text) if x),
                timeout=600)
    t.on_queue, t.on_start, t.on_delta, t.on_tool = turn.on_queue, turn.on_start, turn.on_delta, turn.on_tool
    t.on_done, t.on_error = turn.on_done, turn.on_error
    turn.task = t
    turn.chat_id = cid
    turn.tid = tid
    ahead = app.runner.submit(t)
    if ahead:
        turn.on_queue(ahead)
    return turn


def lam_am(app, chat_id, body):
    """POST /chats/<id|new>/warm: mở sẵn Claude cho chat sắp gõ."""
    model_id = (body or {}).get("model") or app.mac_dinh("chat")
    if model_id not in {m["id"] for m in app.models()["chat"]}:
        raise ApiError(400, f"Model không hợp lệ: {model_id}", "model")
    sid, mon = None, (body or {}).get("mon") or "toan"
    if chat_id != "new":
        c = app.chats.get(chat_id)
        sid, mon = c.get("session_id"), c.get("mon") or "toan"
    if not app.hoc.co_mon(mon):
        raise ApiError(404, f"Chưa có môn {mon}", "mon")
    sf = chat_prompt(app, mon)
    return app.runner.warm(None if chat_id == "new" else chat_id, model_id, sf, cr.TOOLS_CHAT, sid)
