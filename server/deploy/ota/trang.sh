#!/bin/bash
# Dựng manifest + trang cài + ~/.ota.json cho bản IPA mới nhất theo địa chỉ tunnel hiện tại (~/.ota-url).
set -euo pipefail
D=$(cat ~/.ota-dir); H="$(cat ~/.ota-url)/$(basename "$D")"
F=$(ls -1t $D/*.ipa | head -1); N=$(basename "$F" .ipa)
B=$(python3 - "$F" <<'P'
import sys,zipfile,plistlib,re
z=zipfile.ZipFile(sys.argv[1]);n=next(x for x in z.namelist() if re.fullmatch(r'Payload/[^/]+\.app/Info\.plist',x))
print(plistlib.loads(z.read(n))['CFBundleVersion'])
P
)
cat > $D/manifest.plist <<X
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>items</key><array><dict>
<key>assets</key><array><dict><key>kind</key><string>software-package</string><key>url</key><string>$H/$N.ipa</string></dict></array>
<key>metadata</key><dict><key>bundle-identifier</key><string>com.thanhvu.on</string><key>bundle-version</key><string>$B</string><key>kind</key><string>software</string><key>title</key><string>Ôn</string></dict>
</dict></array></dict></plist>
X
I="itms-services://?action=download-manifest&url=$H/manifest.plist"
cat > $D/index.html <<X
<!doctype html><html lang="vi"><meta charset="utf-8"><meta name="robots" content="noindex"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Cài app Ôn</title>
<style>:root{color-scheme:light dark}body{font:17px -apple-system,sans-serif;margin:0;min-height:100vh;display:grid;place-content:center;gap:16px;padding:24px;text-align:center}a{background:#5b4bd6;color:#fff;padding:16px 40px;border-radius:99px;text-decoration:none;font-weight:600}p{margin:0;opacity:.65}</style>
<h1>Ôn</h1><a href="${I/&/&amp;}">Cài đặt</a><p>$N<br>$(date '+%H:%M %d/%m/%Y')</p></html>
X
printf '{"build":"%s","ten":"%s","url":"%s","trang":"%s/"}\n' "$B" "$N" "$I" "$H" > ~/.ota.json.tmp; mv ~/.ota.json.tmp ~/.ota.json
echo "$H/"
