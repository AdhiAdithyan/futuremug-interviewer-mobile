#!/usr/bin/env bash
# Builds signed release APKs for QA (staging) and LIVE (production).
# The version comes from pubspec.yaml; signing comes from android/key.properties.
set -euo pipefail

cd "$(dirname "$0")"

VERSION_NAME=$(grep -E '^version:' pubspec.yaml | sed -E 's/version:[[:space:]]*([^+]+).*/\1/')
OUT_DIR=build/app/outputs/flutter-apk
BASE="FuturemugPanel_v${VERSION_NAME}"

if [ ! -f android/key.properties ]; then
  echo "android/key.properties is missing: release builds would be debug-signed." >&2
  exit 1
fi

build_env() {
  local env=$1 label=$2 api=$3
  echo "=========================================="
  echo " Building ${label} APK (${env}) v${VERSION_NAME}"
  echo " API: ${api}"
  echo "=========================================="
  flutter build apk --release --dart-define=APP_ENV="${env}"
  cp "${OUT_DIR}/app-release.apk" "${OUT_DIR}/${BASE}_$(echo "$label" | tr '[:upper:]' '[:lower:]').apk"
  echo ""
}

build_env staging QA   https://newdev.futuremug.com/v1/api/panel
build_env prod    LIVE https://futuremug.co.in/v1/api/panel

echo "=========================================="
echo " Success! Both APKs are ready in ${OUT_DIR}/"
echo "   - ${BASE}_qa.apk"
echo "   - ${BASE}_live.apk"
echo "=========================================="
ls -lh "${OUT_DIR}/${BASE}_qa.apk" "${OUT_DIR}/${BASE}_live.apk"
