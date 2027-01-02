#!/bin/sh
set -eu
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
SRC=$(cd "$HERE/../../tweak/Sources" && pwd)
OUT=$(mktemp -d "${TMPDIR:-/tmp}/retrine-discover.XXXXXX")
device=
trap 'if [ -n "$device" ]; then python3 "$HERE/../sim-pool.py" release "$device"; fi; rm -rf "$OUT"' EXIT
APP="$OUT/Discover.app"
compile=${2:-}
if [ "$1" = host ]; then
    SDK=$(xcrun --sdk macosx --show-sdk-path)
    target=macabi
    contents="$APP/Contents"
    binary=Contents/MacOS/Discover
    set -- -iframework "$SDK/System/iOSSupport/System/Library/Frameworks" "$HERE/../catalyst-start.c"
else
    SDK=$(xcrun --sdk iphonesimulator --show-sdk-path)
    target=simulator
    contents="$APP"
    binary=Discover
    set -- "$SRC/Redesigned/Discover/DiscoverPage.m" "$SRC/Redesigned/Discover/DiscoverCard.m" \
        "$SRC/Redesigned/Discover/DiscoverLine.m" "$SRC/Redesigned/Explore/ExploreFeed.m" \
        "$SRC/Shared/AdBlock/Protobuf.m" "$SRC/Shared/VitrineDJ/SGDJSets.m" "$SRC/Shared/Lyrics/KaraokeTiming.m" \
        -Wl,-dead_strip "$HERE/swipe.m"
fi
mkdir -p "$(dirname "$APP/$binary")"
xcrun clang -target "$(uname -m)-apple-ios17.0-$target" -isysroot "$SDK" -fobjc-arc -I"$SRC" "$@" \
    "$HERE/check.m" "$SRC/Redesigned/Discover/DiscoverFeed.m" "$SRC/Redesigned/Navbar/NavbarLayout.m" \
    "$SRC/Shared/Navigation/StockNavbar.m" "$SRC/Core/SGPrefs.m" -framework Foundation -framework UIKit \
    -framework AVFoundation -framework CoreMedia -framework CoreGraphics -framework QuartzCore -o "$APP/$binary"
if [ "$compile" = --compile-only ]; then exit 0; fi
cat > "$contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Discover</string>
<key>CFBundleIdentifier</key><string>app.retrine.test.discover</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>UILaunchScreen</key><dict/>
</dict></plist>
PLIST
if [ "$target" = simulator ]; then
    plutil -insert UIApplicationSceneManifest -json '{"UISceneConfigurations":{"UIWindowSceneSessionRoleApplication":[{"UISceneDelegateClassName":"DiscoverScene"}]}}' "$contents/Info.plist"
fi
codesign -f -s - "$APP" >/dev/null
if [ "$target" = macabi ]; then
    export CFFIXED_USER_HOME="$OUT"
    sh "$HERE/../launch-catalyst.sh" "$APP" 'discover: ok'
    exit 0
fi
device=$(python3 "$HERE/../sim-pool.py" create "RetrineDiscover-$$" com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro)
xcrun simctl install "$device" "$APP"
python3 -B "$HERE/../sim-launch.py" "$device" app.retrine.test.discover
