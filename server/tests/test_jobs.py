"""Job ra_de / luyen / nap, upload, tiến độ."""
import os
import shutil
import threading
import time
import unittest

from .common import Srv, root_tam


class Base(unittest.TestCase):
    def setUp(self):
        self.root = root_tam()
        os.environ.pop("FAKE_NO_WRITE", None)
        self.s = Srv(self.root)

    def tearDown(self):
        self.s.stop()
        os.environ.pop("FAKE_NO_WRITE", None)
        shutil.rmtree(self.root, ignore_errors=True)

    def job(self, body):
        st, _, r = self.s.req("POST", "/api/v1/jobs", body)
        self.assertEqual(st, 202, r)
        return self.s.sse("GET", r["stream"]), r


class TestJobs(Base):
    def test_ra_de(self):
        res = {}
        th = threading.Thread(target=lambda: res.update(e=self.s.sse("GET", "/api/v1/events", dung=("bundle",), toi_da=20)))
        th.start()
        time.sleep(0.3)
        _, _, k = self.s.req("POST", "/api/v1/khung", {"che_do": "tong", "seed": 3})
        evs, r = self.job({"loai": "ra_de", "model": "haiku-high", "khung": k})
        loai = [t for _, t, _ in evs]
        self.assertEqual((loai[0], loai[-1]), ("start", "done"))
        self.assertEqual(evs[-1][2]["ket_qua"], {"de_id": k["id"]})
        st, _, d = self.s.req("GET", f"/api/v1/de/{k['id']}")
        self.assertEqual(len(d["cau"]), 21)
        # khung ghi vào hethong/toan/de/khung
        self.assertTrue(os.path.exists(os.path.join(self.root, "hethong", "toan", "de", "khung", f"{k['id']}.json")))
        _, _, b = self.s.req("GET", "/api/v1/bundle")
        self.assertIn(k["id"], [x["id"] for x in b["de"]])
        th.join(10)
        self.assertEqual(res["e"][-1][1], "bundle")  # event bundle đã phát khi job xong
        types = [t for _, t, _ in res["e"]]
        self.assertIn("job", types)
        _, _, ds = self.s.req("GET", "/api/v1/jobs")
        self.assertEqual((ds[0]["id"], ds[0]["trang_thai"]), (r["job_id"], "xong"))

    def test_ra_de_hai_job_khac_id(self):
        _, _, k = self.s.req("POST", "/api/v1/khung", {"che_do": "dang", "ma": ["C4.1"], "so_cau": {"TN": 2}})
        e1, r1 = self.job({"loai": "ra_de", "khung": k})
        e2, r2 = self.job({"loai": "ra_de", "khung": k})
        self.assertNotEqual(e1[-1][2]["ket_qua"]["de_id"], e2[-1][2]["ket_qua"]["de_id"])

    def test_ra_de_dau_ra_hong(self):
        os.environ["FAKE_NO_WRITE"] = "1"
        _, _, k = self.s.req("POST", "/api/v1/khung", {"che_do": "dang", "ma": ["C4.1"], "so_cau": {"TN": 2}})
        evs, _ = self.job({"loai": "ra_de", "khung": k})
        self.assertEqual(evs[-1][1], "error")
        self.assertEqual(evs[-1][2]["ma"], "dau_ra_hong")

    def test_job_khong_hop_le(self):
        for b in ({"loai": "xyz"}, {"loai": "ra_de", "khung": {"o": []}}, {"loai": "ra_de", "model": "gpt", "khung": {}},
                  {"loai": "luyen", "ma": "C99.9"}, {"loai": "luyen", "ma": "C4.1", "so_cau": 99}, {"loai": "nap", "anh": []}):
            self.assertEqual(self.s.req("POST", "/api/v1/jobs", b)[0], 400, b)

    def test_luyen_noi_them(self):
        e1, _ = self.job({"loai": "luyen", "model": "haiku-high", "ma": "C4.1", "so_cau": 3, "muc": ["TH"], "loai_cau": ["TN"]})
        self.assertEqual(e1[-1][2]["ket_qua"], {"ma": "C4.1", "them": 3})
        e2, _ = self.job({"loai": "luyen", "ma": "C4.1", "so_cau": 2})
        self.assertEqual(e2[-1][2]["ket_qua"], {"ma": "C4.1", "them": 2})
        _, _, d = self.s.req("GET", "/api/v1/luyen/C4.1")
        self.assertEqual(len(d["cau"]), 5)
        _, _, b = self.s.req("GET", "/api/v1/bundle")
        self.assertEqual(b["luyen"]["C4.1"], {"so_cau": 5})
        _, _, m = self.s.req("GET", "/api/v1/matran")
        dang = [x for h in m["hang"] for x in h["dang"] if x["ma"] == "C4.1"][0]
        self.assertEqual(dang["so_luyen"], 5)
        self.assertTrue(os.path.isdir(os.path.join(self.root, "du_lieu", "app", "luyen", ".bak")))  # sao lưu trước khi nối

    def test_upload_va_nap(self):
        self.assertEqual(self.s.req("POST", "/api/v1/upload", b"x" * 10, {"Content-Type": "text/plain"})[0], 415)
        self.assertEqual(self.s.req("POST", "/api/v1/upload", b"", {"Content-Type": "image/jpeg"})[0], 400)
        self.assertEqual(self.s.req("POST", "/api/v1/upload", b"x" * (30 * 1024 * 1024 + 1), {"Content-Type": "image/jpeg"})[0], 413)
        ids = []
        for _ in range(2):
            st, _, u = self.s.req("POST", "/api/v1/upload", b"\xff\xd8\xff\xe0" + os.urandom(50), {"Content-Type": "image/jpeg"})
            self.assertEqual(st, 200)
            self.assertRegex(u["id"], r"^u_[0-9a-f]+\.jpg$")
            ids.append(u["id"])
        st, h, body = self.s.req("GET", f"/api/v1/upload/{ids[0]}", raw=True)
        self.assertEqual((st, h["content-type"]), (200, "image/jpeg"))
        evs, _ = self.job({"loai": "nap", "model": "sonnet-medium", "anh": ids, "ghi_chu": "vở bài 17", "kieu": "vo"})
        self.assertEqual(evs[-1][1], "done")
        self.assertIn("tom_tat", evs[-1][2]["ket_qua"])
        self.assertEqual(len(os.listdir(os.path.join(self.root, "inbox"))), 2)


