#!/usr/bin/env bash
# Builds signed release APKs for the qa (staging) and live (production)
# flavors. Both flavors share applicationId com.softland.fip, so a device holds
# only one of them at a time. The flavor picks the backend (see app_config.dart);
# the version comes from pubspec.yaml; signing comes from android/key.properties.
set -euo pipefail

cd "$(dirname "$0")"

VERSION_NAME=$(grep -E '^version:' pubspec.yaml | sed -E 's/version:[[:space:]]*([^+]+).*/\1/')
OUT_DIR=build/app/outputs/flutter-apk
BASE="FuturemugPanel_v${VERSION_NAME}"

if [ ! -f android/key.properties ]; then
  echo "android/key.properties is missing: release builds would be debug-signed." >&2
  exit 1
fi

for flavor in qa live; do
  echo "=========================================="
  echo " Building ${flavor} APK v${VERSION_NAME}"
  echo "=========================================="
  flutter build apk --release --flavor "${flavor}"
  echo ""
done

echo "=========================================="
echo " Success! Both APKs are ready in ${OUT_DIR}/"
echo "=========================================="
ls -lh "${OUT_DIR}/${BASE}_qa.apk" "${OUT_DIR}/${BASE}_live.apk"
