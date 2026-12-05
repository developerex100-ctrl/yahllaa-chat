#!/usr/bin/env bash
# Runs on the App Go server. Copies the freshly built APKs into the public
# download folder and refreshes version.json so the in-app updater sees it.
set -euo pipefail
BUILD="${BUILD:?BUILD kosong}"
TGL="${TGL:?TGL kosong}"
d=/opt/server/public/unduh
mkdir -p "$d"
mv /tmp/unduh-arm64.apk "$d/yahllaa-chat-arm64.apk"
mv /tmp/unduh-armv7.apk "$d/yahllaa-chat-armv7.apk"
mv /tmp/unduh-universal.apk "$d/yahllaa-chat-universal.apk"
chmod 644 "$d"/*.apk
printf '%s' "{\"build\": ${BUILD}, \"url\": \"https://api.yahllaachat.my.id/unduh/yahllaa-chat-arm64.apk\", \"notes\": \"Rilis ${BUILD}.\"}" > "$d/version.json"
p="$d/index.html"
if [ ! -f "$p" ]; then p=$(ls "$d"/*.html 2>/dev/null | head -1 || true); fi
if [ -n "$p" ] && [ -f "$p" ]; then
  sed -i -E "s/Rilis [0-9]+/Rilis ${BUILD}/; s/[0-9]{1,2} (Januari|Februari|Maret|April|Mei|Juni|Juli|Agustus|September|Oktober|November|Desember) [0-9]{4}/${TGL}/" "$p"
fi
ls -l "$d" | head -n 12
cat "$d/version.json"
echo
