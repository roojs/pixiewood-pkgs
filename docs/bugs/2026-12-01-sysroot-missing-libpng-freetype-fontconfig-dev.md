# Sysroot missing libpng / freetype / fontconfig dev artifacts

**Status:** open — blocks Pixie-only gdk+gtk rebuilds (e.g. Knowles `android-ime` with `rebuild=gdk` + `rebuild=gtk`)

## Problem

- `pixie-pkg fetch` / integrated sysroot is enough to **link** Cairo, Pango, HarfBuzz, and GdkPixbuf.
- Compiling **gdk** and **gtk** from source with `-Dwrap_mode=nofallback` still needs pkg-config and headers for dependencies those stacks declare, without falling back to Meson wraps or `subprojects/`.

## Evidence

- `release.pins` includes `cairo`, `pango`, `harfbuzz`, `pixman`, `libjpeg-turbo`, `libtiff`, etc. — not **`libpng`**, not standalone **`freetype`**, not **`fontconfig`**.
- Staged `.pc` files still require them, e.g. `cairo.pc` → `Requires.private: libpng, freetype2, fontconfig`; `pango.pc` / `harfbuzz.pc` → `freetype2`, `fontconfig`.
- After fetch, `lib/arm64-v8a/pkgconfig/` has no real `libpng.pc`, and typically no `freetype2.pc` / `fontconfig.pc`; no `png.h` or `libpng*.so` under the sysroot prefix.
- GTK `png_dep = dependency('libpng', 'png')` and `gdk/loaders/gdkpng.c` fail at compile with `png.h` not found. `libjpeg` / `libtiff` loaders succeed because those packages ship dev artifacts.

## Root cause

- PNG and font stacks are bundled into published libraries, but the integrated sysroot does not export matching **dev splits** (headers, libs, pkg-config) for transitive deps consumers still resolve when rebuilding gdk/gtk.

## Proposed fix

- Add **`libpng`** to the package set and `release.pins` / `snapshot.pins` pipeline (`png.h`, `libpng16` or equivalent, `libpng.pc` for each published ABI).
- Stage **`freetype2`** and **`fontconfig`** the same way, or adjust generated `.pc` files only if those requirements are genuinely satisfied without separate prefixes (must remain correct for link flags).
- Cut a numbered release and republish pins.

## Verify

- `pixie-pkg fetch` sysroot for `arm64-v8a`; Meson cross setup gtk with `nofallback`, building only gdk+gtk from a checkout — configure and compile through `gdk/loaders/gdkpng.c` without subproject downloads.