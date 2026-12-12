"""Chat: SSE, nối lại Last-Event-ID, tiến trình ấm, thẻ card, hàng đợi, hủy, resume. Dùng claude giả."""
import json
import os
import shutil
import threading
import time
import unittest

from ontap import claude_runner as cr
from ontap import http as ohttp
from ontap.turns import Emitter

from .common import Srv, root_tam


def chu(evs):
    return "".join(d["t"] for _, t, d in evs if t == "delta")


class Base(unittest.TestCase):
    def setUp(self):
        self.root = root_tam()
        self.log = os.path.join(self.root, "fake.log")
        os.environ["FAKE_LOG"] = self.log
        os.environ.pop("FAKE_BAD_RESUME", None)
        self.s = Srv(self.root)

    def tearDown(self):
        self.s.stop()
        os.environ.pop("FAKE_LOG", None)
        shutil.rmtree(self.root, ignore_errors=True)

    def spawns(self):
        try:
            with open(self.log, encoding="utf-8") as f:
                return [json.loads(x) for x in f]
        except OSError:
            return []

    def turn(self, chat, text, **kw):
        body = dict(text=text, **kw)
        return self.s.sse("POST", f"/api/v1/chats/{chat}/turn", body)


class TestChat(Base):
    def test_sse_day_du_va_noi_lai(self):
        evs = self.turn("new", "Giải thích C5.3 TOOL")
        loai = [t for _, t, _ in evs]
        self.assertEqual(loai[0], "start")
        self.assertEqual(loai[-1], "done")
        self.assertIn("think", loai)
        self.assertIn("delta", loai)
        ids = [i for i, _, _ in evs]
        self.assertEqual(ids, list(range(1, len(ids) + 1)))
        self.assertEqual([d["t"] for _, t, d in evs if t == "think"][0], "Đang dùng Read…")
        start = evs[0][2]
        done = evs[-1][2]
        self.assertTrue(done["tin_id"])
        self.assertEqual(done["usage"], {"in": 15, "out": 7})
        self.assertIn("Xin chào bạn", chu(evs))
        # nối lại giữa chừng: chỉ nhận phần sau seq
        k = ids[len(ids) // 2]
        sau = self.s.sse("GET", f"/api/v1/stream/{start['turn_id']}", headers={"Last-Event-ID": str(k)})
        self.assertEqual([i for i, _, _ in sau], [i for i in ids if i > k])
        # nối lại sau khi đã xong, từ đầu: đủ cả
        het = self.s.sse("GET", f"/api/v1/stream/{start['turn_id']}")
        self.assertEqual(len(het), len(evs))
        # cách 202 + stream riêng
        st, _, r = self.s.req("POST", f"/api/v1/chats/{start['chat_id']}/turn", {"text": "tiếp"})
        self.assertEqual(st, 202)
        sse = self.s.sse("GET", r["stream"])
        self.assertEqual(sse[-1][1], "done")

    def test_hai_luot_cung_tien_trinh_am(self):
        e1 = self.turn("new", "lượt một")
        cid = e1[0][2]["chat_id"]
        e2 = self.turn(cid, "lượt hai")
        t1, t2 = chu(e1), chu(e2)
        pid1 = t1.split("pid=")[1].split()[0]
        self.assertTrue(t2.startswith(f"pid={pid1} n=2"))
        self.assertTrue(t1.startswith(f"pid={pid1} n=1"))
        self.assertEqual(len(self.spawns()), 1)  # chỉ khởi động claude một lần
        self.assertEqual(self.s.req("GET", "/api/v1/health")[2]["claude"]["warm"], 1)
        st, _, c = self.s.req("GET", f"/api/v1/chats/{cid}")
        self.assertEqual([t["vai"] for t in c["tin"]], ["user", "bot", "user", "bot"])
        self.assertEqual(c["tin"][1]["noi_dung"], t1)
        a = self.spawns()[0]["argv"]
        for x in ("-p", "stream-json", "--include-partial-messages", "--append-system-prompt-file", "--allowedTools"):
            self.assertIn(x, a)
        self.assertEqual(a[a.index("--model") + 1:a.index("--model") + 2], ["sonnet"])
        self.assertEqual(a[a.index("--effort") + 1], "medium")
        # system prompt có mục lục kiến thức thi
        sf = a[a.index("--append-system-prompt-file") + 1]
        with open(sf, encoding="utf-8") as f:
            self.assertIn("Mục lục kiến thức thi", f.read())


    def test_lam_am_chat_moi(self):
        st, _, r = self.s.req("POST", "/api/v1/chats/new/warm", {"model": "sonnet-medium"})
        self.assertEqual((st, r["trang_thai"]), (200, "dang_am"))
        st, _, r = self.s.req("POST", "/api/v1/chats/new/warm", {"model": "sonnet-medium"})
        self.assertEqual(r["trang_thai"], "da_am")
        e1 = self.turn("new", "lượt một", model="sonnet-medium")
        self.assertTrue(chu(e1).split()[1] == "n=1")
        self.assertEqual(len(self.spawns()), 1)  # lượt đầu dùng luôn tiến trình đã làm ấm

    def test_doi_model_mo_lai_voi_resume(self):
        e1 = self.turn("new", "một")
        cid = e1[0][2]["chat_id"]
        e2 = self.turn(cid, "hai", model="haiku-high")
        sp = self.spawns()
        self.assertEqual(len(sp), 2)
        self.assertNotEqual(sp[0]["pid"], sp[1]["pid"])
        a = sp[1]["argv"]
        self.assertEqual(a[a.index("--model") + 1], "haiku")
        self.assertEqual(a[a.index("--effort") + 1], "high")
        self.assertIn("--resume", a)
        self.assertIn("resume=sess-", chu(e2))

    def test_resume_hong_thu_lai_khong_resume(self):
        e1 = self.turn("new", "một")
        cid = e1[0][2]["chat_id"]
        os.environ["FAKE_BAD_RESUME"] = "1"
        e2 = self.turn(cid, "hai", model="haiku-high")
        self.assertEqual(e2[-1][1], "done", e2[-1])
        self.assertIn("resume=none", chu(e2))

    def test_the_card(self):
        evs = self.turn("new", "CARD đi")
        cards = [d for _, t, d in evs if t == "card"]
        self.assertEqual(cards, [{"kind": "dang", "id": "C5.3"}, {"kind": "de", "id": "toan-d01"}])
        txt = chu(evs)
        self.assertNotIn("[[card", txt)
        self.assertIn("Xem:", txt)
        self.assertIn("Hết.", txt)
        _, _, c = self.s.req("GET", f"/api/v1/chats/{evs[0][2]['chat_id']}")
        self.assertEqual(c["tin"][1]["the"], cards)

    def test_bot_tu_ra_de(self):
        evs = self.turn("new", "RADE tạo đề mô phỏng")
        self.assertEqual(evs[-1][1], "done")
        self.assertNotIn("rade", [d["kind"] for _, t, d in evs if t == "card"])
        cid = evs[0][2]["chat_id"]
        for _ in range(100):  # job chạy ngầm, xong thì máy chủ thêm tin có nút tải
            _, _, c = self.s.req("GET", f"/api/v1/chats/{cid}")
            if len(c["tin"]) >= 3:
                break
            time.sleep(0.1)
        tin = c["tin"][-1]
        self.assertEqual([k["kind"] for k in tin["the"]], ["tai", "tai", "de"])
        d = tin["the"][2]["id"]
        self.assertEqual(tin["the"][0]["id"], d + ".de")
        self.assertIn(d, tin["noi_dung"])

    def test_gop_delta(self):
        evs = self.turn("new", "gộp")
        self.assertEqual(evs[-1][1], "done")
        n_delta = sum(1 for _, t, _ in evs if t == "delta")
        self.assertGreaterEqual(n_delta, 1)
        self.assertLess(n_delta, len(chu(evs)) / 5)  # fake gửi mỗi 5 ký tự/2 ms; server gộp theo 30 ms

    def test_boi_canh_va_anh(self):
        st, _, u = self.s.req("POST", "/api/v1/upload", b"\xff\xd8\xff\xe0abc", {"Content-Type": "image/jpeg"})
        self.assertEqual(st, 200)
        evs = self.turn("new", "hỏi", anh=[u["id"]], boi_canh={"ma": "C4.1", "che_do": "dang"})
        self.assertEqual(evs[-1][1], "done")
        _, _, c = self.s.req("GET", f"/api/v1/chats/{evs[0][2]['chat_id']}")
        self.assertEqual(c["tin"][0]["anh"], [u["id"]])
        self.assertEqual(c["boi_canh"], {"ma": "C4.1", "che_do": "dang"})

    def test_quan_ly_chat(self):
        cid = self.turn("new", "tiêu đề thử")[0][2]["chat_id"]
        _, _, ds = self.s.req("GET", "/api/v1/chats")
        self.assertEqual([c["id"] for c in ds], [cid])
        self.assertEqual(ds[0]["tieu_de"], "tiêu đề thử")
        st, _, r = self.s.req("PATCH", f"/api/v1/chats/{cid}", {"tieu_de": "Mới"})
        self.assertEqual(r["tieu_de"], "Mới")
        self.assertEqual(self.s.req("DELETE", f"/api/v1/chats/{cid}")[0], 200)
        self.assertEqual(self.s.req("GET", f"/api/v1/chats/{cid}")[0], 404)
        self.assertEqual(self.s.req("POST", "/api/v1/chats/new/turn", {"text": ""})[0], 400)
        self.assertEqual(self.s.req("POST", "/api/v1/chats/new/turn", {"text": "x", "model": "gpt"})[0], 400)

    def test_huy(self):
        st, _, r = self.s.req("POST", "/api/v1/chats/new/turn", {"text": "SLOW dài dài dài"})
        res = {}
        th = threading.Thread(target=lambda: res.update(e=self.s.sse("GET", r["stream"])))
        th.start()
        time.sleep(0.6)
        self.assertEqual(self.s.req("POST", f"{r['stream']}/cancel")[0], 200)
        th.join(10)
        self.assertEqual(res["e"][-1][1], "error")
        self.assertEqual(res["e"][-1][2]["ma"], "da_huy")
        # sau khi hủy vẫn chat tiếp được
        cid = r["chat_id"]
        e = self.turn(cid, "tiếp")
        self.assertEqual(e[-1][1], "done")

    def test_xoa_chat_khi_dang_tra_loi(self):
        """Xóa hội thoại giữa lượt: lượt đó thôi, nhưng luồng chạy Claude không được chết."""
        _, _, d = self.s.req("POST", "/api/v1/chats/new/turn", {"text": "SLOW"})
        self.s.req("DELETE", f"/api/v1/chats/{d['chat_id']}")
        _, _, d2 = self.s.req("POST", "/api/v1/chats/new/turn", {"text": "xin chào"})
        s, _ = self.s.app.hub.get(d2["turn_id"])
        het = time.time() + 30
        while not s.closed and time.time() < het:
            time.sleep(0.1)
        self.assertEqual([e[1] for e in s.ev][-1], "done")

    def test_hang_doi(self):
        _, _, a = self.s.req("POST", "/api/v1/chats/new/turn", {"text": "SLOW một"})
        _, _, b = self.s.req("POST", "/api/v1/chats/new/turn", {"text": "hai"})
        eb = self.s.sse("GET", b["stream"])
        self.assertIn(("queue", {"vi_tri": 1}), [(t, d) for _, t, d in eb])
        self.assertEqual(eb[-1][1], "done")
        self.assertEqual(self.s.sse("GET", a["stream"])[-1][1], "done")

    def test_claude_chet(self):
        e = self.turn("new", "DIE")
        self.assertEqual(e[-1][1], "error")
        self.assertEqual(e[-1][2]["ma"], "claude_chet")
        e = self.turn("new", "vẫn sống")
        self.assertEqual(e[-1][1], "done")

    def test_dong_khi_ranh(self):
        cu = cr.IDLE_S
        cr.IDLE_S = 0.5
        try:
            self.turn("new", "x")
            self.assertEqual(self.s.app.runner.status()["warm"], 1)
            for _ in range(40):
                if self.s.app.runner.status()["warm"] == 0:
                    break
                time.sleep(0.1)
            self.assertEqual(self.s.app.runner.status()["warm"], 0)
        finally:
            cr.IDLE_S = cu


class TestSseToanCuc(Base):
    def test_heartbeat(self):
        cu = ohttp.HEARTBEAT
        ohttp.HEARTBEAT = 0.3
        try:
            e = self.s.sse("GET", "/api/v1/events", dung=("ping",), timeout=5)
            self.assertEqual(e[-1][1], "ping")
        finally:
            ohttp.HEARTBEAT = cu

    def test_events_claude(self):
        res = {}
        th = threading.Thread(target=lambda: res.update(e=self.s.sse("GET", "/api/v1/events", dung=("claude",), toi_da=5)))
        th.start()
        time.sleep(0.3)
        self.turn("new", "kích hoạt")
        th.join(10)
        self.assertEqual(res["e"][-1][1], "claude")
        self.assertEqual(res["e"][-1][2]["busy"], True)


class TestEmitter(unittest.TestCase):
    class Fake:
        def __init__(self):
            self.ev = []

        def emit(self, t, d):
            self.ev.append((t, d))

    def test_the_bi_cat_giua_delta(self):
        f = self.Fake()
        e = Emitter(f, cua_so=0)
        for p in ["Mở đầu\n[[ca", "rd:cau:doc1-0", "02]]", "\nKết ", "[[card:x:y]] giữa dòng\n"]:
            e.delta(p)
        e.end()
        self.assertEqual([d for t, d in f.ev if t == "card"], [{"kind": "cau", "id": "doc1-002"}])
        self.assertEqual("".join(d["t"] for t, d in f.ev if t == "delta"), "Mở đầu\nKết [[card:x:y]] giữa dòng\n")

    def test_gop_30ms(self):
        f = self.Fake()
        e = Emitter(f, cua_so=0.05)
        for i in range(20):
            e.delta("ab")
            time.sleep(0.005)
        time.sleep(0.15)
        e.end()
        self.assertEqual("".join(d["t"] for t, d in f.ev), "ab" * 20)
        self.assertLessEqual(len(f.ev), 6)

    def test_the_cuoi_khong_xuong_dong(self):
        f = self.Fake()
        e = Emitter(f, cua_so=0)
        e.delta("Hi\n[[card:de:toan-d01]]")
        e.end()
        self.assertEqual([d for t, d in f.ev if t == "card"], [{"kind": "de", "id": "toan-d01"}])


if __name__ == "__main__":
    unittest.main()
