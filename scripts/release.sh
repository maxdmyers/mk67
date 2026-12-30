#!/bin/zsh
# Makes dist/MK67-<version>.zip: universal, signed with Developer ID, notarized and stapled.
# It does not publish anything.
#
# Needs a Developer ID Application certificate, and notary credentials saved once with:
#   xcrun notarytool store-credentials mk67 --apple-id <email> --team-id <team>
#
# --trial skips Apple: it signs locally, to check everything else.
set -e
cd "${0:A:h:h}"
app=dist/MK67.app
zip=dist/MK67-$(<VERSION).zip
mkdir -p dist
rm -f $zip

if [[ $1 == --trial ]]; then
    UNIVERSAL=1 APP=$app SIGN_ID=- ./build.sh
else
    id=$(security find-identity -v -p codesigning | awk '/Developer ID Application/{print $2; exit}')
    [[ -n $id ]] || { echo "No Developer ID Application certificate on this Mac."; exit 1 }
    UNIVERSAL=1 APP=$app SIGN_ID=$id SIGN_FLAGS=--timestamp ./build.sh
fi

codesign --verify --strict --deep $app
[[ $(lipo -archs $app/Contents/MacOS/MK67) == *x86_64* && $(lipo -archs $app/Contents/MacOS/MK67) == *arm64* ]] || { echo "Not universal."; exit 1 }
# Nothing personal may ship: no home folder paths, no email address in the signature.
if grep -raqE "/Users/|[A-Za-z0-9._-]+@[A-Za-z0-9-]+\.(com|net|org|me)" $app; then echo "Personal information found in the app."; exit 1; fi

ditto -c -k --keepParent $app $zip
if [[ $1 != --trial ]]; then
    xcrun notarytool submit $zip --keychain-profile mk67 --wait
    xcrun stapler staple $app
    spctl -a -vv $app
    rm $zip
    ditto -c -k --keepParent $app $zip   # again, with the ticket attached
fi
echo "Made ${zip:A}"
shasum -a 256 $zip
