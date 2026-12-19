#!/bin/sh
# Runs inside a throwaway container: extracts the AppImage and checks that the
# bundled binaries resolve their libraries and start (no game data or display
# is needed for --help and --list-dirs).
set -eu

if [ "$#" -ne 2 ]; then
    printf 'usage: %s path/to/Arx-Libertatis.AppImage version\n' "$0" >&2
    exit 1
fi

work=$(mktemp -d)
cp "$1" "$work/app.AppImage"
chmod 0755 "$work/app.AppImage"
cd "$work"
./app.AppImage --appimage-extract >/dev/null

lib=squashfs-root/usr/lib/arx-libertatis/bin/amd64
for f in arx arxtool innoextract bsdtar; do
    if ldd "$lib/$f" | grep -q 'not found'; then
        printf 'unresolved libraries for %s:\n' "$f" >&2
        ldd "$lib/$f" >&2
        exit 1
    fi
done

first=$(head -n 1 squashfs-root/usr/lib/arx-libertatis/VERSION)
if [ "$first" != "Arx Libertatis $2" ]; then
    printf 'unexpected bundled version: %s\n' "$first" >&2
    exit 1
fi

./squashfs-root/AppRun --help >"$work/help.log" 2>&1 || {
    cat "$work/help.log" >&2
    exit 1
}
grep -q -- '--list-dirs' "$work/help.log"

./squashfs-root/AppRun --list-dirs >"$work/dirs.log" 2>&1 || {
    cat "$work/dirs.log" >&2
    exit 1
}
cat "$work/dirs.log"

./squashfs-root/AppRun arx-install-data --help >/dev/null

printf 'smoke test passed\n'
