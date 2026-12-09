"""Đa môn: bundle/etag/health/đề/khung/luyện/prompt chat theo môn; môn trống trả rỗng hợp lệ."""
import json
import os
import shutil
import time
import unittest

from ontap import prompts

from .common import Srv, root_tam


def ghi(root, rel, obj):
    p = os.path.join(root, *rel.split("/"))
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w", encoding="utf-8") as f:
        if isinstance(obj, str):
            f.write(obj)
        else:
            json.dump(obj, f, ensure_ascii=False)


def dung_hoa(root):
    """Hóa nhỏ: 2 chương, 3 dạng, 1 đề; Lí/Anh để trống (taxonomy [] như dữ liệu thật hiện nay)."""
    ghi(root, "hethong/hoa/meta.json", {"ten": "Hóa học", "ky_thi": "2027-01-05", "muc_tieu_tuan": 10})
    c1 = [{"ma": "C1.1", "ten": "Cấu hình electron", "bai": 1}] + [
        {"ma": f"C1.{k}", "ten": f"Dạng nguyên tử {k}", "bai": 1} for k in range(2, 14)]
    c2 = [{"ma": f"C2.{k}", "ten": f"Dạng liên kết {k}", "bai": 2} for k in range(1, 14)]
    ghi(root, "hethong/hoa/taxonomy.json", {"C1": {"ten": "Nguyên tử", "bai": [1], "dang": c1},
                                            "C2": {"ten": "Liên kết", "bai": [2], "dang": c2}})
    ghi(root, "hethong/hoa/pham_vi.json", {"ky_thi": "Cuối kỳ I", "chuong": {
        "C1": {"muc": "trong_tam", "trong_so": 1.0, "loai": ["TN", "DS", "TLN", "TL"]},
        "C2": {"muc": "trong_tam", "trong_so": 1.0, "loai": ["TN", "DS", "TLN", "TL"]}}})
    ghi(root, "hethong/hoa/kienthuc/C1.json", {"dang": [{"id": "C1.1", "cach_lam": ["Điền 1s2 2s2…"],
                                                         "loi_hay_sai": "Quên Hund", "vi_du": {"de": "Z=8", "giai": "1s2 2s2 2p4"}}]})
    ghi(root, "hethong/hoa/de/de01.json", {"id": "hoa-d01", "mon": "hoa", "ten": "Đề Hóa mẫu", "thoi_gian": 45,
                                           "cau": [{"id": "1", "loai": "TN"}]})


class Base(unittest.TestCase):
    def setUp(self):
        self.root = root_tam()
        dung_hoa(self.root)
        for m in ("ly", "anh"):
            ghi(self.root, f"hethong/{m}/taxonomy.json", [])  # rỗng kiểu list, như dữ liệu thật
            ghi(self.root, f"hethong/{m}/meta.json", {"ten": m, "ghi_chu": "Chưa có dữ liệu"})
        os.environ["FAKE_LOG"] = os.path.join(self.root, "fake.log")
        self.s = Srv(self.root)

    def tearDown(self):
        self.s.stop()
        os.environ.pop("FAKE_LOG", None)
        shutil.rmtree(self.root, ignore_errors=True)


