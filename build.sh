#!/bin/zsh
# Builds and signs MK67.app for this Mac. scripts/release.sh uses it to make the public download.
# A stable signature keeps the Input Monitoring grant across rebuilds.
set -e
cd "${0:A:h}"
app=${APP:-MK67.app}
version=$(<VERSION)
args=(-c release)
[[ -n $UNIVERSAL ]] && args+=(--arch arm64 --arch x86_64)

swift build $args
bin=$(swift build $args --show-bin-path)
rm -rf $app
mkdir -p $app/Contents/MacOS $app/Contents/Resources
cp $bin/MK67 $app/Contents/MacOS/
cp Resources/MK67.icns $app/Contents/Resources/
strip -S -x $app/Contents/MacOS/MK67 2>/dev/null  # also removes local folder paths
cat > $app/Contents/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>io.github.maxdmyers.mk67</string>
<key>CFBundleName</key><string>MK67</string>
<key>CFBundleExecutable</key><string>MK67</string>
<key>CFBundleIconFile</key><string>MK67</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$version</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
ids=$(security find-identity -v -p codesigning)
id=${SIGN_ID:-$(awk '/Developer ID Application/{print $2; exit}' <<< $ids)}
id=${id:-$(awk '/Apple Development/{print $2; exit}' <<< $ids)}
codesign --force --options runtime ${=SIGN_FLAGS} -s "${id:--}" $app
echo "Built ${app:A}"
