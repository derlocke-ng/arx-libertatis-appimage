# arx-libertatis-appimage

Unofficial x86_64 AppImage builds of [Arx Libertatis](https://arx-libertatis.org/), the cross-platform port of Arx Fatalis, repacked from the official upstream Linux release.

New upstream releases are detected automatically and published here as a new release, including `.zsync` files for delta updates (for example with Gear Lever).

## Disclaimer

This project is not affiliated with or endorsed by the Arx Libertatis team.
Arx Libertatis is licensed under GPLv3+ with additional terms; its license files are included in the AppImage under `usr/lib/arx-libertatis/license`.
The game data of Arx Fatalis is proprietary and is not included, you need your own copy.
This repository contains only the build scripts (MIT licensed) and unofficial repackaged builds of the official binaries.

## Install

Download `Arx-Libertatis-<version>-x86_64.AppImage` from the [releases page](../../releases/latest).

With [Gear Lever](https://github.com/mijorus/gearlever), open the AppImage and choose Unlock/Install. The embedded update information (`gh-releases-zsync`) lets it pick up new releases and download only the changed blocks. `appimageupdatetool Arx-Libertatis-*.AppImage` works as well.

To run it manually:

```sh
chmod +x Arx-Libertatis-*.AppImage
./Arx-Libertatis-*.AppImage
```

If your system has no FUSE, run `./Arx-Libertatis-*.AppImage --appimage-extract-and-run` instead.

## Game data

Arx Libertatis needs the data files of Arx Fatalis (full game or demo). The AppImage bundles the upstream `arx-install-data` script and its helpers, so you can install them from a GOG installer, a CD, or a Steam install:

```sh
./Arx-Libertatis-*.AppImage arx-install-data
```

The helper tools `arx-install-data`, `arxunpak` and `arxsavetool` are available as the first argument; any other arguments go to the game itself, for example `--list-dirs` to print where it looks for data, config and saves.

## Verification

The build verifies the upstream tarball before repacking:

- The detached GPG signature is checked against the Arx Libertatis release key, which is pinned in `keys/arx-libertatis-release.asc` (primary key fingerprint `444E 73FC C85D 4D76 8292  491A F87D 7DF7 5085 9A5E`). The build fails if the signature is missing, invalid, or made by another key.
- If GitHub publishes a SHA-256 digest for the upstream asset, it is compared against the downloaded file. Older upstream releases do not have one.

Each release also contains:

- `SHA256SUMS`: hashes of the files in the release. Check with `sha256sum -c SHA256SUMS --ignore-missing`.
- `UPSTREAM-SHA256SUMS`: the SHA-256 of the upstream tarball that was repacked.
- Signed build provenance: `gh attestation verify Arx-Libertatis-<version>-x86_64.AppImage --repo derlocke-ng/arx-libertatis-appimage`.

## How releases are made

The `release` workflow runs every six hours and on demand. It asks GitHub for the latest upstream release of `arx/ArxLibertatis`, and does nothing if a release `v<version>` already exists here. Otherwise it builds the AppImage in Docker, smoke-tests it in a clean Ubuntu container, and publishes the release with the zsync file and checksums. A specific upstream version can be built through the manual run's `version` input.

GitHub disables scheduled workflows in repositories without activity for 60 days; if that happens, re-enable the workflow in the Actions tab.

## Build it yourself

Requires Docker. Everything runs inside a container.

```sh
./build.sh          # latest upstream release
./build.sh 1.2.1    # a specific upstream release
```

Output: `dist/Arx-Libertatis-<version>-x86_64.AppImage`. Set `GITHUB_REPOSITORY=owner/repo` to embed update information and produce the `.zsync` file.

## Troubleshooting

- The game complains about missing data: see the Game data section.
- Build fails with a signature or checksum error: do not ignore it, check upstream and open an issue.

## License

The build scripts in this repository are MIT licensed (see `LICENSE`).
Arx Libertatis is licensed as described in its own license files.