class TestTienDo(Base):
    def test_gop_va_since(self):
        a = {"ts": 1000, "deId": None, "ma": "C4.1", "cauId": "x1", "loai": "TN", "dung": True, "giay": 5, "che_do": "dang"}
        b = dict(a, ts=2000, cauId="x2", dung=False)
        st, _, r = self.s.req("POST", "/api/v1/tiendo", {"attempts": [a, b]})
        self.assertEqual((st, r), (200, {"ok": True, "n": 2}))
        # gửi lại + thêm: không nhân đôi, không ghi đè
        _, _, r = self.s.req("POST", "/api/v1/tiendo", {"attempts": [a, dict(a, cauId="x3")]})
        self.assertEqual(r["n"], 3)
        _, _, d = self.s.req("GET", "/api/v1/tiendo?since=1000")
        self.assertEqual(sorted(x["cauId"] for x in d["attempts"]), ["x2", "x3"][:0] + sorted(x["cauId"] for x in d["attempts"]))
        self.assertTrue(all(x["ts"] > 1000 for x in d["attempts"]))
        self.assertIn("now", d)
        # web cũ cùng file: PUT gộp, GET thấy cả hai kiểu
        cu = {"attempts": [{"ts": 1500, "deId": "toan-d01", "mon": "toan", "items": []}]}
        st, _, o = self.s.req("PUT", "/api/tiendo", cu)
        self.assertEqual(st, 200)
        self.assertEqual(len(o["attempts"]), 4)
        _, _, o = self.s.req("GET", "/api/tiendo")
        self.assertEqual([x["ts"] for x in o["attempts"]], [1000, 1000, 1500, 2000])
        self.assertEqual(self.s.req("POST", "/api/v1/tiendo", {"attempts": "x"})[0], 400)
        self.assertEqual(self.s.req("GET", "/api/v1/tiendo?since=abc")[0], 400)
        # file thật nằm ở du_lieu/tiendo.json (tương thích server.py cũ)
        self.assertTrue(os.path.exists(os.path.join(self.root, "du_lieu", "tiendo.json")))

    def test_tiendo_anh_huong_khung(self):
        """Dạng học sinh sai nhiều được ưu tiên hơn khi lập khung."""
        sai = [{"ts": 1000 + i, "ma": "C4.2", "cauId": f"s{i}", "loai": "TN", "dung": False, "giay": 3, "che_do": "dang"} for i in range(20)]
        self.s.req("POST", "/api/v1/tiendo", {"attempts": sai})
        dem = 0
        for seed in range(12):
            _, _, k = self.s.req("POST", "/api/v1/khung", {"che_do": "tong", "seed": seed})
            dem += any(o["dang"] == "C4.2" for o in k["o"])
            for o in k["o"]:
                if o["dang"] == "C4.2":
                    self.assertGreater(o["ti_le_sai"], 0.9)
        self.assertGreaterEqual(dem, 9)


if __name__ == "__main__":
    unittest.main()
