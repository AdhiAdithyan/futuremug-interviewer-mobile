#!/usr/bin/env bash
# Builds signed release IPAs for the qa (staging) and live (production)
# flavors, the iOS counterpart of build_apks.sh. Both flavors share bundle ID
# com.softland.fip. The flavor picks the backend (see app_config.dart) and the
# home-screen name; the version comes from pubspec.yaml; signing uses the
# Runner target's team (automatic signing), so this needs a Mac signed in to
# that team in Xcode.
set -euo pipefail

cd "$(dirname "$0")"

VERSION_NAME=$(grep -E '^version:' pubspec.yaml | sed -E 's/version:[[:space:]]*([^+]+).*/\1/')
OUT_DIR=build/ios/ipa
mkdir -p "${OUT_DIR}"

for flavor in qa live; do
  echo "=========================================="
  echo " Building ${flavor} IPA v${VERSION_NAME}"
  echo "=========================================="
  flutter build ipa --release --flavor "${flavor}" --output "build/ios/ipa-${flavor}"
  for ipa in "build/ios/ipa-${flavor}"/*.ipa; do
    cp "${ipa}" "${OUT_DIR}/FuturemugPanel_v${VERSION_NAME}_${flavor}.ipa"
  done
  echo ""
done

echo "=========================================="
echo " Success! Both IPAs are ready in ${OUT_DIR}/"
echo "=========================================="
ls -lh "${OUT_DIR}/FuturemugPanel_v${VERSION_NAME}_qa.ipa" "${OUT_DIR}/FuturemugPanel_v${VERSION_NAME}_live.ipa"
