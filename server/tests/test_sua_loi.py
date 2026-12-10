"""Các lỗi từng gặp: tiến độ gửi từ app, đề hỏng lọt danh sách, lập khung thiếu loại câu, quyền chat."""
import glob
import json
import os
import shutil
import unittest

from ontap import claude_runner as cr
from ontap import khung
from ontap.hoc import Hoc
from ontap.tinh import tinh

from .common import Srv, root_tam


class Base(unittest.TestCase):
    def setUp(self):
        self.root = root_tam()
        self.s = Srv(self.root)

    def tearDown(self):
        self.s.stop()
        for k in ("FAKE_NO_WRITE", "FAKE_DE"):
            os.environ.pop(k, None)
        shutil.rmtree(self.root, ignore_errors=True)

    def ra_de(self, kieu):
        os.environ["FAKE_DE"] = kieu
        _, _, k = self.s.req("POST", "/api/v1/khung", {"che_do": "dang", "ma": ["C4.1"], "so_cau": {"TN": 3}})
        _, _, r = self.s.req("POST", "/api/v1/jobs", {"loai": "ra_de", "khung": k})
        return k["id"], self.s.sse("GET", r["stream"])[-1]


class TestSuaLoi(Base):
    def test_tien_do_snake_case(self):
        """App mã hóa snake_case; cả đề nộp cùng một ts."""
        ds = [{"ts": 5000, "de_id": "toan-d01", "ma": "C5.3", "cau_id": f"toan-d01:TN-{i}", "loai": "TN",
               "dung": i % 2 == 0, "giay": 3, "che_do": "de", "mon": "toan"} for i in range(18)]
        for _ in range(2):  # gửi lại không nhân đôi
            self.assertEqual(self.s.req("POST", "/api/v1/tiendo", {"attempts": ds})[2]["n"], 18)
        self.assertEqual(len(self.s.req("GET", "/api/v1/tiendo?since=0")[2]["attempts"]), 18)
        self.assertEqual(khung.mon_cua_lan_lam({"de_id": "ly-d01"}), "ly")

    def test_tien_do_bo_ban_ghi_web_cu(self):
        self.s.req("PUT", "/api/tiendo", {"attempts": [{"ts": 1, "deId": "toan-d01", "items": []}]})
        self.assertEqual(self.s.req("GET", "/api/v1/tiendo?since=0")[2]["attempts"], [])
        self.assertEqual(len(self.s.req("GET", "/api/tiendo")[2]["attempts"]), 1)

    def test_de_thieu_cau_khong_lot(self):
        de_id, cuoi = self.ra_de("thieu_cau")
        self.assertEqual((cuoi[1], cuoi[2]["ma"]), ("error", "dau_ra_hong"))
        self.assertEqual(self.s.req("GET", f"/api/v1/de/{de_id}")[0], 404)
        self.assertNotIn(de_id, [x["id"] for x in self.s.req("GET", "/api/v1/bundle")[2]["de"]])
        self.assertEqual(len(glob.glob(os.path.join(self.root, "hethong", "toan", "de", ".hong", "*.json"))), 1)

    def test_de_thieu_truong_duoc_va(self):
        de_id, cuoi = self.ra_de("thieu_truong")
        self.assertEqual(cuoi[1], "done")
        st, _, d = self.s.req("GET", f"/api/v1/de/{de_id}")
        self.assertEqual(st, 200)
        self.assertTrue(d["ten"] and d["mon"] == "toan" and isinstance(d["thoi_gian"], int) and isinstance(d["diem"], dict))
        self.assertIn(de_id, [x["id"] for x in self.s.req("GET", "/api/v1/bundle")[2]["de"]])

    def test_de_dang_ra_bi_an(self):
        h = self.s.app.hoc
        self.s.req("GET", "/api/v1/bundle")
        ten = os.path.join(h.ht, "toan", "de", "toan-d77.json")
        h.an.add("toan-d77")
        with open(ten, "w", encoding="utf-8") as f:
            json.dump({"id": "toan-d77", "cau": []}, f)
        cu = h.etag("toan", tuoi=0)
        self.assertIsNone(h.duong_de("toan", "toan-d77"))
        h.an.discard("toan-d77")
        self.assertNotEqual(h.etag("toan", tuoi=0), cu)  # hiện ra thì ETag đổi, app mới tải lại
        self.assertIsNotNone(h.duong_de("toan", "toan-d77"))

    def test_khung_mon_khong_co_ds_tln(self):
        """Môn chỉ có TN/TL (Anh): vẫn ra được đề 10 điểm. Ít dạng thì lặp dạng, không báo lỗi."""
        p = os.path.join(self.root, "hethong", "anh")
        os.makedirs(p)
        with open(os.path.join(p, "taxonomy.json"), "w", encoding="utf-8") as f:
            json.dump({"C1": {"ten": "U1", "dang": [{"ma": f"C1.{i}", "ten": f"d{i}"} for i in range(1, 6)]}}, f)
        with open(os.path.join(p, "pham_vi.json"), "w", encoding="utf-8") as f:
            json.dump({"chuong": {"C1": {"muc": "trong_tam", "trong_so": 1, "loai": ["TN", "TL"]}}}, f)
        for seed in range(10):
            k = khung.lap(Hoc(self.root), self.root, "anh", "tong", seed=seed)
            self.assertEqual({o["loai"] for o in k["o"]}, {"TN", "TL"})
            self.assertAlmostEqual(sum(o["diem"] for o in k["o"]), 10)
            self.assertIn("cấu trúc tạm", k["ghi_chu"])

    def test_khung_so_cau_sai_kieu(self):
        for x in ({"TN": "ba"}, [1]):
            self.assertEqual(self.s.req("POST", "/api/v1/khung", {"che_do": "dang", "ma": ["C4.1"], "so_cau": x})[0], 400)

    def test_events_khong_phat_lai(self):
        for i in range(5):
            self.s.app.events.emit("cu", {"i": i})
        import threading
        threading.Timer(0.5, lambda: self.s.app.events.emit("moi", {})).start()
        self.assertEqual([t for _, t, _ in self.s.sse("GET", "/api/v1/events", dung=("moi",))], ["moi"])

    def test_gioi_han_job(self):
        ma = []
        for _ in range(6):
            ma.append(self.s.req("POST", "/api/v1/jobs", {"loai": "luyen", "ma": "C4.1", "so_cau": 1})[0])
        self.assertIn(429, ma)


class TestQuyenChat(unittest.TestCase):
    def test_chat_khong_co_python_tuy_y(self):
        self.assertNotIn("python3:*", cr.TOOLS_CHAT)
        self.assertNotIn("Write", cr.TOOLS_CHAT)

    def test_may_tinh(self):
        self.assertEqual(tinh("x = 3; sqrt(x^2 + 16)"), ["5.0"])
        self.assertEqual(tinh("nghiem2(1, -5, 6)"), ["['2.0', '3.0']"])
        self.assertEqual(tinh("he([[1,1],[1,-1]], [3,1])"), ["['2', '1']"])
        for xau in ("__import__('os')", "open('x')", "(1).real", "9**9**9", "[0]*10**9", "lambda: 1", "sum.__class__",
                    "range(10**9)", "_mu(2,3)", "sqrt = 3", "1<<999999", "f'{1}'", "'a'"):
            with self.assertRaises(Exception, msg=xau):
                tinh(xau)


if __name__ == "__main__":
    unittest.main()
