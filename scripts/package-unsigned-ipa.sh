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

# 允许 ProMotion 高帧率（INFOPLIST_KEY_ 不支持任意自定义键，这里直接写入）。
PLIST="Payload/$(basename "${APP_PATH}")/Info.plist"
/usr/libexec/PlistBuddy -c "Delete :CADisableMinimumFrameDurationOnPhone" "${PLIST}" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :CADisableMinimumFrameDurationOnPhone bool true" "${PLIST}"

zip -qry "dist/TiebaGlass-unsigned.ipa" Payload
shasum -a 256 "dist/TiebaGlass-unsigned.ipa" | tee "dist/TiebaGlass-unsigned.ipa.sha256"

echo "IPA: dist/TiebaGlass-unsigned.ipa"
