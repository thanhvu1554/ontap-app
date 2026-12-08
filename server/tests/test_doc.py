"""Đọc dữ liệu học: bundle, gzip, ETag/304, đề, ma trận, khung, mục lục, /web cũ. Server chỉ đọc (root thật nếu có)."""
import gzip
import json
import os
import unittest

from .common import ROOT_THAT, Srv


class TestDoc(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.s = Srv(ROOT_THAT)

    @classmethod
    def tearDownClass(cls):
        cls.s.stop()

    def test_health_models(self):
        st, h, d = self.s.req("GET", "/api/v1/health")
        self.assertEqual(st, 200)
        self.assertEqual(h["x-ontap-api"], "1")
        self.assertTrue(d["ok"])
        self.assertEqual(d["ver"][0], "1")
        self.assertIn("busy", d["claude"])
        self.assertEqual(d["ky_thi"], "2027-01-05")
        st, _, m = self.s.req("GET", "/api/v1/models")
        self.assertEqual([x["id"] for x in m["chat"]], ["sonnet-medium", "haiku-high"])
        self.assertEqual([x["id"] for x in m["nap"]], ["sonnet-medium", "haiku-xhigh"])

    def test_bundle_gzip_etag_304(self):
        st, h, raw = self.s.req("GET", "/api/v1/bundle?mon=toan", headers={"Accept-Encoding": "gzip"}, raw=True)
        self.assertEqual(st, 200)
        self.assertEqual(h["content-encoding"], "gzip")
        tag = h["etag"]
        d = json.loads(gzip.decompress(raw))
        for k in ("etag", "mon", "tao_luc", "meta", "muc_luc", "pham_vi", "cau_truc", "taxonomy", "tan_suat",
                  "kienthuc", "cau_that", "de", "luyen"):
            self.assertIn(k, d)
        self.assertEqual(d["etag"], tag)
        self.assertTrue(d["cau_that"])
        self.assertFalse([c for c in d["cau_that"] if "(HS khoanh)" in str(c.get("dap_an"))])
        self.assertTrue({"id", "ma", "phan", "muc_do", "tom_tat", "src", "trang"} <= set(d["cau_that"][0]))
        ts = next(iter(d["tan_suat"].values()))
        self.assertTrue({"de_that", "tong", "theo_loai"} <= set(ts))
        self.assertLessEqual(ts["de_that"], ts["tong"])
        self.assertEqual(sum(ts["theo_loai"].values()), ts["de_that"])
        self.assertTrue(any(x["id"] == "toan-d01" for x in d["de"]))
        # 304 khi không đổi, kể cả kết nối keep-alive dùng lại
        c = self.s.conn()
        st, h2, body = self.s.req("GET", "/api/v1/bundle", headers={"If-None-Match": tag}, conn=c, raw=True)
        self.assertEqual((st, body), (304, b""))
        st, _, _ = self.s.req("GET", "/api/v1/health", conn=c)  # cùng kết nối vẫn sống
        self.assertEqual(st, 200)
        c.close()

    def test_bundle_khong_gzip(self):
        st, h, d = self.s.req("GET", "/api/v1/bundle", headers={"Accept-Encoding": "identity"})
        self.assertEqual(st, 200)
        self.assertNotIn("content-encoding", h)
        self.assertEqual(d["mon"], "toan")

    def test_json_nho_khong_nen_va_lon_nen(self):
        _, h, _ = self.s.req("GET", "/api/v1/health", headers={"Accept-Encoding": "gzip"})
        self.assertNotIn("content-encoding", h)  # ≤ 1 KB
        _, h, _ = self.s.req("GET", "/api/v1/matran", headers={"Accept-Encoding": "gzip"})
        self.assertEqual(h.get("content-encoding"), "gzip")

    def test_mon_la(self):
        st, _, d = self.s.req("GET", "/api/v1/bundle?mon=xyz")
        self.assertEqual(st, 404)
        self.assertEqual(set(d), {"loi", "ma"})

    def test_de_va_luyen(self):
        st, h, d = self.s.req("GET", "/api/v1/de/toan-d01")
        self.assertEqual((st, d["id"]), (200, "toan-d01"))
        st, _, _ = self.s.req("GET", "/api/v1/de/toan-d01", headers={"If-None-Match": h["etag"]}, raw=True)
        self.assertEqual(st, 304)
        self.assertEqual(self.s.req("GET", "/api/v1/de/khong-co")[0], 404)
        st, _, d = self.s.req("GET", "/api/v1/luyen/C5.3")
        self.assertEqual((st, d), (200, {"ma": "C5.3", "cau": []}))

    def test_matran(self):
        st, _, d = self.s.req("GET", "/api/v1/matran?mon=toan")
        self.assertEqual(d["cot"], ["TN", "DS", "TLN", "TL"])
        h0 = d["hang"][0]
        self.assertTrue({"cd", "ten", "pham_vi", "trong_so", "dang"} <= set(h0))
        x = h0["dang"][0]
        self.assertTrue({"ma", "ten", "bai", "de_that", "theo_loai", "co_kien_thuc", "so_luyen"} <= set(x))
        self.assertEqual([h["cd"] for h in d["hang"]], sorted((h["cd"] for h in d["hang"]), key=lambda c: int(c[1:])))

    def test_mucluc_thi(self):
        st, h, t = self.s.req("GET", "/api/v1/mucluc_thi")
        self.assertEqual(st, 200)
        self.assertLessEqual(len(t.encode("utf-8")), 6000)
        self.assertIn("C4.1", t)

    def test_khung_tong(self):
        st, _, k = self.s.req("POST", "/api/v1/khung", {"che_do": "tong", "seed": 7})
        self.assertEqual(st, 200)
        dem = {}
        for o in k["o"]:
            dem[o["loai"]] = dem.get(o["loai"], 0) + 1
        self.assertEqual(dem, {"TN": 12, "DS": 2, "TLN": 4, "TL": 3})
        self.assertEqual(len({o["dang"] for o in k["o"]}), 21)  # không lặp dạng
        self.assertEqual(k["thoi_gian"], 90)
        _, _, k2 = self.s.req("POST", "/api/v1/khung", {"che_do": "tong", "seed": 7})
        self.assertEqual([o["dang"] for o in k["o"]], [o["dang"] for o in k2["o"]])  # cùng seed, cùng khung
        # TLN, TL chỉ lấy chương trọng tâm
        for o in k["o"]:
            if o["loai"] in ("TLN", "TL"):
                self.assertEqual(o["pham_vi"], "trong_tam")

    def test_khung_dang(self):
        st, _, k = self.s.req("POST", "/api/v1/khung", {"che_do": "dang", "ma": ["C4.1", "C5.2"], "so_cau": {"TN": 3, "TLN": 1}})
        self.assertEqual(st, 200)
        self.assertEqual([(o["loai"], o["dang"]) for o in k["o"]],
                         [("TN", "C4.1"), ("TN", "C5.2"), ("TN", "C4.1"), ("TLN", "C5.2")])
        self.assertEqual(self.s.req("POST", "/api/v1/khung", {"che_do": "dang", "ma": []})[0], 400)
        self.assertEqual(self.s.req("POST", "/api/v1/khung", {"che_do": "sai"})[0], 400)

    def test_web_cu_va_tiendo_cu(self):
        c = self.s.conn()
        st, _, _ = self.s.req("GET", "/", conn=c, raw=True)
        self.assertEqual(st, 302)
        st, h, body = self.s.req("GET", "/web/index.html", conn=c, raw=True)
        self.assertEqual(st, 200)
        self.assertIn("text/html", h["content-type"])
        self.assertTrue(body)
        st, _, d = self.s.req("GET", "/api/tiendo", conn=c)
        self.assertEqual((st, isinstance(d["attempts"], list)), (200, True))
        c.close()

    def test_root_that_khong_bi_ghi(self):
        """Server chỉ đọc không được tạo thư mục du_lieu trong root khi chỉ có GET."""
        if os.path.exists(os.path.join(ROOT_THAT, "du_lieu")):
            self.skipTest("root đã có du_lieu từ trước")
        self.s.req("GET", "/api/v1/bundle")
        self.s.req("GET", "/api/v1/chats")
        self.assertFalse(os.path.exists(os.path.join(ROOT_THAT, "du_lieu")))


class TestKhoa(unittest.TestCase):
    def test_onTap_key(self):
        s = Srv(ROOT_THAT, key="bi-mat")
        try:
            self.assertEqual(s.req("GET", "/api/v1/health")[0], 401)
            self.assertEqual(s.req("GET", "/api/v1/health", headers={"X-Ontap-Key": "bi-mat"})[0], 200)
        finally:
            s.stop()


if __name__ == "__main__":
    unittest.main()
