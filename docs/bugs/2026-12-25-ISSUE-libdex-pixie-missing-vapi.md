# The published libdex Pixie has no Vala VAPI

**Status:** vendored VAPI in tree; publish and `release.pins` still pending

## User decisions required

None.

## User reported

- 🔷 The Argus `v0.1.163` Android release failed because the Pixie sysroot has no `libdex-1.vapi`.
- 🔷 Pixie packages need updating at source. Argus must not vendor that VAPI.

## Success scenario

- The published `libdex` Pixie for `arm64-v8a` contains `share/vala/vapi/libdex-1.vapi`.
- After `pixie-pkg fetch`, the sysroot has that file next to `libdex-1.pc` and `libdex-1.so`.
- A Vala Android build can pass `--pkg libdex-1` against the Pixie sysroot.
- `release.pins` names the rebuilt `libdex` Pixie.

## Current behavior

- What you said
  - Argus Android needs `libdex` from Pixie.
  - The last Argus release failed on all builds.
  - The Pixie gap belongs in this repo.
- Observable product outcome
  - Argus CI downloaded `https://github.com/roojs/pixiewood-pkgs/releases/download/1.261224/libdex-arm-v31-1.2.1.pixie`.
  - Fetch then stopped: `Pixie sysroot is missing libdex-1.vapi`.
  - The unpacked sysroot has `libdex-1.pc`, `libdex-1.so`, and `include/libdex-1`.
  - `share/vala/vapi/` in that sysroot has `gee-0.8.vapi`, `libadwaita-1.vapi`, `ocrpc.vapi`, and `ocsqlite.vapi`.
  - It has no `libdex-1.vapi`.

## Codebase observed behavior

- [`cross/extra.cross`](../../cross/extra.cross) builds libdex with VAPI and introspection off.

```
[libdex:project options]
docs = false
examples = false
vapi = false
introspection = 'disabled'
```

- [`packages/libdex/libdex.wrap`](../../packages/libdex/libdex.wrap) pins libdex `1.2.1`.
- libdex `meson_options.txt` generates VAPI only when `vapi` is true, and that option requires vapigen.
- [`scripts/build-pixie.sh`](../../scripts/build-pixie.sh) runs [`scripts/vapi-stage.sh`](../../scripts/vapi-stage.sh) after `meson install`.
- `vapi-stage.sh` copies vendored `packages/libdex/vapi/libdex-1.vapi` and `libdex-1.deps` into the libdex dest tree, then fails the pack if `libdex-1.vapi` is missing.
- [`tests/test-library-options.sh`](../../tests/test-library-options.sh) requires `[libdex:project options]` `vapi = false`.
- [`tests/test-vapi-stage.sh`](../../tests/test-vapi-stage.sh) checks that the libdex stage writes those files and that `pack-fragment` keeps `share/vala/vapi/libdex-1.vapi`.
- A local `scripts/build-pixie.sh --only libdex --arch aarch64` pack now contains `share/vala/vapi/libdex-1.vapi`. Host `valac --pkg libdex-1` accepts that VAPI.
- [`docs/bugs/2026-11-27-libadwaita-vapi-vendored.md`](2026-11-27-libadwaita-vapi-vendored.md) is the same gap for libadwaita. That package vendors `packages/libadwaita/vapi/libadwaita-1.vapi`, and `vapi-stage.sh` copies it into the pixie.
- Host libdex `0.10.0` ships an older `/usr/share/vala/vapi/libdex-1.vapi`. The vendored files come from libdex `1.2.1` (`gio-2.0` and `gio-unix-2.0` in `libdex-1.deps`). Refresh them when `libdex.wrap` moves.

## Debugging

### Current debug output

- Argus Android job, Release `v0.1.163`, 2026-12-24T16:19:15Z

```
Downloading https://github.com/roojs/pixiewood-pkgs/releases/download/1.261224/libdex-arm-v31-1.2.1.pixie
…
Pixie sysroot is missing libdex-1.vapi (/home/runner/work/argusrm/argusrm/argusrm/.pixiewood/pixie/share/vala/vapi/libdex-1.vapi).
Republish the libdex pixie with share/vala/vapi and bump release.pins.
```

- Local rebuilt `out/libdex-arm64-v8a.tar.xz` listing, filtered for VAPI or `share/`

```
./lib/arm64-v8a/pkgconfig/libdex-1.pc
./lib/arm64-v8a/libdex-1.so
./include/libdex-1/
./share/vala/vapi/libdex-1.deps
./share/vala/vapi/libdex-1.vapi
```

### Debug code added (remove when complete)

None.

## Proposed fix

### Phase 1 — Put `libdex-1.vapi` in the libdex Pixie

**Why:** The Android Vala compile needs the VAPI. Meson does not install it while `vapi = false` and introspection is disabled. `vapi-stage.sh` fills that gap from the vendored 1.2.1 files.

**Where:** Same shape as libadwaita. Vendor `libdex-1.vapi` into the libdex dest tree, require it in `vapi-stage.sh`, then rebuild and publish the Pixie.

**Depends on:** none.

- Keep Android introspection disabled unless a host GIR scan is proven on CI.
- Stage `share/vala/vapi/libdex-1.vapi` into the libdex Pixie.
- Fail the libdex pack if that file is missing.
- Publish a new `libdex` Pixie and update `release.pins`.

Phase 1 source work is in tree. The published Pixie and `release.pins` still need a Stable release of `libdex`.

## LLM

- ℹ️ Raised from Argus on 2026-12-25 after `v0.1.163` Android CI failed.
- ℹ️ Argus `meson.build` refuses configure when the Pixie sysroot has no `libdex-1.vapi`.
- ℹ️ Argus `packaging/android/fetch-pixie-deps.sh` and `check-pixie-only.sh` make the same check.
- ℹ️ `release.pins` `1.261224` already lists `libdex` `1.2.1` and `libucontext` `1.5.2`. The library itself unpacked. The VAPI did not.
- ℹ️ libdex VAPI generation wants vapigen. The earlier libadwaita CI attempt to run host `g-ir-scanner` against the Android install failed.
- 🚫 Do not ask Argus to vendor `libdex-1.vapi`.
- Paths
  - `cross/extra.cross`
  - `packages/libdex/libdex.wrap`
  - `packages/libdex/vapi/libdex-1.vapi`
  - `packages/libdex/vapi/libdex-1.deps`
  - `scripts/vapi-stage.sh`
  - `scripts/build-pixie.sh`
  - `tests/test-library-options.sh`
  - `tests/test-vapi-stage.sh`
  - `docs/bugs/2026-11-27-libadwaita-vapi-vendored.md`
