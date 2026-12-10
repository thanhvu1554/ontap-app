"""Cửa công khai: không có khóa thì mọi thứ chỉ là HELLO WORLD!, không lộ gì về máy chủ."""
import http.client
import socket
import threading
import unittest

from ontap.http import make_server

from .common import ROOT_THAT, Srv

KHOA = "k" * 40


class TestCongKhai(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.s = Srv(ROOT_THAT)
        cls.ck = make_server(cls.s.app, "127.0.0.1", 0, KHOA)
        cls.port = cls.ck.server_address[1]
        threading.Thread(target=cls.ck.serve_forever, daemon=True).start()

    @classmethod
    def tearDownClass(cls):
        cls.ck.shutdown()
        cls.ck.server_close()
        cls.s.stop()

    def goi(self, m, p, khoa=None, body=None):
        c = http.client.HTTPConnection("127.0.0.1", self.port, timeout=10)
        c.request(m, p, body=body, headers={"X-Ontap-Key": khoa} if khoa is not None else {})
        r = c.getresponse()
        kq = r.status, {k.lower(): v for k, v in r.getheaders()}, r.read()
        c.close()
        return kq

    def test_khong_khoa_chi_hello(self):
        for m in ("GET", "POST", "PUT", "DELETE", "PATCH", "OPTIONS", "TRACE", "LA"):
            for p in ("/", "/api/v1/health", "/api/tiendo", "/web/", "/web/index.html", "/khong-co", "/../../etc/passwd"):
                for k in (None, "", "sai", "khóa".encode().decode("latin-1")):
                    st, h, b = self.goi(m, p, k)
                    self.assertEqual((st, b), (200, b"HELLO WORLD!"), (m, p, k))
                    self.assertEqual(h["cloudflare-cdn-cache-control"], "no-store")
                    for la in ("x-ontap-api", "server", "location", "etag"):
                        self.assertNotIn(la, h)

    def test_khong_khoa_head_va_post_body(self):
        self.assertEqual(self.goi("HEAD", "/api/v1/health")[2], b"")
        self.assertEqual(self.goi("POST", "/api/v1/tiendo", body=b"{}")[2], b"HELLO WORLD!")

    def test_yeu_cau_hong(self):
        with socket.create_connection(("127.0.0.1", self.port), timeout=10) as s:
            s.sendall(b"BAY BA\r\n\r\n")
            b = s.recv(4096)
        self.assertIn(b"HELLO WORLD!", b)
        self.assertNotIn(b"Python", b)

    def test_co_khoa(self):
        st, h, _ = self.goi("GET", "/api/v1/health", KHOA)
        self.assertEqual((st, h["x-ontap-api"]), (200, "1"))
        self.assertEqual(h["cloudflare-cdn-cache-control"], "no-store")
        self.assertEqual(self.goi("GET", "/khong-co", KHOA)[0], 404)
        st, h, _ = self.goi("GET", "/api/v1/bundle?mon=toan", KHOA)
        c = http.client.HTTPConnection("127.0.0.1", self.port, timeout=10)
        c.request("GET", "/api/v1/bundle?mon=toan", headers={"X-Ontap-Key": KHOA, "If-None-Match": "W/" + h["etag"]})
        self.assertEqual(c.getresponse().status, 304)
        c.close()


if __name__ == "__main__":
    unittest.main()
