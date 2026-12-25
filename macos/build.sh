#!/bin/sh
# Builds macos/build/aimeter.app.
#   ./build.sh            build for this Mac's architecture
#   ./build.sh install    build, copy to /Applications and start it
#   ./build.sh dmg        universal build packed into build/aimeter-macos.dmg
# GO_TAGS=omp includes OMP credential discovery in the bundled CLI.
set -eu
cd "$(dirname "$0")"

mode=${1:-app}
case "$mode" in
  app | install) archs=$(uname -m) ;;
  dmg) archs="arm64 x86_64" ;;
  *) echo "usage: $0 [install|dmg]" >&2; exit 2 ;;
esac
version=$(git describe --tags --always 2>/dev/null || echo dev)
version=${version#v}
app=build/aimeter.app
helper=$app/Contents/Helpers/aimeter

rm -rf "$app" build/slices
mkdir -p "$app/Contents/MacOS" "$app/Contents/Helpers" "$app/Contents/Resources" build/slices
for arch in $archs; do
  goarch=$arch
  [ "$arch" = x86_64 ] && goarch=amd64
  swift build -c release --triple "$arch-apple-macosx14.0"
  cp "$(swift build -c release --triple "$arch-apple-macosx14.0" --show-bin-path)/AimeterBar" "build/slices/app-$arch"
  (cd .. && CGO_ENABLED=0 GOOS=darwin GOARCH=$goarch go build -tags "${GO_TAGS:-}" \
    -ldflags "-s -w -X main.version=$version" -o "macos/build/slices/cli-$arch" .)
done
lipo -create build/slices/app-* -output "$app/Contents/MacOS/AimeterBar"
lipo -create build/slices/cli-* -output "$helper"
rm -rf build/slices
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"

short=$(git describe --tags --abbrev=0 2>/dev/null || echo 0.0.0)
plutil -replace CFBundleShortVersionString -string "${short#v}" "$app/Contents/Info.plist"

# Ad-hoc signature: enough to run, but not notarized.
codesign --force --sign - "$helper"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
echo "built macos/$app ($version)"

case "$mode" in
  install)
    pkill -x AimeterBar || true
    rm -rf /Applications/aimeter.app
    cp -R "$app" /Applications/
    open /Applications/aimeter.app
    echo "installed /Applications/aimeter.app"
    ;;
  dmg)
    rm -rf build/dmg
    mkdir build/dmg
    cp -R "$app" build/dmg/
    ln -s /Applications build/dmg/Applications
    hdiutil create -quiet -ov -volname aimeter -srcfolder build/dmg -format UDZO build/aimeter-macos.dmg
    rm -rf build/dmg
    (cd build && shasum -a 256 aimeter-macos.dmg > aimeter-macos.dmg.sha256)
    echo "packed macos/build/aimeter-macos.dmg"
    ;;
esac
