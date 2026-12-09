#!/bin/bash
# Chạy trong tmux 'ota': web tĩnh chỉ nghe localhost + Cloudflare quick tunnel; URL đổi thì dựng lại trang.
R=~/ota-pub; mkdir -p $R; : > $R/index.html
[ -s ~/.ota-dir ] || { d=$R/$(openssl rand -hex 12); mkdir -p $d; : > ~/.ota-dir; echo $d > ~/.ota-dir; }
(cd $R && exec python3 -m http.server 8099 --bind 127.0.0.1 >/dev/null 2>&1) & 
trap 'kill 0' EXIT
/usr/local/bin/cloudflared --config /dev/null tunnel --no-autoupdate --url http://127.0.0.1:8099 2>&1 | while read -r l; do
  u=$(grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' <<<"$l") && [ "$u" != "https://api.trycloudflare.com" ] && { echo "$u" > ~/.ota-url; ~/trang.sh; }
  echo "$l" | grep -iE "ERR|trycloudflare"
done
