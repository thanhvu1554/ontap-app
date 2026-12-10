"""python3 -m ontap --root ~/Ontap --port 8080 [--host 0.0.0.0]"""
import argparse
import os
import signal
import sys
import threading

from .app import App
from .http import make_server


def main():
    ap = argparse.ArgumentParser(prog="ontap")
    ap.add_argument("--root", default=os.path.expanduser("~/Ontap"), help="thư mục Ontap (có hethong/)")
    ap.add_argument("--host", default="0.0.0.0")
    ap.add_argument("--port", type=int, default=8080)
    ap.add_argument("--cong-khai", type=int, default=0, help="cổng localhost cho Cloudflare Tunnel (0: tắt)")
    ap.add_argument("--khoa", default=os.path.expanduser("~/.on-khoa"), help="file chứa khóa của cửa công khai")
    a = ap.parse_args()
    if not os.path.isdir(os.path.join(a.root, "hethong")):
        sys.exit(f"Không thấy {a.root}/hethong: sai --root?")
    app = App(a.root, os.environ.get("ONTAP_KEY") or None)
    app.start()
    srv = make_server(app, a.host, a.port)
    print(f"Ôn: http://{a.host}:{a.port}/  root={app.root}", flush=True)
    if a.cong_khai:
        khoa = ""
        if os.path.isfile(a.khoa):
            with open(a.khoa, encoding="utf-8") as f:
                khoa = f.read().strip()
        if len(khoa) < 32:
            print("Cửa công khai TẮT: thiếu khóa (≥ 32 ký tự) ở", a.khoa, flush=True)
        else:
            ck = make_server(app, "127.0.0.1", a.cong_khai, khoa)
            threading.Thread(target=ck.serve_forever, daemon=True).start()
            print(f"Cửa công khai: 127.0.0.1:{a.cong_khai}", flush=True)

    def dung(*_):  # tắt bằng tmux kill-session (SIGHUP) hay kill: vẫn phải đóng Claude con, không để mồ côi ăn RAM
        raise KeyboardInterrupt

    for ten in ("SIGTERM", "SIGHUP"):
        if hasattr(signal, ten):
            signal.signal(getattr(signal, ten), dung)
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        app.stop()


if __name__ == "__main__":
    main()
