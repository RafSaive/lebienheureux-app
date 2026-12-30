#!/bin/bash
# Les captures des stores, dans un simulateur d'iPhone ou d'iPad.
#   tool/captures.sh "iPhone 18 Pro Max" ~/captures/pro-max [article]
set -euo pipefail
nom=$1 dossier=$2 article=${3:-0}
mkdir -p "$dossier"

id=$(xcrun simctl list devices available | sed -nE "s/^ +$nom \(([0-9A-F-]{36})\).*/\1/p" | tail -1)
[ -n "$id" ] || id=$(xcrun simctl create "$nom" "$nom")
xcrun simctl bootstatus "$id" -b >/dev/null
xcrun simctl ui "$id" appearance light
# L'heure des captures d'Apple, une batterie pleine, un réseau parfait.
xcrun simctl status_bar "$id" override --time 9:41 --batteryState charged \
  --batteryLevel 100 --cellularBars 4 --wifiBars 3 --operatorName "" || true

journal=$(mktemp)
flutter run -d "$id" -t tool/captures.dart --dart-define=ARTICLE="$article" \
  >"$journal" 2>&1 </dev/null &
app=$!
trap 'kill $app 2>/dev/null || true; xcrun simctl status_bar "$id" clear || true; xcrun simctl shutdown "$id" || true' EXIT

vues=0
for _ in $(seq 900); do
  while read -r vue; do
    sleep 1
    xcrun simctl io "$id" screenshot --type=png "$dossier/$vue.png" 2>/dev/null
    echo "$vue"
    vues=$((vues + 1))
  done < <(grep -o 'CAPTURE:[0-9a-z-]*' "$journal" | sed 's/CAPTURE://' | tail -n +$((vues + 1)) || true)
  if grep -q 'CAPTURE-RATEE' "$journal"; then grep -A8 'CAPTURE-RATEE' "$journal"; exit 1; fi
  grep -q 'CAPTURE-FIN' "$journal" && exit 0
  kill -0 $app 2>/dev/null || { tail -30 "$journal"; exit 1; }
  sleep 1
done
echo "Trop long, voir $journal"; exit 1
