#!/usr/bin/env bash
set -euo pipefail

APP_NAME="BloodBrowserIOS"
SCHEME="BloodBrowserIOS"
DIST_DIR="dist"

if command -v xcodegen >/dev/null 2>&1; then
    echo "==> 生成 Xcode 工程..."
    xcodegen generate
else
    echo "错误：请先安装 xcodegen (brew install xcodegen)"
    exit 1
fi

rm -rf "${DIST_DIR}"
mkdir -p "${DIST_DIR}/Payload"

echo "==> 编译 iOS 真机 (arm64, 未签名)..."
xcodebuild \
    -project "${APP_NAME}.xcodeproj" \
    -scheme "${SCHEME}" \
    -configuration Release \
    -sdk iphoneos \
    -derivedDataPath "${DIST_DIR}/DerivedData" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGN_IDENTITY="" \
    clean build

cp -R "${DIST_DIR}/DerivedData/Build/Products/Release-iphoneos/${APP_NAME}.app" "${DIST_DIR}/Payload/"
cd "${DIST_DIR}"
zip -r "Hydrogen-iOS-v2.5.ipa" Payload
echo "✅ 打包完成：${DIST_DIR}/Hydrogen-iOS-v2.5.ipa"