class TestMonDoc(Base):
    def test_health_liet_ke_mon_co_du_lieu(self):
        _, _, h = self.s.req("GET", "/api/v1/health")
        self.assertEqual(h["mon"], ["toan", "hoa"])
        self.assertEqual(sorted(h["bundle_etags"]), ["hoa", "toan"])
        self.assertEqual(h["bundle_etag"], h["bundle_etags"]["toan"])  # app cũ
        self.assertEqual(h["mon_ho_tro"], ["toan", "ly", "hoa", "anh"])

    def test_bundle_tung_mon_etag_rieng(self):
        _, ht, bt = self.s.req("GET", "/api/v1/bundle?mon=toan")
        _, hh, bh = self.s.req("GET", "/api/v1/bundle?mon=hoa")
        self.assertEqual((bt["mon"], bh["mon"]), ("toan", "hoa"))
        self.assertNotEqual(ht["etag"], hh["etag"])
        self.assertEqual(bh["etag"], hh["etag"])
        self.assertEqual(sorted(bh["taxonomy"]), ["C1", "C2"])
        self.assertEqual(bh["cau_that"], [])  # chưa có đề thật
        self.assertEqual([x["id"] for x in bh["de"]], ["hoa-d01"])
        self.assertEqual(len(bh["tan_suat"]), 26)
        self.assertIn("C2.1", bh["tan_suat"])
        self.assertIn("C1", bh["kienthuc"])
        # đổi dữ liệu Hóa chỉ đổi etag Hóa
        self.s.app.hoc.invalidate()
        ghi(self.root, "hethong/hoa/kienthuc/C2.json", {"dang": []})
        self.s.app.hoc.invalidate()
        self.assertNotEqual(self.s.req("GET", "/api/v1/bundle?mon=hoa")[1]["etag"], hh["etag"])
        self.assertEqual(self.s.req("GET", "/api/v1/bundle?mon=toan")[1]["etag"], ht["etag"])

    def test_mon_trong_tra_rong_hop_le(self):
        for m in ("ly", "anh"):
            st, h, b = self.s.req("GET", f"/api/v1/bundle?mon={m}")
            self.assertEqual(st, 200)
            self.assertEqual((b["mon"], b["taxonomy"], b["cau_that"], b["de"], b["luyen"], b["kienthuc"]),
                             (m, {}, [], [], {}, {}))
            self.assertFalse(b["co_du_lieu"])
            st, _, mt = self.s.req("GET", f"/api/v1/matran?mon={m}")
            self.assertEqual((st, mt["hang"]), (200, []))
            st, _, ml = self.s.req("GET", f"/api/v1/mucluc_thi?mon={m}")
            self.assertEqual(st, 200)
            self.assertIn("Mục lục", ml)
            st, _, k = self.s.req("POST", "/api/v1/khung", {"mon": m, "che_do": "tong"})
            self.assertEqual((st, k["ma"]), (404, "khong_co_du_lieu"))
            self.assertEqual(self.s.req("GET", f"/api/v1/luyen/C1.1?mon={m}")[2], {"ma": "C1.1", "cau": []})

    def test_mon_la_va_dang_tan_cong(self):
        for m in ("xyz", "..", "toan/../hoa", "%2e%2e"):
            self.assertEqual(self.s.req("GET", f"/api/v1/bundle?mon={m}")[0], 404, m)
        self.assertEqual(self.s.req("GET", "/api/v1/de/x?mon=..")[0], 404)

    def test_mon_chua_co_thu_muc_van_rong_hop_le(self):
        shutil.rmtree(os.path.join(self.root, "hethong", "ly"))
        st, _, b = self.s.req("GET", "/api/v1/bundle?mon=ly")
        self.assertEqual((st, b["taxonomy"]), (200, {}))

    def test_de_theo_tien_to_id(self):
        st, _, d = self.s.req("GET", "/api/v1/de/hoa-d01")  # không cần ?mon=
        self.assertEqual((st, d["id"], d["mon"]), (200, "hoa-d01", "hoa"))
        self.assertEqual(self.s.req("GET", "/api/v1/de/hoa-d01?mon=toan")[0], 404)
        self.assertEqual(self.s.req("GET", "/api/v1/de/toan-d01")[0], 200)

    def test_cau_truc_chung_co_ghi_chu(self):
        _, _, bt = self.s.req("GET", "/api/v1/bundle?mon=toan")
        _, _, bh = self.s.req("GET", "/api/v1/bundle?mon=hoa")
        self.assertIsNone(bt["cau_truc_ghi_chu"])
        self.assertIn("bgd_ck", bh["cau_truc"])
        self.assertEqual(bh["cau_truc"], bt["cau_truc"])
        self.assertIn("chung CV 7991", bh["cau_truc_ghi_chu"])
        # khi cau_truc_de.json có riêng cho Hóa thì dùng nó, hết ghi chú
        f = os.path.join(self.root, "hethong", "cau_truc_de.json")
        with open(f, encoding="utf-8") as fh:
            d = json.load(fh)
        d["hoa"] = {"bgd_ck": dict(d["toan"]["bgd_ck"], ten="Hóa riêng")}
        ghi(self.root, "hethong/cau_truc_de.json", d)
        self.s.app.hoc.invalidate()
        _, _, bh = self.s.req("GET", "/api/v1/bundle?mon=hoa")
        self.assertEqual((bh["cau_truc"]["bgd_ck"]["ten"], bh["cau_truc_ghi_chu"]), ("Hóa riêng", None))

    def test_khung_hoa(self):
        st, _, k = self.s.req("POST", "/api/v1/khung", {"mon": "hoa", "che_do": "tong", "seed": 1})
        self.assertEqual(st, 200)
        self.assertEqual((k["mon"], k["id"]), ("hoa", "hoa-d02"))  # d01 đã có
        self.assertIn("chung CV 7991", k["ghi_chu"])
        self.assertEqual(len(k["o"]), 21)
        self.assertTrue(all(o["dang"][:2] in ("C1", "C2") for o in k["o"]))
        self.assertEqual(len({o["dang"] for o in k["o"]}), 21)  # không lặp dạng

    def test_khung_dang_hoa(self):
        st, _, k = self.s.req("POST", "/api/v1/khung", {"mon": "hoa", "che_do": "dang", "ma": ["C2.1"], "so_cau": {"TN": 2}})
        self.assertEqual((st, [o["dang"] for o in k["o"]]), (200, ["C2.1", "C2.1"]))
        # dạng của môn khác không lọt vào
        self.assertEqual(self.s.req("POST", "/api/v1/khung", {"mon": "hoa", "che_do": "dang", "ma": ["C5.3"]})[0], 400)

    def test_ti_le_sai_theo_mon(self):
        sai = [{"ts": 1000 + i, "ma": "C1.1", "cauId": f"s{i}", "loai": "TN", "dung": False, "giay": 3,
                "che_do": "dang", "mon": "hoa"} for i in range(5)]
        sai += [{"ts": 2000, "ma": "C1.1", "cauId": "t", "loai": "TN", "dung": True, "giay": 3, "che_do": "dang"},
                {"ts": 2001, "ma": "C1.1", "cauId": "u", "loai": "TN", "dung": True, "giay": 3, "che_do": "dang", "deId": "toan-d01"}]
        self.s.req("POST", "/api/v1/tiendo", {"attempts": sai})
        from ontap.khung import ti_le_sai
        p = os.path.join(self.root, "du_lieu", "tiendo.json")
        self.assertEqual(ti_le_sai(p, "hoa"), {"C1.1": 1.0})
        self.assertEqual(ti_le_sai(p, "toan"), {"C1.1": 0.0})  # không mon: tính cho Toán
        self.assertEqual(ti_le_sai(p, "anh"), {})


