#!/bin/sh
# usage: ./build.sh [version]
# Builds the x86_64 AppImage for the given upstream release (for example
# 1.2.1), or for the latest upstream release when no version is given.
set -eu

cd -- "$(dirname -- "$0")" || exit 1

docker build -t arx-libertatis-appimage-builder .

docker run --rm \
    --cap-drop=ALL \
    --security-opt=no-new-privileges \
    --user "$(id -u):$(id -g)" \
    -e HOME=/tmp \
    -e GITHUB_REPOSITORY="${GITHUB_REPOSITORY:-}" \
    -e GITHUB_TOKEN="${GITHUB_TOKEN:-}" \
    -v "$PWD":/work \
    -w /work \
    arx-libertatis-appimage-builder \
    sh /work/scripts/build-appimage.sh "$@"
