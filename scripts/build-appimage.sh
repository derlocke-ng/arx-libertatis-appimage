#!/bin/sh
# Runs inside the builder container. Downloads an upstream Arx Libertatis
# Linux release, verifies it, and repacks it into an AppImage.
set -eu

if [ "$#" -gt 1 ]; then
    printf 'usage: %s [version]\n' "$0" >&2
    exit 1
fi

upstream=arx/ArxLibertatis
# Primary key fingerprint of the Arx Libertatis release signing key
# (keys/arx-libertatis-release.asc).
key_fpr=444E73FCC85D4D768292491AF87D7DF750859A5E
arch=x86_64

shellcheck /work/AppRun /work/build.sh /work/scripts/*.sh

api() {
    if [ -n "${GITHUB_TOKEN:-}" ]; then
        curl -fsSL --proto '=https' --tlsv1.2 --retry 3 --retry-delay 5 \
            -H "Authorization: Bearer $GITHUB_TOKEN" \
            "https://api.github.com/repos/$upstream/$1"
    else
        curl -fsSL --proto '=https' --tlsv1.2 --retry 3 --retry-delay 5 \
            "https://api.github.com/repos/$upstream/$1"
    fi
}

if [ "$#" -eq 1 ]; then
    version=$1
else
    version=$(api releases/latest | jq -r .tag_name)
fi
case $version in
    ''|null|*[!0-9.]*|.*|*.)
        printf 'unexpected upstream version: %s\n' "$version" >&2
        exit 1
        ;;
esac

work=/work/build/$arch
appdir=$work/AppDir
rm -rf "$work"
mkdir -p "$appdir/usr/lib" "$work/gnupg" /work/dist
chmod 0700 "$work/gnupg"

name=arx-libertatis-$version-linux.tar.xz
base=https://github.com/$upstream/releases/download/$version
for f in "$name" "$name.sig"; do
    curl -fL --proto '=https' --tlsv1.2 --retry 3 --retry-delay 5 \
        -o "$work/$f" "$base/$f"
done

# Verify the detached GPG signature against the pinned release key.
export GNUPGHOME=$work/gnupg
imported=$(gpg --batch --with-colons --show-keys /work/keys/arx-libertatis-release.asc |
    sed -n 's/^fpr:::::::::\([0-9A-F]*\):$/\1/p' | head -n 1)
if [ "$imported" != "$key_fpr" ]; then
    printf 'pinned key file has unexpected fingerprint: %s\n' "$imported" >&2
    exit 1
fi
gpg --batch --quiet --import /work/keys/arx-libertatis-release.asc
status=$(gpg --batch --status-fd 1 --verify "$work/$name.sig" "$work/$name" 2>/dev/null) || {
    printf 'GPG signature verification failed for %s\n' "$name" >&2
    exit 1
}
signer=$(printf '%s\n' "$status" | sed -n 's/^\[GNUPG:\] VALIDSIG .* \([0-9A-F]\{40\}\)$/\1/p' | head -n 1)
if [ "$signer" != "$key_fpr" ]; then
    printf 'tarball signed by unexpected key: %s\n' "${signer:-none}" >&2
    exit 1
fi
printf 'GPG signature OK (%s)\n' "$key_fpr"

# GitHub exposes a SHA-256 digest for newer release assets; compare when present.
sum=$(sha256sum "$work/$name")
sum=${sum%% *}
expected=$(api "releases/tags/$version" |
    jq -r --arg n "$name" '.assets[] | select(.name == $n) | .digest // empty')
if [ -n "$expected" ]; then
    if [ "$expected" != "sha256:$sum" ]; then
        printf 'SHA-256 mismatch for %s: github=%s computed=sha256:%s\n' "$name" "$expected" "$sum" >&2
        exit 1
    fi
    printf 'SHA-256 matches the GitHub asset digest\n'
else
    printf 'GitHub provides no asset digest for %s, relying on the GPG signature\n' "$name"
fi
printf '%s  %s\n' "$sum" "$name" > "/work/dist/UPSTREAM-SHA256SUMS"

root=$appdir/usr/lib/arx-libertatis
mkdir -p "$root"
tar --no-same-owner --no-same-permissions --strip-components=1 \
    -xJf "$work/$name" -C "$root"

if [ "$(head -n 1 "$root/VERSION")" != "Arx Libertatis $version" ]; then
    printf 'VERSION file does not match %s\n' "$version" >&2
    exit 1
fi

# Keep the amd64 game and its tools; drop what an x86_64 AppImage cannot use.
rm -rf "${root:?}/bin/i686" "${root:?}/plugins" "${root:?}/arx-portable" \
    "${root:?}/bin/amd64/arxcrashreporter"
rm -f "${root:?}/arx-libertatis.desktop"

bin=$root/bin/amd64/arx
if [ ! -x "$bin" ]; then
    printf 'arx binary missing or not executable\n' >&2
    exit 1
fi
case $(file -b "$bin") in
    *x86-64*) ;;
    *)
        printf 'ELF arch mismatch: expected x86-64\n' >&2
        exit 1
        ;;
esac

cat > "$appdir/arx-libertatis.desktop" <<EOF
[Desktop Entry]
Name=Arx Libertatis
GenericName=First-Person Role-Playing Game
Comment=Cross-platform port of Arx Fatalis, a first-person role-playing game
Exec=arx
Icon=arx-libertatis
Terminal=false
Type=Application
Categories=Game;RolePlaying;
Keywords=Fatalis;
X-AppImage-Version=$version
EOF
desktop-file-validate "$appdir/arx-libertatis.desktop"

cp "$root/arx-libertatis.png" "$appdir/arx-libertatis.png"
cp "$root/arx-libertatis.png" "$appdir/.DirIcon"

install -m 0755 /work/AppRun "$appdir/AppRun"

out=/work/dist/Arx-Libertatis-$version-$arch.AppImage
rm -f "$out" "$out.zsync"
set -- --runtime-file "/opt/runtime-$arch" "$appdir" "$out"
if [ -n "${GITHUB_REPOSITORY:-}" ]; then
    owner=${GITHUB_REPOSITORY%%/*}
    repo=${GITHUB_REPOSITORY#*/}
    set -- -u "gh-releases-zsync|$owner|$repo|latest|Arx-Libertatis-*-$arch.AppImage.zsync" "$@"
fi
(cd /work/dist && ARCH=$arch /opt/appimagetool/AppRun "$@")

offset=$(wc -c < "/opt/runtime-$arch")
listing=$(unsquashfs -offset "$offset" -l "$out")
printf '%s\n' "$listing" | grep -q 'usr/lib/arx-libertatis/bin/amd64/arx$'
printf '%s\n' "$listing" | grep -q 'squashfs-root/AppRun$'
printf '%s\n' "$listing" | grep -q '/\.DirIcon$'

if [ -n "${GITHUB_REPOSITORY:-}" ] && [ ! -f "$out.zsync" ]; then
    printf 'expected %s.zsync but appimagetool did not produce it\n' "$out" >&2
    exit 1
fi

printf 'built %s\n' "$out"