class TestMonJobsChat(Base):
    def test_job_ra_de_hoa(self):
        _, _, k = self.s.req("POST", "/api/v1/khung", {"mon": "hoa", "che_do": "dang", "ma": ["C1.1"], "so_cau": {"TN": 2}})
        st, _, r = self.s.req("POST", "/api/v1/jobs", {"loai": "ra_de", "mon": "hoa", "khung": k})
        self.assertEqual(st, 202, r)
        evs = self.s.sse("GET", r["stream"])
        self.assertEqual(evs[-1][1:], ("done", {"ket_qua": {"de_id": "hoa-d02"}, "giay": evs[-1][2]["giay"]}))
        self.assertTrue(os.path.exists(os.path.join(self.root, "hethong", "hoa", "de", "hoa-d02.json")))
        self.assertTrue(os.path.exists(os.path.join(self.root, "hethong", "hoa", "de", "khung", "hoa-d02.json")))
        self.assertFalse(os.path.exists(os.path.join(self.root, "hethong", "toan", "de", "hoa-d02.json")))
        st, _, d = self.s.req("GET", "/api/v1/de/hoa-d02")
        self.assertEqual((st, d["mon"], len(d["cau"])), (200, "hoa", 2))
        # id Toán không bị ảnh hưởng: đề Toán kế tiếp vẫn là toan-d02
        _, _, kt = self.s.req("POST", "/api/v1/khung", {"che_do": "dang", "ma": ["C4.1"], "so_cau": {"TN": 1}})
        self.assertEqual(kt["id"], "toan-d02")

    def test_job_luyen_hoa_tach_thu_muc(self):
        st, _, r = self.s.req("POST", "/api/v1/jobs", {"loai": "luyen", "mon": "hoa", "ma": "C1.1", "so_cau": 2})
        self.assertEqual(st, 202, r)
        evs = self.s.sse("GET", r["stream"])
        self.assertEqual(evs[-1][1], "done", evs[-1])
        p = os.path.join(self.root, "du_lieu", "app", "luyen", "hoa", "C1.1.json")
        self.assertTrue(os.path.exists(p))
        self.assertFalse(os.path.exists(os.path.join(self.root, "du_lieu", "app", "luyen", "C1.1.json")))
        self.assertEqual(len(self.s.req("GET", "/api/v1/luyen/C1.1?mon=hoa")[2]["cau"]), 2)
        self.assertEqual(self.s.req("GET", "/api/v1/luyen/C1.1")[2]["cau"], [])  # Toán không lẫn
        _, _, b = self.s.req("GET", "/api/v1/bundle?mon=hoa")
        self.assertEqual(b["luyen"], {"C1.1": {"so_cau": 2}})
        self.assertEqual(self.s.req("GET", "/api/v1/bundle?mon=toan")[2]["luyen"].get("C1.1"), None)

    def test_job_mon_trong_bi_tu_choi(self):
        st, _, r = self.s.req("POST", "/api/v1/jobs", {"loai": "luyen", "mon": "ly", "ma": "C1.1"})
        self.assertEqual(st, 400)  # ly chưa có dạng C1.1
        self.assertEqual(self.s.req("POST", "/api/v1/jobs", {"loai": "luyen", "mon": "xyz", "ma": "C1.1"})[0], 404)

    def log(self):
        with open(os.environ["FAKE_LOG"], encoding="utf-8") as f:
            return f.read().splitlines()

    def prompt_cua(self, mon, **kw):
        evs = self.s.sse("POST", "/api/v1/chats/new/turn", dict(text="hi", mon=mon, **kw))
        self.assertEqual(evs[-1][1], "done", evs[-1])
        a = json.loads(self.log()[-1])["argv"]
        sf = a[a.index("--append-system-prompt-file") + 1]
        with open(sf, encoding="utf-8") as f:
            return evs, sf, f.read()

    def test_chat_prompt_theo_mon(self):
        _, sf_t, t = self.prompt_cua("toan")
        self.assertIn("cach_co_giang.md", t)
        self.assertTrue(sf_t.endswith("chat.md"))
        _, sf_h, h = self.prompt_cua("hoa")
        self.assertTrue(sf_h.endswith("chat_hoa.md"))
        self.assertIn(r"\ce{", h)
        self.assertNotIn("cach_co_giang", h)
        self.assertIn("C1.1 Cấu hình electron", h)  # mục lục của Hóa
        self.assertNotIn("C4.1", h)
        _, sf_a, a = self.prompt_cua("anh")
        self.assertIn("KHÔNG dùng LaTeX", a)
        self.assertIn("IPA", a)
        self.assertNotIn(r"\ce{", a)

    def test_chat_luu_mon_va_bo_canh(self):
        evs, _, _ = self.prompt_cua("hoa", boi_canh={"ma": "C1.1"})
        cid = evs[0][2]["chat_id"]
        self.assertEqual(self.s.req("GET", f"/api/v1/chats/{cid}")[2]["mon"], "hoa")
        self.assertIn(("mon", "hoa"), [(k, c.get("mon")) for k in ("mon",) for c in self.s.req("GET", "/api/v1/chats")[2]])
        # lượt sau trong cùng chat vẫn là Hóa dù body không ghi mon
        self.s.sse("POST", f"/api/v1/chats/{cid}/turn", {"text": "tiếp"})
        self.assertEqual(self.s.req("GET", f"/api/v1/chats/{cid}")[2]["mon"], "hoa")
        # bối cảnh dạng đọc từ kienthuc của Hóa
        self.assertEqual(self.s.app.hoc.ngu_canh("hoa", "C1.1").count("Cấu hình electron"), 1)
        self.assertIn("Quên Hund", self.s.app.hoc.ngu_canh("hoa", "C1.1"))
        self.assertEqual(self.s.app.hoc.ngu_canh("ly", "C1.1"), "")

    def test_chat_mon_la(self):
        st, _, r = self.s.req("POST", "/api/v1/chats/new/turn", {"text": "hi", "mon": "xyz"})
        self.assertEqual(st, 404)
        self.assertEqual(self.s.req("POST", "/api/v1/chats/new/warm", {"mon": "xyz"})[0], 404)

    def test_warm_khac_mon_khong_dung_chung_tien_trinh(self):
        self.assertEqual(self.s.req("POST", "/api/v1/chats/new/warm", {"mon": "hoa"})[2]["trang_thai"], "dang_am")
        time.sleep(1.5)  # đợi tiến trình ấm của Hóa kịp ghi log
        self.assertEqual(len(self.log()), 1)
        evs, sf, _ = self.prompt_cua("anh")  # tiến trình ấm của Hóa không được dùng cho Anh
        self.assertTrue(sf.endswith("chat_anh.md"))
        self.assertEqual(len(self.log()), 2)


class TestPrompts(unittest.TestCase):
    def test_moi_mon_co_prompt(self):
        for m in ("toan", "ly", "hoa", "anh"):
            t = prompts.system_chat("MUC", m)
            self.assertIn(f"hethong/{m}/kienthuc", t)
            self.assertIn(f"[[card:de:{m}-d01]]", t)
        self.assertEqual(prompts.system_chat("M", "xyz"), prompts.system_chat("M", "toan"))
        self.assertIn("hethong/hoa/de/khung/hoa-d02.json", prompts.job_ra_de("hoa-d02", "bgd_ck", "hoa"))
        self.assertIn("du_lieu/app/luyen/anh/C1.1.json", prompts.job_luyen("C1.1", "x", 3, ["TH"], ["TN"], 0, "anh"))
        self.assertIn("du_lieu/app/luyen/C1.1.json", prompts.job_luyen("C1.1", "x", 3, ["TH"], ["TN"], 0))


if __name__ == "__main__":
    unittest.main()
