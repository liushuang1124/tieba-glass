#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

APP_PATH="$(find build/Build/Products/Release-iphoneos -maxdepth 1 -name '*.app' -print -quit)"
if [[ -z "${APP_PATH}" ]]; then
  echo "未找到 .app 产物，请先执行 xcodebuild" >&2
  exit 1
fi

rm -rf Payload dist
mkdir -p Payload dist
cp -R "${APP_PATH}" Payload/
zip -qry "dist/TiebaGlass-unsigned.ipa" Payload
shasum -a 256 "dist/TiebaGlass-unsigned.ipa" | tee "dist/TiebaGlass-unsigned.ipa.sha256"

echo "IPA: dist/TiebaGlass-unsigned.ipa"
