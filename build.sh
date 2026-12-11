#!/usr/bin/env bash
# AstrBot Console iOS — 出包脚本（Mac 或 GitHub Actions macOS runner）
# 产物：build/Archive.xcarchive → build/AstrBotConsole.ipa（exportArchive 需签名身份；
# 无签名身份时用 -allowProvisioningUpdates 或 CI 证书，见 README「侧载/上架」一节）
set -euo pipefail
cd "$(dirname "$0")"

command -v xcodegen >/dev/null || brew install xcodegen
xcodegen generate

xcodebuild -project AstrBotConsole.xcodeproj \
  -scheme AstrBotConsole -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath build/Archive \
  archive

xcodebuild -exportArchive \
  -archivePath build/Archive \
  -exportOptionsPlist ExportOptions.plist \
  -exportPath build/ipa || {
    echo "!! 无签名身份导致导出失败：可改用 Xcode → Product → Archive 手动出包，或走 CI 证书"
    exit 1
  }

echo "✅ IPA: $(ls build/ipa/*.ipa 2>/dev/null | head -1)"