# Sysroot missing libpng / freetype / fontconfig dev artifacts

**Status:** fix in tree — new `libpng` and `freetype` packages; after merge, **GitHub Actions** (Prove package or Monitor upstreams) builds them, uploads `.pixie` assets, and commits updated pin lists

## Problem

- `pixie-pkg fetch` / integrated sysroot is enough to **link** Cairo, Pango, HarfBuzz, and GdkPixbuf.
- Compiling **gdk** and **gtk** from source with `-Dwrap_mode=nofallback` still needs pkg-config and headers for dependencies those stacks declare, without falling back to Meson wraps or `subprojects/`.

## Evidence

- `release.pins` includes `cairo`, `pango`, `harfbuzz`, `pixman`, `libjpeg-turbo`, `libtiff`, etc. — not **`libpng`**, not standalone **`freetype`**, and (until the next release cut) often not **`fontconfig`**.
- Staged `.pc` files still require them, e.g. `cairo.pc` → `Requires.private: libpng, freetype2, fontconfig`; `pango.pc` / `harfbuzz.pc` → `freetype2`, `fontconfig`.
- After fetch, `lib/arm64-v8a/pkgconfig/` has no real `libpng.pc`, and typically no `freetype2.pc` / `fontconfig.pc`; no `png.h` or `libpng*.so` under the sysroot prefix.
- GTK `png_dep = dependency('libpng', 'png')` and `gdk/loaders/gdkpng.c` fail at compile with `png.h` not found. `libjpeg` / `libtiff` loaders succeed because those packages ship dev artifacts.

## Root cause

- PNG and font stacks are bundled into published libraries during package builds, but the integrated sysroot did not export matching **dev splits** (headers, libs, pkg-config) for transitive deps consumers still resolve when rebuilding gdk/gtk.

## Solution (landed)

1. **`packages/freetype/`** — WrapDB `freetype2` (2.15.0), probed as `freetype2.pc`. Built **before** `fontconfig` in `build-order.txt` so fontconfig links the packaged font engine instead of a nested subproject.
2. **`packages/libpng/`** — WrapDB `libpng` (1.6.59), probed as `libpng.pc`. Built **before** `cairo` so `drop_satisfied_wraps` / sysroot fetch satisfy `cairo.pc` and GTK `dependency('libpng')`.
3. **`fontconfig`** — Already in `build-order.txt` and `snapshot.pins`; the same CI pass can refresh its **release** pin if it was only on snapshot before.
4. **`cross/android.cross`** — Trim freetype optional deps (`png`, `bzip2`, …) for the bootstrap order; disable libpng tests.

Downstream cairo/pango/harfbuzz packages do not need recipe changes: CI rebuilds them once the sysroot tarball chain includes the new `.pc` files (`drop_satisfied_wraps` stops vendoring nested PNG/FreeType).

## Verify

- Merge, then run **Prove package** (`through: cairo` or `gtk`, `PROVE_PUBLISH` is already on in `.github/workflows/prove-package.yml`) or wait for **Monitor upstreams** to schedule a build.
- `pixie-pkg fetch` sysroot for `arm64-v8a`; confirm `lib/$abi/pkgconfig/libpng.pc`, `freetype2.pc`, and `fontconfig.pc`, plus `include/libpng16/png.h` (or equivalent).
- Meson cross setup gtk with `nofallback`, building only gdk+gtk from a checkout — configure and compile through `gdk/loaders/gdkpng.c` without subproject downloads.