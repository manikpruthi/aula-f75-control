#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="AulaF75Control"
BUNDLE_NAME="Aula F75 Control"
BUILD_DIR="${AULA_F75_BUILD_DIR:-$HOME/Library/Caches/AulaF75ControlBuild}"
APP="$BUILD_DIR/$BUNDLE_NAME.app"
MODE="${1:-debug}"

SDK="$(xcrun --show-sdk-path)"
MIN_MACOS="14.0"

if [ "$MODE" = "release" ] || [ "$MODE" = "--release" ]; then
    OPTIMIZATION=(-Osize -whole-module-optimization)
else
    OPTIMIZATION=(-Onone -g)
fi

CORE_SOURCES=()
while IFS= read -r file; do CORE_SOURCES+=("$file"); done < <(find Sources/AulaF75Core -name '*.swift' | sort)
APP_SOURCES=()
while IFS= read -r file; do APP_SOURCES+=("$file"); done < <(find Sources/AulaF75Control -name '*.swift' | sort)

mkdir -p "$BUILD_DIR"
STAGE="$(mktemp -d "$BUILD_DIR/.aula-build.XXXXXXXX")"
STAGED_APP="$STAGE/$BUNDLE_NAME.app"
BACKUP="$STAGE/previous.app"
LOCK="$BUILD_DIR/.aula-promotion"
LOCK_HELD=false

cleanup() {
    local status=$?
    trap '' HUP INT TERM
    if [ -e "$BACKUP" ] || [ -L "$BACKUP" ]; then
        if [ ! -e "$APP" ] && [ ! -L "$APP" ]; then
            mv "$BACKUP" "$APP" || true
        fi
    fi
    rm -rf "$STAGE"
    if "$LOCK_HELD"; then rmdir "$LOCK"; fi
    return "$status"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

mkdir -p "$STAGED_APP/Contents/MacOS" "$STAGED_APP/Contents/Resources"

ARCHS_RAW="${AULA_F75_ARCHS:-arm64 x86_64}"
read -r -a ARCHS <<< "$ARCHS_RAW"
if [ "${#ARCHS[@]}" -eq 0 ]; then
    echo "error: no target architectures specified" >&2
    exit 1
fi

BINARIES=()
for ARCH in "${ARCHS[@]}"; do
    MOD_DIR="$STAGE/mod-$ARCH"
    mkdir -p "$MOD_DIR"
    CORE_LIB="$MOD_DIR/libAulaF75Core.a"
    CORE_MOD="$MOD_DIR/AulaF75Core.swiftmodule"
    OUT="$STAGE/$APP_NAME-$ARCH"
    BINARIES+=("$OUT")

    echo "Compiling AulaF75Core (${#CORE_SOURCES[@]} files) for $ARCH-apple-macos$MIN_MACOS ($MODE)…"
    swiftc -swift-version 6 -sdk "$SDK" -target "$ARCH-apple-macos$MIN_MACOS" "${OPTIMIZATION[@]}" \
        -module-name AulaF75Core -emit-library -static -emit-module -emit-module-path "$CORE_MOD" \
        -parse-as-library \
        -module-cache-path "$BUILD_DIR/ModuleCache-$ARCH" \
        "${CORE_SOURCES[@]}" \
        -o "$CORE_LIB"

    echo "Compiling AulaF75Control (${#APP_SOURCES[@]} files) for $ARCH-apple-macos$MIN_MACOS ($MODE)…"
    swiftc -swift-version 6 -sdk "$SDK" -target "$ARCH-apple-macos$MIN_MACOS" "${OPTIMIZATION[@]}" \
        -module-name AulaF75Control \
        -I "$MOD_DIR" \
        -module-cache-path "$BUILD_DIR/ModuleCache-$ARCH" \
        "${APP_SOURCES[@]}" "$CORE_LIB" \
        -framework AppKit -framework IOKit -framework CoreFoundation -framework QuartzCore \
        -o "$OUT"
done

EXECUTABLE="$STAGED_APP/Contents/MacOS/$APP_NAME"
if [ "${#BINARIES[@]}" -eq 1 ]; then
    cp "${BINARIES[0]}" "$EXECUTABLE"
else
    lipo -create "${BINARIES[@]}" -output "$EXECUTABLE"
fi

test -x "$EXECUTABLE"
if [ "$MODE" = "release" ] || [ "$MODE" = "--release" ]; then
    strip -x "$EXECUTABLE"
fi
cp Resources/Info.plist "$STAGED_APP/Contents/Info.plist"
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$STAGED_APP/Contents/Resources/AppIcon.icns"
fi
printf 'APPL????' > "$STAGED_APP/Contents/PkgInfo"

BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' Resources/Info.plist)"
codesign --force --sign - --requirements "=designated => identifier \"$BUNDLE_ID\"" "$STAGED_APP"
codesign --verify --strict "$STAGED_APP"
lipo -info "$EXECUTABLE"

touch "$BUILD_DIR/.metadata_never_index"
if ! mkdir "$LOCK" 2>/dev/null; then
    printf 'Could not acquire build promotion lock at %s\n' "$LOCK" >&2
    exit 1
fi
LOCK_HELD=true
if [ -e "$APP" ] || [ -L "$APP" ]; then mv "$APP" "$BACKUP"; fi
mv "$STAGED_APP" "$APP"
echo "Built $APP"
