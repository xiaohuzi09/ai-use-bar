#!/usr/bin/env bash
# 将 Swift Package 的 AiUseBar 可执行文件打包为 .app，并生成 UDZO 格式的 DMG。
# 用法：在项目根目录执行 ./scripts/package-dmg.sh
# 可选环境变量：VERSION、BUILD、BUNDLE_ID、APP_NAME、OUTPUT_DIR

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

VERSION="${VERSION:-1.0.0}"
BUILD="${BUILD:-1}"
BUNDLE_ID="${BUNDLE_ID:-com.xhz.AiUseBar}"
APP_NAME="${APP_NAME:-AiUseBar}"
OUTPUT_DIR="${OUTPUT_DIR:-${ROOT}/build}"

swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"
BIN="${BIN_DIR}/${APP_NAME}"
if [[ ! -x "$BIN" ]]; then
  echo "error: 未找到可执行文件: $BIN" >&2
  exit 1
fi

STAGE="${OUTPUT_DIR}/stage"
APP="${STAGE}/${APP_NAME}.app"
rm -rf "$STAGE"
mkdir -p "${APP}/Contents/MacOS"
cp "$BIN" "${APP}/Contents/MacOS/${APP_NAME}"
chmod +x "${APP}/Contents/MacOS/${APP_NAME}"

# 菜单栏应用：LSUIElement；与 Package.swift 中 macOS 13 对齐
cat > "${APP}/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh-Hans</string>
  <key>CFBundleExecutable</key>
  <string>${APP_NAME}</string>
  <key>CFBundleIdentifier</key>
  <string>${BUNDLE_ID}</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>${APP_NAME}</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>${VERSION}</string>
  <key>CFBundleVersion</key>
  <string>${BUILD}</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>LSUIElement</key>
  <true/>
</dict>
</plist>
EOF

mkdir -p "$OUTPUT_DIR"
DMG_NAME="${APP_NAME}-${VERSION}.dmg"
DMG_PATH="${OUTPUT_DIR}/${DMG_NAME}"
rm -f "$DMG_PATH"
hdiutil create -volname "$APP_NAME" -srcfolder "$APP" -ov -format UDZO "$DMG_PATH" >/dev/null

echo "已生成: ${DMG_PATH}"
echo "中间产物（.app）: ${APP}"
