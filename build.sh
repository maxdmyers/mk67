#!/bin/zsh
# Builds and signs MK67.app. A stable signature keeps the Input Monitoring grant across rebuilds.
set -e
cd "${0:A:h}"
swift build -c release
app=MK67.app
rm -rf $app
mkdir -p $app/Contents/MacOS
cp .build/release/MK67 $app/Contents/MacOS/
cat > $app/Contents/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.mk67</string>
<key>CFBundleName</key><string>MK67</string>
<key>CFBundleExecutable</key><string>MK67</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
id=$(security find-identity -v -p codesigning | awk '/Apple Development/{print $2; exit}')
codesign --force --options runtime -s "${id:--}" $app
echo "Built $PWD/$app"
