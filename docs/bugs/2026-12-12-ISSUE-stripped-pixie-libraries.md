# Published Pixie libraries are stripped, so Play cannot symbolicate them

**Status:** ⏳

## User decisions required

None. pixie-pkg does not get its own bug. Packing and install already carry whatever is in the tree. The missing symbols are removed here, before that tree is packed.

## User reported

- 🔷 Play symbolication needs debug symbols for every library an app links.
- 🔷 Those libraries come from the Pixie packages, so the packages have to carry the symbols.
- 🔷 The packages we have now do not.
- 🔷 This is a Pixie package bug, not an application bug.

## Success scenario

- A `.pixie` that installs `lib/<abi>/*.so` also contains the debug info for that library.
- An app can give Play a native-symbol zip made from those files.
- The runtime library in the app can stay stripped.

## Current behavior

- What you said
  - Argus turned its Play symbol upload off because the libraries in the packages are stripped.
- Observable product outcome
  - Of the 50 `lib/arm64-v8a/*.so` files in the Argus `0.1.146` bundle, 48 have `.dynsym` only.
  - `libgtk-4.so` still has debug sections. The other Pixie libraries, including GLib, libadwaita, and FreeRDP, do not.

## Codebase observed behavior

- [`scripts/build-pixie.sh`](../../scripts/build-pixie.sh) configures the library with `meson setup --buildtype release --strip`.
- After install, `strip_debug_info` runs `llvm-strip --strip-debug` on every ELF in the package tree, and that tree is what gets packed.

```bash
meson setup \
  "${meson_args[@]}" \
  --buildtype release \
  --strip \
  "$builddir" \
  "$WORK"
```

```bash
strip_debug_info "$destdir"
```

- [`docs/pixie-file.md`](https://github.com/roojs/pixie-pkg/blob/master/docs/pixie-file.md) in pixie-pkg describes headers, libraries, and pkg-config files. It does not describe a debug-symbol file.
- `pixie-tree.sh pack-fragment`, in this repo and in pixie-pkg, runs `tar -C "$destdir" -cJf`. It archives the dest tree. It does not strip.
- `pixie-pkg` install extracts that archive with `tar -xJf`. Extra files unpack with the rest.
- pixie-pkg `scripts/stage-runtime.sh` copies all of `lib/<abi>` into the app root. A debug file left next to the runtime `.so` would be staged with it.
- FreeRDP strips in [`packages/freerdp/packagefiles/freerdp/android-cmake.sh`](../../packages/freerdp/packagefiles/freerdp/android-cmake.sh) (`cmake --install --strip`, then `llvm-strip --strip-debug`, then `--strip-unneeded`) before that tree reaches the common strip. That script is in this repo.

## Debugging

### Current debug output

The previous release build compiled with `-O3` and no `-g`. `--buildtype release` also drops a later `-Ddebug=true`, so the setup now passes `-Dbuildtype=release -Ddebug=true`. That compile line is `-O3 -g`.

`libucontext`, `openssl`, and `libpng` were rebuilt for `arm64-v8a`. Each tarball now contains `debug/lib/arm64-v8a/*.so` with `.debug_info` and `.debug_line`. The runtime copies under `lib/arm64-v8a/` are stripped, and their Build IDs match the debug copies. OpenSSL's runtime `libssl.so` and `libcrypto.so` are the same sizes as the copies already in `out/sysroot-arm64`.

### Debug code added (remove when complete)

None.

## Proposed fix

### Phase 1 — Keep debug info in the published package

**Why:** `--strip` and `llvm-strip --strip-debug` run before `pixie-tree.sh pack-fragment`. The archive never sees the debug info. The packer would already include a debug directory if the build left one in the dest tree.

**Where:** [`scripts/build-pixie.sh`](../../scripts/build-pixie.sh), and the FreeRDP strip in [`android-cmake.sh`](../../packages/freerdp/packagefiles/freerdp/android-cmake.sh). After the files exist, pixie-pkg `docs/pixie-file.md` gets one sentence naming the path. No packer change.

**Depends on:** none.

- Build the runtime `.so` with its debug info, then copy it to `debug/lib/<abi>/<same-name>.so`.
- Strip the copy under `lib/<abi>/`.
- Leave packing as it is. `debug/` is inside the dest tree, and `stage-runtime.sh` does not copy it into the app.
- Play's native-symbols zip is that `debug/` directory. The names inside are `lib/<abi>/*.so`.

## LLM

- ℹ️ Raised from Argus on 2026-12-12. Argus `v0.1.146` Play draft failed with `Validation of uploaded file failed` after it uploaded a zip of the whole `jniLibs` tree, including `.pc`, `.cmake`, `.a`, and `.h` files. The libraries inside that zip were already stripped, apart from `libgtk-4.so` and Argus's own `libargus-controller.so`.
- ℹ️ Argus no longer uploads native debug symbols. It will not grow symbols for these libraries locally.
