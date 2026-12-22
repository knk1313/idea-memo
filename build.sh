#!/bin/zsh
# リリースビルドして「Idea Memo.app」を作る
#   ./build.sh            リポジトリの中に「Idea Memo.app」を作る
#   ./build.sh --install  さらに /Applications に入れ替えて起動し直す
set -e
cd "$(dirname "$0")"
swift build -c release
NAME="Idea Memo"
APP="$NAME.app"
rm -rf "$APP" IdeaMemo.app
mkdir -p "$APP/Contents/MacOS"
cp .build/release/IdeaMemo "$APP/Contents/MacOS/$NAME"
# swift build はSDKの版に最低動作環境の版を書くため、ボタンやスイッチが古いmacOSの見た目になる。使ったSDKの版に直す
MIN_OS="$(vtool -show-build "$APP/Contents/MacOS/$NAME" | awk '$1 == "minos" { print $2; exit }')"
vtool -set-build-version macos "$MIN_OS" "$(xcrun --sdk macosx --show-sdk-version)" -replace -output "$APP/Contents/MacOS/$NAME" "$APP/Contents/MacOS/$NAME"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>$NAME</string>
  <key>CFBundleDisplayName</key><string>$NAME</string>
  <key>CFBundleIdentifier</key><string>dev.yuta.ideamemo</string>
  <key>CFBundleExecutable</key><string>$NAME</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
echo "built: $(pwd)/$APP"

if [[ "$1" == "--install" ]]; then
  DEST="/Applications/$APP"
  # 動いているアプリ（リポジトリの中のもの、前の名前の IdeaMemo.app も含む）を終了させてから入れ替える
  { pkill -f "$APP/Contents/MacOS/$NAME"; pkill -f "IdeaMemo.app/Contents/MacOS/IdeaMemo"; } && sleep 1 || true
  rm -rf "$DEST" /Applications/IdeaMemo.app
  ditto "$APP" "$DEST"
  open "$DEST"
  echo "installed: $DEST"
fi
