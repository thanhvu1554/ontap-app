"""Hàm dùng chung: thời gian, đọc/ghi JSON, lỗi API."""
import json
import os
import time

VER = "1.0.0"


def now_ms():
    return int(time.time() * 1000)


def jload(path, default=None):
    """Đọc JSON; thiếu file hoặc hỏng thì trả default."""
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return default


def jsonl(path):
    out = []
    try:
        with open(path, encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if line:
                    try:
                        out.append(json.loads(line))
                    except ValueError:
                        pass
    except OSError:
        pass
    return out


def jdump(obj, indent=None):
    return json.dumps(obj, ensure_ascii=False, separators=(",", ":") if indent is None else None, indent=indent)


def ghi_json(path, obj, indent=None):
    """Ghi nguyên tử (tmp + replace)."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(jdump(obj, indent))
        f.flush()
        os.fsync(f.fileno())  # mất điện giữa chừng không để lại file rỗng
    os.replace(tmp, path)


class ApiError(Exception):
    def __init__(self, code, loi, ma="loi"):
        super().__init__(loi)
        self.code, self.loi, self.ma = code, loi, ma


def bo_hs_khoanh(dap_an):
    """Đáp án có '(HS khoanh)' là bút học sinh, thường sai: không đưa vào bundle."""
    return not dap_an or "(HS khoanh)" in str(dap_an)
