#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="${0:A:h}"
BUILD_DIR="$SCRIPT_DIR/build"
OUTPUT_DIR="${1:-$SCRIPT_DIR/dist}"
SDK="$(xcrun --sdk macosx --show-sdk-path)"
ARCHS="${ARCHS:-arm64 x86_64}"
VERSION="1.0.2"
TEMP_ROOT="$(mktemp -d /private/tmp/MousePilot-build.XXXXXX)"
APP="$TEMP_ROOT/MousePilot.app"
CONTENTS="$APP/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES_DIR="$CONTENTS/Resources"
SOURCE_STAGE="$TEMP_ROOT/MousePilot-Source-$VERSION"

cleanup() {
    rm -rf "$TEMP_ROOT"
}
trap cleanup EXIT

mkdir -p "$BUILD_DIR/ModuleCache" "$OUTPUT_DIR" "$MACOS_DIR" "$RESOURCES_DIR"
cp "$SCRIPT_DIR/Assets/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"

ARCH_FLAGS=()
for arch in ${(z)ARCHS}; do
    ARCH_FLAGS+=("-arch" "$arch")
done

cp "$SCRIPT_DIR/Info.plist" "$CONTENTS/Info.plist"
/usr/bin/clang \
    -O2 \
    -Wall \
    -Wextra \
    -fobjc-arc \
    -fmodules \
    -fmodules-cache-path="$BUILD_DIR/ModuleCache" \
    "${ARCH_FLAGS[@]}" \
    -mmacosx-version-min=13.0 \
    -isysroot "$SDK" \
    -framework Cocoa \
    -framework ApplicationServices \
    -framework Carbon \
    -F/System/Library/PrivateFrameworks \
    -framework SkyLight \
    "$SCRIPT_DIR/Sources/main.m" \
    -o "$MACOS_DIR/MousePilot"
chmod +x "$MACOS_DIR/MousePilot"

xattr -cr "$APP"
codesign --force --deep --sign - --identifier local.codex.mousepilot \
    --requirements '=designated => identifier "local.codex.mousepilot"' "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"
codesign -d -r- "$APP" 2>&1 | grep -F 'designated => identifier "local.codex.mousepilot"'
"$MACOS_DIR/MousePilot" --self-test
"$MACOS_DIR/MousePilot" --diagnostics

rm -f "$OUTPUT_DIR/MousePilot-$VERSION.zip" "$OUTPUT_DIR/MousePilot-Source-$VERSION.zip"
ditto -c -k --keepParent --norsrc "$APP" "$OUTPUT_DIR/MousePilot-$VERSION.zip"

mkdir -p "$SOURCE_STAGE/Sources" "$SOURCE_STAGE/Assets" "$SOURCE_STAGE/.github/workflows"
cp "$SCRIPT_DIR/Sources/main.m" "$SOURCE_STAGE/Sources/main.m"
cp "$SCRIPT_DIR/Assets/MousePilot-App-Icon.png" "$SOURCE_STAGE/Assets/MousePilot-App-Icon.png"
cp "$SCRIPT_DIR/Assets/AppIcon.icns" "$SOURCE_STAGE/Assets/AppIcon.icns"
cp "$SCRIPT_DIR/Info.plist" "$SCRIPT_DIR/build.sh" "$SCRIPT_DIR/README.md" "$SCRIPT_DIR/ICON-PROMPT.md" "$SCRIPT_DIR/LICENSE" "$SCRIPT_DIR/CHANGELOG.md" "$SCRIPT_DIR/CONTRIBUTING.md" "$SCRIPT_DIR/SECURITY.md" "$SCRIPT_DIR/.gitignore" "$SOURCE_STAGE/"
cp "$SCRIPT_DIR/.github/workflows/build.yml" "$SOURCE_STAGE/.github/workflows/build.yml"
ditto -c -k --keepParent --norsrc "$SOURCE_STAGE" "$OUTPUT_DIR/MousePilot-Source-$VERSION.zip"

unzip -t "$OUTPUT_DIR/MousePilot-$VERSION.zip" >/dev/null
unzip -t "$OUTPUT_DIR/MousePilot-Source-$VERSION.zip" >/dev/null
echo "Built $OUTPUT_DIR/MousePilot-$VERSION.zip"
echo "Built $OUTPUT_DIR/MousePilot-Source-$VERSION.zip"
