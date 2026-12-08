"""python3 -m ontap --root ~/Ontap --port 8080 [--host 0.0.0.0]"""
import argparse
import os
import sys

from .app import App
from .http import make_server


def main():
    ap = argparse.ArgumentParser(prog="ontap")
    ap.add_argument("--root", default=os.path.expanduser("~/Ontap"), help="thư mục Ontap (có hethong/)")
    ap.add_argument("--host", default="0.0.0.0")
    ap.add_argument("--port", type=int, default=8080)
    a = ap.parse_args()
    if not os.path.isdir(os.path.join(a.root, "hethong")):
        sys.exit(f"Không thấy {a.root}/hethong: sai --root?")
    app = App(a.root, os.environ.get("ONTAP_KEY") or None)
    app.start()
    srv = make_server(app, a.host, a.port)
    print(f"Ôn: http://{a.host}:{a.port}/  root={app.root}", flush=True)
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        app.stop()


if __name__ == "__main__":
    main()
