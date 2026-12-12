"""Chấm phát âm: chuyển file ghi âm sang Space ZeroGPU (Hugging Face) rồi trả JSON điểm.

Space riêng tư nên cần token Hugging Face (quyền read): biến môi trường HF_TOKEN hoặc file ~/.hf_token.
Token chỉ nằm trên box, không vào app, không vào repo.
"""
import json
import os
import urllib.request
import uuid

SPACE = os.environ.get("ONTAP_CHAM_SPACE", "https://thanhvu155-on-cham.hf.space")


def _token():
    t = os.environ.get("HF_TOKEN")
    if t:
        return t.strip()
    p = os.path.expanduser("~/.hf_token")
    if os.path.exists(p):
        with open(p, encoding="utf-8") as f:
            return f.read().strip()
    return None


def co_san():
    return bool(_token())


def _req(url, data=None, headers=None, timeout=120):
    h = {"Authorization": f"Bearer {_token()}"}
    h.update(headers or {})
    return urllib.request.urlopen(urllib.request.Request(url, data=data, headers=h), timeout=timeout)


def _upload(data, ten):
    b = uuid.uuid4().hex
    body = (f"--{b}\r\nContent-Disposition: form-data; name=\"files\"; filename=\"{ten}\"\r\n"
            f"Content-Type: application/octet-stream\r\n\r\n").encode() + data + f"\r\n--{b}--\r\n".encode()
    with _req(f"{SPACE}/gradio_api/upload", body, {"Content-Type": f"multipart/form-data; boundary={b}"}) as r:
        path = json.load(r)[0]
    return {"path": path, "meta": {"_type": "gradio.FileData"}, "orig_name": ten}


def cham(audio, ten, cau, mau=None):
    """audio: bytes ghi âm; mau: bytes giọng mẫu (mp3) hoặc None. Trả dict của Space ({'loi':…} nếu hỏng)."""
    if not _token():
        return {"loi": "Box chưa có token Hugging Face (~/.hf_token)"}
    vao = [_upload(audio, ten), cau, _upload(mau, "mau.mp3") if mau else None]
    with _req(f"{SPACE}/gradio_api/call/cham", json.dumps({"data": vao}).encode(),
              {"Content-Type": "application/json"}) as r:
        eid = json.load(r)["event_id"]
    ev = None
    with _req(f"{SPACE}/gradio_api/call/cham/{eid}", timeout=180) as r:
        for dong in r:
            dong = dong.decode("utf-8", "replace").strip()
            if dong.startswith("event:"):
                ev = dong[6:].strip()
            elif dong.startswith("data:") and ev in ("complete", "error"):
                if ev == "error":
                    return {"loi": "Máy chấm báo lỗi (Space đang khởi động hoặc hết lượt GPU), thử lại sau ít phút"}
                out = json.loads(dong[5:].strip())
                return out[0] if isinstance(out, list) and out else {"loi": "Máy chấm trả rỗng"}
    return {"loi": "Máy chấm không trả lời"}
