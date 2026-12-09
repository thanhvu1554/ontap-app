#!/bin/bash
# Ký IPA. Dùng: ~/ky.sh On-YYYYMMDD-sha.ipa  (mật khẩu p12 đọc từ ~/.on-cert/pass)
set -euo pipefail
C=~/.on-cert; D=$(cat ~/.ota-dir)
[ -s $C/pass ] || { echo "thiếu $C/pass"; exit 1; }
N=$(basename "$1" .ipa); W=$(mktemp -d ~/ky.XXXX); trap 'rm -rf "$W"' EXIT
~/zsign-src/zsign/bin/zsign -f -k $C/on.p12 -p "$(tr -d '\r\n' < $C/pass)" -m $C/on.mobileprovision -t "$W" -z 6 -o "$W/out.ipa" "$1"
[ -s "$W/out.ipa" ]
mv "$W/out.ipa" "$D/$N.ipa"
ls -1t $D/*.ipa | tail -n +4 | xargs -r rm --   # giữ 3 bản gần nhất
~/trang.sh
