#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

VERSION="$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)"
case "$VERSION" in
    ''|*[!0-9.]*)
        printf 'Invalid CFBundleShortVersionString: %s\n' "$VERSION" >&2
        exit 1
        ;;
esac

APP_NAME="AulaF75Control"
BUNDLE_NAME="Aula F75 Control"
BUILD_DIR="${AULA_F75_BUILD_DIR:-$HOME/Library/Caches/AulaF75ControlBuild}"
RELEASE_DIR="release"
IMAGE_NAME="$APP_NAME-$VERSION.dmg"

mkdir -p "$BUILD_DIR" "$RELEASE_DIR"
STAGE="$(mktemp -d "$RELEASE_DIR/.aula-package.XXXXXXXX")"
PACKAGE_BUILD=""
cleanup() {
    rm -rf "$STAGE"
    if [ -n "$PACKAGE_BUILD" ]; then rm -rf "$PACKAGE_BUILD"; fi
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

PACKAGE_BUILD="$(mktemp -d "$BUILD_DIR/.aula-package.XXXXXXXX")"
AULA_F75_BUILD_DIR="$PACKAGE_BUILD" ./build.sh release

PAYLOAD="$STAGE/payload"
mkdir "$PAYLOAD"
ditto "$PACKAGE_BUILD/$BUNDLE_NAME.app" "$PAYLOAD/$BUNDLE_NAME.app"
ln -s /Applications "$PAYLOAD/Applications"

IMAGE="$STAGE/$IMAGE_NAME"
DESTINATION="$RELEASE_DIR/$IMAGE_NAME"
hdiutil create -srcfolder "$PAYLOAD" -format UDZO -volname "$BUNDLE_NAME" "$IMAGE" >/dev/null
test -s "$IMAGE"
hdiutil verify "$IMAGE" >/dev/null

if [ -d "$DESTINATION" ]; then
    printf 'Image destination is a directory: %s\n' "$DESTINATION" >&2
    exit 1
fi
touch "$RELEASE_DIR/.metadata_never_index"
mv -f "$IMAGE" "$DESTINATION"
echo "Packaged $DESTINATION"
