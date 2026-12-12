"""Claude giả cho test: đọc stream-json từ stdin, in stream-json mẫu (có delta, tool, result).

Từ khóa trong prompt: CARD (chèn thẻ giữa dòng, chia nhỏ delta), SLOW (chậm), TOOL (dùng tool), DIE (chết giữa chừng).
Prompt của job: tự ghi file đề/câu luyện hợp lệ vào thư mục hiện hành (cwd = root).
"""
import json
import os
import re
import sys
import time

sys.stdin.reconfigure(encoding="utf-8")
sys.stdout.reconfigure(encoding="utf-8")
argv = sys.argv[1:]
resume = argv[argv.index("--resume") + 1] if "--resume" in argv else None
if os.environ.get("FAKE_LOG"):
    with open(os.environ["FAKE_LOG"], "a", encoding="utf-8") as f:
        f.write(json.dumps({"pid": os.getpid(), "argv": argv}) + "\n")
if resume and os.environ.get("FAKE_BAD_RESUME"):
    sys.stderr.write("No conversation found with session ID\n")
    sys.exit(1)
sid = resume or f"sess-{os.getpid()}"


def out(o):
    sys.stdout.write(json.dumps(o, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def delta(t):
    out({"type": "stream_event", "event": {"type": "content_block_delta", "index": 0,
                                            "delta": {"type": "text_delta", "text": t}}})


def cau_mau(i, loai, dang, muc):
    c = {"id": str(i), "loai": loai, "dang": dang, "muc": muc or "TH", "de": f"Đề giả {i} $x$", "loi_giai": "Giải giả"}
    if loai == "TN":
        c.update(pa=["a", "b", "c", "d"], dap_an="A")
    elif loai == "DS":
        c["y"] = [{"t": f"ý {k}", "d": k % 2 == 0, "gt": "vì"} for k in range(4)]
    elif loai == "TLN":
        c["dap_an"] = "1,5"
    return c


def lam_job(text):
    m = re.search(r"hethong/(\w+)/de/khung/(\w+-d\d+)\.json", text)
    if m and "ra đề" in text:
        mon = m.group(1)
        kh = json.load(open(f"hethong/{mon}/de/khung/{m.group(2)}.json", encoding="utf-8"))
        cau = [cau_mau(i + 1, o["loai"], o["dang"], o["muc"]) for i, o in enumerate(kh["o"])]
        d = {"id": kh["id"], "mon": mon, "ten": "Đề giả", "thoi_gian": kh["thoi_gian"], "diem": kh["diem"],
             "cau_truc": kh["cau_truc"], "cau": cau}
        hong = os.environ.get("FAKE_DE")  # giả lập Claude làm sót
        if hong == "thieu_cau":
            d["cau"].pop()
        elif hong == "thieu_truong":
            for k in ("ten", "thoi_gian", "diem", "mon"):
                d.pop(k)
        json.dump(d, open(f"hethong/{mon}/de/{kh['id']}.json", "w", encoding="utf-8"), ensure_ascii=False)
        return
    m = re.search(r"ra (\d+) câu luyện cho dạng (\S+) ", text)
    if m:
        n, ma = int(m.group(1)), m.group(2)
        p = re.search(r"GHI VÀO (\S+\.json)", text).group(1)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        d = json.load(open(p, encoding="utf-8")) if os.path.exists(p) else {"ma": ma, "cau": []}
        k = len(d["cau"])
        for i in range(n):
            c = cau_mau(k + i + 1, "TN", ma, "TH")
            c["id"] = f"{ma}-L{k + i + 1}"
            d["cau"].append(c)
        json.dump(d, open(p, "w", encoding="utf-8"), ensure_ascii=False)


out({"type": "system", "subtype": "init", "session_id": sid})
n = 0
for line in sys.stdin:
    if not line.strip():
        continue
    msg = json.loads(line)
    text = "".join(b.get("text", "") for b in msg["message"]["content"])
    n += 1
    if "DIE" in text:
        sys.exit(3)
    pause = 0.15 if "SLOW" in text else 0.002
    if "TOOL" in text:
        out({"type": "stream_event", "event": {"type": "content_block_start", "index": 0,
                                                "content_block": {"type": "tool_use", "id": f"tu{n}", "name": "Read", "input": {}}}})
        out({"type": "assistant", "message": {"content": [{"type": "tool_use", "id": f"tu{n}", "name": "Read", "input": {}}]}})
    if not os.environ.get("FAKE_NO_WRITE"):
        lam_job(text)
    full = f"pid={os.getpid()} n={n} resume={resume or 'none'}. " + ("Xin chào bạn. " * 3)
    if "RADE" in text:
        delta("Đang ra đề cho bạn.\n[[card:rade:toan]]\n")
    if "CARD" in text:
        full += "\nXem:\n[[card:dang:C5.3]]\nVà:\n  [[card:de:toan-d01]]\nHết.\n"
    for i in range(0, len(full), 5):
        delta(full[i:i + 5])
        time.sleep(pause)
    out({"type": "assistant", "message": {"content": [{"type": "text", "text": full}]}})
    out({"type": "result", "subtype": "success", "is_error": False, "result": full, "session_id": sid,
         "usage": {"input_tokens": 10, "cache_read_input_tokens": 5, "output_tokens": 7}})
