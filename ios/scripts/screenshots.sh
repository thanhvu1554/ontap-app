#!/usr/bin/env bash
# Mở simulator, chạy app ở chế độ mock từng màn (sáng + tối) và chụp ảnh.
# Dùng: screenshots.sh <đường dẫn On.app> <thư mục ra>   |   screenshots.sh --boot-only
set -euo pipefail
CAI=0; if [ "${1:-}" = "--cai" ]; then CAI=1; shift; fi
APP="${1:-}"; OUT="${2:-screenshots}"
BUNDLE_ID="${BUNDLE_ID:-com.thanhvu.on}"
SCREENS="${SCREENS:-home onlai chat chathist chatstream chatdone drawer chuong chuongds tomtat dang dang8020 dangthat luyen luyentln luyends luyentl luyenxong luyenjob matran taode de lambai nap khung job ketqua phieu botem pet ngoaingu mucluc caidat}"
SCREENS="${CHI:-$SCREENS}"
SPLASHES="${SPLASHES:-1 2 3 4 5 6}"
mkdir -p "$OUT"
# Giới hạn giờ cho từng lệnh: simctl mà treo thì bỏ qua, không kéo cả job hết giờ.
han() { local s="$1"; shift; perl -e 'alarm shift; exec @ARGV' "$s" "$@"; }

UDID=$(xcrun simctl list devices available -j | jq -r '
  [.devices | to_entries[] | select(.key | test("iOS")) | .value[]
   | select(.name | test("^iPhone 1[78]( Pro)?$"))] | sort_by(.name) | .[0].udid')
if [ -z "$UDID" ] || [ "$UDID" = "null" ]; then
  echo "Không có simulator iPhone 17/18"; xcrun simctl list devices available; exit 1
fi
NAME=$(xcrun simctl list devices -j | jq -r --arg u "$UDID" '.devices[][] | select(.udid==$u) | .name')
echo "Dùng $NAME ($UDID)"
xcrun simctl boot "$UDID" 2>/dev/null || true
if [ "$APP" = "--boot-only" ]; then exit 0; fi
han 240 xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 \
  --cellularMode active --cellularBars 4 --wifiBars 3 || true
han 180 xcrun simctl install "$UDID" "$APP"
if [ "$CAI" = 1 ]; then exit 0; fi

shot() { # <tên file> <đối số app...>
  local name="$1"; shift
  han 20 xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
  local container
  container=$(han 20 xcrun simctl get_app_container "$UDID" "$BUNDLE_ID" data) || { echo "!! $name: simctl treo khi tìm thư mục app"; return 0; }
  rm -f "$container/tmp/shot-ready"
  han 60 xcrun simctl launch "$UDID" "$BUNDLE_ID" -mock 1 -mockKieu "${KIEU:-gon}" "$@" >/dev/null || echo "!! $name: simctl launch treo/lỗi"
  # App tạo tmp/shot-ready khi màn đã vẽ xong; hết giờ thì chụp luôn và ghi lại để biết.
  local ok=0
  for _ in $(seq 1 "${READY_TRIES:-40}"); do
    if [ -f "$container/tmp/shot-ready" ]; then ok=1; break; fi
    sleep 0.5
  done
  if [ "$ok" = 0 ]; then
    echo "!! $name: hết giờ chờ shot-ready"
    ls -la "$container/tmp" 2>&1 | head -5 || true
    ls -t ~/Library/Logs/DiagnosticReports 2>/dev/null | head -5 || true
    han 20 xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -i "thanhvu" || echo "(app không còn chạy)"
    local ips
    ips=$(ls -t ~/Library/Logs/DiagnosticReports/On-*.ips 2>/dev/null | head -1 || true)
    if [ -n "$ips" ]; then grep -E '"(exception|termination|asi|faultingThread)"|crashed|\.swift' "$ips" | head -25 || true; fi
  fi
  sleep "${SHOT_DELAY:-0.6}"
  if han 40 xcrun simctl io "$UDID" screenshot "$OUT/$name.png" >/dev/null; then echo "chụp $name"; else echo "!! $name: chụp treo/lỗi"; fi
}

for MODE in ${MODES:-light dark}; do
  xcrun simctl ui "$UDID" appearance "$MODE"
  for S in $SCREENS; do shot "${S}-${MODE}" -mockScreen "$S"; done
  [ -n "${CHI:-}" ] && continue
  # Môn chưa có dữ liệu (mock chỉ có Toán): màn chính và màn học hiện trạng thái chờ đề/vở.
  shot "home-ly-${MODE}" -mockScreen home -mockMon ly
  shot "luyen-anh-${MODE}" -mockScreen chuong -mockMon anh
  for N in $SPLASHES; do shot "splash${N}-${MODE}" -mockSplash "$N"; done
done
[ -n "${CHI:-}" ] && exit 0
# Khung giữa chừng của từng màn chào (sáng): nhìn được chuyển động đang diễn ra.
xcrun simctl ui "$UDID" appearance light
for N in $SPLASHES; do shot "splash${N}-mid" -mockSplash "$N" -mockSplashP 0.45; done
shot "splash3-asm" -mockSplash 3 -mockSplashP 0.66
