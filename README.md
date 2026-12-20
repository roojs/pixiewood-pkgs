# pixiewood-pkgs

This repository builds the Android libraries for the GTK stack [Pixiewood](https://github.com/sp1ritCS/gtk-android-builder) links, and publishes each one as a `.pixie` file.

The point is two pin lists.

`release.pins` is the released versions of the libraries. A git tag or a release tarball is the version on the pixie file, for example `openssl-arm-v31-3.0.8.pixie`. That version is the file name.

**Unstable** is the pre-**gtk** dependency lane (through `gdk-pixbuf` / `graphene` in `build-order.txt`): moving upstream where needed so **your gtk branch** can build — **not** gtk or gdk pixies from this repo. Package list: **`unstable.pins`** (manual **Unstable release** on GitHub Actions). Plan: [docs/plans/unstable.md](docs/plans/unstable.md).

The wrap in `packages/` is the upstream source the next build compiles. **Monitor upstreams** runs daily: wraps move forward to newer releases, and further forward when a GTK target requires a newer library. A wrap never moves down. **Stable release** (manual) rebuilds the pinned stack and updates `release.pins`. **Unstable release** (manual) updates `unstable.pins` for pre-gtk moving-head packages. The table on the project page is those published files.

Publishing either list can fail. Each list keeps the highest version that builds. A pin names a `.pixie` file that is on the release.

The published lists are at <https://roojs.github.io/pixiewood-pkgs/>. That page is the package list [pixie](https://github.com/roojs/pixie-pkg) reads. It links `release.pins` (stable) and `unstable.pins`, with stable vs unstable columns per package.

The libraries run from OpenSSL through FreeRDP 3, in `build-order.txt`.

## This repository

Wrap files live in `packages/`. Cross files live in `cross/`. NDK and API levels are in `android-distro.conf`.

```bash
scripts/install-sdk.sh
scripts/build-pixie.sh --only gtk --arch aarch64
```

GitHub Actions: **Monitor upstreams** (daily), **Stable release** and **Unstable release** (both manual). A dependency set is unpacked with `pixie-pkg fetch` from `release.pins` and/or `unstable.pins`.

## Tests

```bash
bash tests/test-pins-and-wrapper.sh
bash tests/test-index.sh
```

These cover wrap pins and the package index. They do not cross-compile GTK.

## Artificial intelligence usage

This project was developed with the assistance of artificial intelligence.

- Design overview is by the author
- Almost all of the code was written by AI
- Review of that code was light
