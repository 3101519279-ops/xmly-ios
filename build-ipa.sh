#!/bin/bash
# 在 macOS 上本地出未签名 IPA（需 Xcode 15+ 与 xcodegen）
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "缺少 xcodegen，先执行: brew install xcodegen"
  exit 1
fi

xcodegen generate

xcodebuild \
  -project Xmly.xcodeproj \
  -scheme Xmly \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP="build/Build/Products/Release-iphoneos/Xmly.app"
rm -rf Payload Xmly-unsigned.ipa
mkdir -p Payload
cp -R "$APP" Payload/
zip -qry Xmly-unsigned.ipa Payload
echo "已生成: $(pwd)/Xmly-unsigned.ipa"