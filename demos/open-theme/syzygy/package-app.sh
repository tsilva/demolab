#!/bin/sh
set -eu
cd "$(dirname "$0")"

if [ ! -x Syzygy ]; then
    printf '%s\n' 'Build Syzygy with sh build before packaging.' >&2
    exit 1
fi

stage=$(mktemp -d "${TMPDIR:-/tmp}/syzygy-app.XXXXXX")
trap 'rm -rf "$stage"' EXIT
trap 'exit 1' HUP INT TERM

app="$stage/Syzygy.app"
mkdir -p "$app/Contents/MacOS"
install -m 755 Syzygy "$app/Contents/MacOS/Syzygy"
install -m 644 app-info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ditto -c -k --norsrc --keepParent "$app" "$stage/syzygy.app.zip"
mv "$stage/syzygy.app.zip" syzygy.app.zip
