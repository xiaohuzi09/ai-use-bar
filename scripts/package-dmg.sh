#!/usr/bin/env bash
# 将 Swift Package 的 AiUseBar 可执行文件打包为 .app，并生成 UDZO 格式的 DMG。
# 用法：在项目根目录执行 ./scripts/package-dmg.sh
# 可选环境变量：VERSION、BUILD、BUNDLE_ID、APP_NAME、OUTPUT_DIR

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

VERSION="${VERSION:-v$(date +"%y%m%d.%H%M")}"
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

# 生成图标（如果不存在）
ICON_PATH="${OUTPUT_DIR}/Icons/AppIcon.icns"
if [[ ! -f "$ICON_PATH" ]]; then
  echo "图标不存在，正在生成..."
  swift "${ROOT}/scripts/generate-icon.swift"
fi

STAGE="${OUTPUT_DIR}/stage"
APP="${STAGE}/${APP_NAME}.app"
rm -rf "$STAGE"
mkdir -p "${APP}/Contents/MacOS"
mkdir -p "${APP}/Contents/Resources"
cp "$BIN" "${APP}/Contents/MacOS/${APP_NAME}"
chmod +x "${APP}/Contents/MacOS/${APP_NAME}"

# 复制图标
cp "$ICON_PATH" "${APP}/Contents/Resources/AppIcon.icns"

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
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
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

# 重新签名，否则后追加的 Info.plist 会导致签名验证失败（"已损坏"）
codesign --force --deep --sign - "${APP}"

# 构建 DMG 布局：.app + Applications 快捷方式
DMG_STAGE="${OUTPUT_DIR}/dmg-stage"
rm -rf "$DMG_STAGE"
mkdir -p "$DMG_STAGE"
cp -R "$APP" "$DMG_STAGE/"
ln -s /Applications "$DMG_STAGE/Applications"

# 创建临时可读写 DMG
TMP_DMG="${OUTPUT_DIR}/${APP_NAME}-tmp.dmg"
rm -f "$TMP_DMG"
hdiutil create -volname "$APP_NAME" -srcfolder "$DMG_STAGE" -ov -format UDRW "$TMP_DMG" >/dev/null

# 挂载并设置窗口布局
MOUNT_POINT="/Volumes/${APP_NAME}"
# 确保没有残留挂载
hdiutil detach "$MOUNT_POINT" 2>/dev/null || true
hdiutil attach -nobrowse "$TMP_DMG" >/dev/null

# 等待挂载完成
for i in $(seq 1 10); do
  if [[ -d "$MOUNT_POINT" ]]; then break; fi
  sleep 0.2
done

# 用 AppleScript 设置 DMG 窗口布局（图标大小、位置等）
osascript <<APPLESCRIPT >/dev/null 2>&1
  tell application "Finder"
    tell disk "${APP_NAME}"
      open
      set current view of container window to icon view
      set toolbar visible of container window to false
      set statusbar visible of container window to false
      set bounds of container window to {100, 100, 500, 340}
      set viewOptions to icon view options of container window
      set arrangement of viewOptions to not arranged
      set icon size of viewOptions to 80
      set position of item "${APP_NAME}.app" of container window to {120, 120}
      set position of item "Applications" of container window to {300, 120}
      close
    end tell
  end tell
APPLESCRIPT

# 卸载并压缩为最终 DMG
hdiutil detach "$MOUNT_POINT" >/dev/null 2>&1 || hdiutil detach "$MOUNT_POINT" -force >/dev/null 2>&1

mkdir -p "$OUTPUT_DIR"
DMG_NAME="${APP_NAME}-${VERSION}.dmg"
DMG_PATH="${OUTPUT_DIR}/${DMG_NAME}"
rm -f "$DMG_PATH"
hdiutil convert "$TMP_DMG" -ov -format UDZO -o "$DMG_PATH" >/dev/null
rm -f "$TMP_DMG"
rm -rf "$DMG_STAGE"

echo "已生成: ${DMG_PATH}"
echo "中间产物（.app）: ${APP}"
