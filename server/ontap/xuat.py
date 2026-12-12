"""Xuất đề ra Word (.docx) trên máy chủ bằng hethong/export_docx.py (cùng bản in như trên laptop)."""
import json
import os
import re
import subprocess
import sys
import threading

from .util import ApiError

ID_RE = re.compile(r"^[a-z]{2,4}-[A-Za-z0-9_-]{1,40}$")
KIEU = {"de": "De", "dapan": "DapAn"}
_lock = threading.Lock()


def _tim(thu_muc, de_id):
    """Tên file đề không nhất thiết là id (vd de01.json chứa toan-d01)."""
    p = os.path.join(thu_muc, f"{de_id}.json")
    if os.path.exists(p):
        return p
    for ten in sorted(os.listdir(thu_muc)) if os.path.isdir(thu_muc) else []:
        if ten.endswith(".json"):
            q = os.path.join(thu_muc, ten)
            try:
                with open(q, encoding="utf-8") as f:
                    if json.load(f).get("id") == de_id:
                        return q
            except (OSError, ValueError, AttributeError):
                pass
    return None


def docx(root, mon, de_id, kieu):
    """-> (đường dẫn .docx, tên file gợi ý). Chỉ chạy lại khi đề mới hơn bản đã xuất."""
    if not ID_RE.match(de_id or "") or kieu not in KIEU or not re.fullmatch(r"[a-z]{2,4}", mon or ""):
        raise ApiError(400, "Tham số xuất không hợp lệ", "tham_so")
    src = _tim(os.path.join(root, "hethong", mon, "de"), de_id)
    if not src:
        raise ApiError(404, f"Không có đề {de_id}", "khong_co")
    out = os.path.join(root, "xuat", f"{de_id}_{KIEU[kieu]}.docx")
    with _lock:  # 1 GB RAM: mỗi lúc xuất một đề
        if not os.path.exists(out) or os.path.getmtime(out) < os.path.getmtime(src):
            try:
                r = subprocess.run([sys.executable, "-X", "utf8", os.path.join(root, "hethong", "export_docx.py"), src],
                                   cwd=root, capture_output=True, text=True, timeout=180)
            except subprocess.TimeoutExpired:
                raise ApiError(504, "Xuất Word quá lâu", "qua_lau")
            if r.returncode != 0 or not os.path.exists(out):
                loi = (r.stderr or r.stdout or "").strip().splitlines()[-1:] or ["không rõ"]
                raise ApiError(500, "Xuất Word lỗi: " + loi[0][:200], "xuat_loi")
    return out, f"{de_id}_{KIEU[kieu]}.docx"
