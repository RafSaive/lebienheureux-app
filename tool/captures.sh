#!/bin/bash
# Les captures des stores, dans un simulateur d'iPhone ou d'iPad.
#   tool/captures.sh "iPhone 18 Pro Max" ~/captures/pro-max [article [écoute [sans]]]
# « article » : l'article ouvert ; « écoute » : celui lu à voix haute ; « sans » :
# les articles à laisser de côté (6513,6524), pour ne montrer ni visage ni photo
# de presse dans une fiche de store.
# BINAIRE=chemin/Runner.app réutilise une app déjà construite avec ce script et
# les mêmes articles : les séries suivantes ne repassent pas par Xcode.
set -euo pipefail
nom=$1 dossier=$2 article=${3:-0} ecoute=${4:-0} sans=${5:-}
app=be.lebienheureux.lebienheureux
mkdir -p "$dossier"

if [ -z "${BINAIRE:-}" ]; then
  flutter build ios --simulator --debug -t tool/captures.dart \
    --dart-define=ARTICLE="$article" --dart-define=ECOUTE="$ecoute" \
    --dart-define=SANS="$sans"
  BINAIRE=build/ios/iphonesimulator/Runner.app
fi

# Les parenthèses de « iPad Pro 13-inch (M5) » font partie du nom.
motif=$(printf '%s' "$nom" | sed 's/[][().*+?^$|\\]/\\&/g')
id=$(xcrun simctl list devices available | sed -nE "s/^ +$motif \(([0-9A-F-]{36})\).*/\1/p" | tail -1)
[ -n "$id" ] || id=$(xcrun simctl create "$nom" "$nom")
# simctl range le journal de l'app à l'intérieur du simulateur.
sortie=/tmp/captures-$$.log
journal=$HOME/Library/Developer/CoreSimulator/Devices/$id/data$sortie
trap 'xcrun simctl status_bar "$id" clear || true; xcrun simctl shutdown "$id" || true' EXIT
xcrun simctl bootstatus "$id" -b >/dev/null
xcrun simctl ui "$id" appearance light
# L'heure des captures d'Apple, une batterie pleine, un réseau parfait.
xcrun simctl status_bar "$id" override --time 9:41 --batteryState charged \
  --batteryLevel 100 --cellularBars 4 --wifiBars 3 --operatorName "" || true

# Sans « flutter run », dont le journal se fige parfois : l'app écrit
# directement dans le nôtre.
# On repart d'une app vide : elle ressortirait sinon le journal de la fois
# d'avant, avec les articles qu'on voulait laisser de côté.
xcrun simctl uninstall "$id" $app || true
xcrun simctl install "$id" "$BINAIRE"
for essai in 1 2 3 4; do
  # Un simulateur tout juste démarré refuse parfois l'app qu'il installe.
  SIMCTL_CHILD_OS_ACTIVITY_DT_MODE=enable xcrun simctl launch \
    --terminate-running-process --stdout="$sortie" --stderr="$sortie" \
    "$id" $app && break
  [ $essai -lt 4 ] || exit 1
  sleep 5
done

touch "$journal"
vues=0
for _ in $(seq 600); do
  while read -r vue; do
    sleep 1
    xcrun simctl io "$id" screenshot --type=png "$dossier/$vue.png" 2>/dev/null
    # L'app attend ce fichier pour passer à l'écran suivant.
    touch "$(xcrun simctl get_app_container "$id" $app data)/tmp/photo-$vue"
    echo "$(date +%T) $vue"
    vues=$((vues + 1))
  done < <(grep -ao 'CAPTURE:[0-9a-z-]*' "$journal" | sed 's/CAPTURE://' | tail -n +$((vues + 1)) || true)
  if grep -aq 'CAPTURE-RATEE' "$journal"; then grep -a -A8 'CAPTURE-RATEE' "$journal"; exit 1; fi
  grep -aq 'CAPTURE-FIN' "$journal" && exit 0
  sleep 1
done
echo "Trop long, voir $journal"; exit 1
