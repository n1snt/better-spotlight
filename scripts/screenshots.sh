#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

out="$PWD/docs/screenshots"
work="$(mktemp -d "${TMPDIR:-/tmp}/better-spotlight-shots.XXXXXX")"
trap 'rm -rf "$work"' EXIT
mkdir -p "$out" "$work/home/Library/Caches/local.better-spotlight"

# Fixed, offline quotes: 1 USD = 0.8 GBP; 1 USD = 80 INR.
day="$(date -u +%F)"
cat > "$work/home/Library/Caches/local.better-spotlight/currency-rates.json" <<EOF
{"table":{"date":"$day","usd":{"usd":1,"gbp":0.8,"inr":80}},"fetched":$(date +%s)}
EOF

xcrun clang -fobjc-arc -Wall -Wextra -Werror -Os scripts/screenshots.m \
  native/Panel.m native/SearchSurface.m native/ResultsList.m native/ResultCell.m \
  native/LauncherSettings.m native/CurrencyAmount.m native/RateTable.m native/CurrencyRates.m \
  native/SettingsWindow.m native/ExcludedAppsView.m native/SettingsPage.m native/PointField.m \
  -framework AppKit -framework ImageIO -o "$work/screenshots"
CFFIXED_USER_HOME="$work/home" HOME="$work/home" "$work/screenshots" "$out"
sips -s format png "$out"/*.png >/dev/null
