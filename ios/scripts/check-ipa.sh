#!/usr/bin/env bash
# Kiểm cấu trúc IPA unsigned: Payload/*.app có Info.plist, trang chat + KaTeX, ảnh màn chào; không có chữ ký/profile.
set -euo pipefail
IPA="$1"
LIST=$(unzip -Z1 "$IPA")
APPDIR=$(echo "$LIST" | grep -E '^Payload/[^/]+\.app/$' | head -n1)
[ -n "$APPDIR" ] || { echo "thiếu Payload/*.app"; exit 1; }
for f in Info.plist web/chat.html web/chat.js web/md.js web/vendor/katex/katex.min.js mock-bundle.json sang.jpg credits.json; do
  echo "$LIST" | grep -qx "${APPDIR}${f}" || { echo "thiếu ${f}"; exit 1; }
done
if echo "$LIST" | grep -qE '(_CodeSignature/|embedded\.mobileprovision)'; then
  echo "IPA có dấu vết ký"; exit 1
fi
echo "IPA OK: $APPDIR ($(du -h "$IPA" | cut -f1))"
