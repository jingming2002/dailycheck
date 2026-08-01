#!/bin/bash
set -e
cd "$(dirname "$0")"

APP=DailyCheckIn.app
echo "编译中..."
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"

swiftc -O -o "$APP/Contents/MacOS/DailyCheckIn" Sources/*.swift \
  -target arm64-apple-macosx15.0

cp Info.plist "$APP/Contents/Info.plist"

# 临时签名，避免 Gatekeeper 拦截
codesign --force --sign - "$APP" 2>/dev/null || true

echo "完成: $(pwd)/$APP"
