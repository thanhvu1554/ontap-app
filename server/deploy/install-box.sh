#!/usr/bin/env bash
# Cài server Ôn lên box mytv. CHẠY TRÊN BOX, từ bản repo đã có (git clone / scp). Không động tới /etc, mạng, tailscale.
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"   # thư mục server/ của repo
DST="$HOME/ontap-app/server"
START="$HOME/start-ontap.sh"
CMD='env PYTHONPATH=$HOME/ontap-app/server python3 -m ontap --root $HOME/Ontap --port 8080'

command -v python3 >/dev/null || { echo "Thiếu python3"; exit 1; }
python3 - <<'PY' || { echo "Cần Python >= 3.11"; exit 1; }
import sys; sys.exit(0 if sys.version_info >= (3, 11) else 1)
PY
[ -d "$HOME/Ontap/hethong" ] || { echo "Không thấy ~/Ontap/hethong"; exit 1; }

# 1. chép mã (bỏ qua nếu repo đã nằm đúng chỗ)
if [ "$SRC" != "$DST" ]; then
  mkdir -p "$DST"
  cp -a "$SRC/ontap" "$DST/"
  find "$DST" -name __pycache__ -type d -prune -exec rm -rf {} +
  echo "Đã chép $SRC/ontap -> $DST/ontap"
fi

# 2. sửa window web trong start-ontap.sh (sao lưu trước)
if [ -f "$START" ]; then
  if grep -q 'ontap --root' "$START"; then
    echo "$START đã dùng python3 -m ontap, bỏ qua"
  elif grep -q 'server\.py' "$START"; then
    cp -a "$START" "$START.bak.$(date +%Y%m%d%H%M%S)"
    # thay lệnh `python3 server.py ...` (kể cả -X utf8, đường dẫn, đối số) bằng lệnh mới
    sed -i -E "s#python3?[[:space:]]+(-[A-Za-z]+[[:space:]]+[A-Za-z0-9]+[[:space:]]+)?[^[:space:]\"';&|]*server\.py([[:space:]]+--?[a-z]+([ =][^[:space:]\"';&|]+)?)*#$CMD#" "$START"
    grep -q 'ontap --root' "$START" || { echo "Không tự sửa được $START: đặt tay lệnh cho window web: $CMD"; exit 1; }
    echo "Đã sửa $START (bản cũ: $START.bak.*)"
  else
    echo "Không thấy server.py trong $START: đặt tay lệnh cho window web: $CMD"
  fi
else
  echo "Chưa có $START: chạy tay: $CMD"
fi

# 3. khởi động lại window web (nếu tmux ontap đang chạy), rồi kiểm tra
if command -v tmux >/dev/null && tmux has-session -t ontap 2>/dev/null; then
  tmux kill-window -t ontap:web 2>/dev/null || true
  tmux new-window -d -t ontap -n web "bash -lc '$CMD'"
  sleep 2
  curl -fsS http://127.0.0.1:8080/api/v1/health && echo && echo "Server mới đã chạy" || echo "Chưa thấy server trả lời, xem: tmux attach -t ontap (window web)"
else
  echo "Chưa có tmux ontap: chạy ~/start-ontap.sh hoặc: $CMD"
fi
