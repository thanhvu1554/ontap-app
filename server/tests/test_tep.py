"""Tệp PDF/Word: nhận theo nội dung, tách ảnh trang + chữ cho Claude."""
import io
import os
import tempfile
import unittest

from ontap import tep


def _pdf():
    import pypdfium2 as pdfium
    d = pdfium.PdfDocument.new()
    for _ in range(2):
        d.new_page(300, 400)
    b = io.BytesIO()
    d.save(b)
    return b.getvalue()


def _docx():
    import docx
    d = docx.Document()
    d.add_paragraph("Câu 1. Giải phương trình x + 1 = 0")
    t = d.add_table(rows=1, cols=2)
    t.cell(0, 0).text = "A. -1"
    b = io.BytesIO()
    d.save(b)
    return b.getvalue()


class TestTep(unittest.TestCase):
    def test_loai(self):
        self.assertEqual(tep.loai(_pdf(), "application/pdf"), "pdf")
        self.assertEqual(tep.loai(_docx(), "application/vnd.openxmlformats-officedocument.wordprocessingml.document"), "docx")
        self.assertEqual(tep.loai(b"\xff\xd8\xff\xe0abc", "image/jpeg"), "jpg")
        self.assertIsNone(tep.loai(b"hello", "text/plain"))
        self.assertIsNone(tep.loai(b"PK\x03\x04garbage", "application/zip"))

    def test_chuan_bi(self):
        with tempfile.TemporaryDirectory() as d:
            p = os.path.join(d, "u_abc.pdf")
            open(p, "wb").write(_pdf())
            ra = tep.chuan_bi(p)
            self.assertEqual([os.path.basename(x) for x in ra], ["u_abc_p01.jpg", "u_abc_p02.jpg"])
            self.assertTrue(all(os.path.getsize(x) > 0 for x in ra))
            q = os.path.join(d, "u_abd.docx")
            open(q, "wb").write(_docx())
            ra = tep.chuan_bi(q)
            chu = open(ra[0], encoding="utf-8").read()
            self.assertIn("Giải phương trình", chu)
            self.assertIn("| A. -1", chu)


if __name__ == "__main__":
    unittest.main()
