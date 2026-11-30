#!/usr/bin/env bash
# 在任意一台 macOS + Xcode 26 上，一条命令从源码到 unsigned IPA。
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "未安装 XcodeGen，尝试用 Homebrew 安装…"
  brew install xcodegen
fi

echo "==> 生成 Xcode 工程"
xcodegen generate

echo "==> 协议层单测"
(
  cd Packages/TiebaKit
  swift test
)

echo "==> 编译 Release"
xcodebuild \
  -project TiebaGlass.xcodeproj \
  -scheme TiebaGlass \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  build

echo "==> 打包 unsigned IPA"
bash scripts/package-unsigned-ipa.sh

echo
echo "完成："
ls -lh dist/
