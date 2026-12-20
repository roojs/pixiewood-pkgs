#!/usr/bin/env bash
# A finished package is recorded on its own. A later package is not required.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

bash -n "$ROOT/scripts/publish-package.sh"
# shellcheck source=../scripts/current-pins.sh
source "$ROOT/scripts/current-pins.sh"
[ "$(release_stamp "1.261107")" = "2026-11-07T00:00:00Z" ]
[ "$(release_stamp "1.261108010203")" = "2026-11-08T01:02:03Z" ]
[ "$(release_version "2026-11-07T00:00:00Z")" = "1.261107" ]
[ "$(release_version "2026-11-08T01:02:03Z")" = "1.261108" ]
[ "$(release_version "2026-11-08")" = "1.261108" ]
if release_version "2026-11" >/dev/null 2>"$tmp/date-only.err"; then
  echo "a year and month without a day was accepted" >&2
  exit 1
fi
grep -q 'YYYY-MM-DD' "$tmp/date-only.err"

printf 'bytes\n' > "$tmp/openssl.tar.xz"
printf 'bytes\n' > "$tmp/gtk.tar.xz"
jq -n '{packages: [
  {abi:"arm64-v8a", repo:"https://gitlab.gnome.org/GNOME/gtk.git", name:"openssl", track:"old-track", resolved:"old-res", inputs:"old-in", url:"https://example.invalid/openssl.tar.xz"},
  {abi:"arm64-v8a", repo:"https://gitlab.gnome.org/GNOME/gtk.git", name:"glib", track:"gtrack", resolved:"gres", inputs:"gin", url:"https://example.invalid/glib.tar.xz"}
]}' > "$tmp/pins"

"$ROOT/scripts/publish-package.sh" \
  --name openssl \
  --tarball "$tmp/openssl.tar.xz" \
  --arch aarch64 \
  --gtk gnome \
  --track openssl-3.0.8.tar.gz \
  --resolved hash-o \
  --inputs inputs-o \
  --created 2026-11-08T01:02:03Z \
  --repo roojs/pixiewood-pkgs \
  --file "$tmp/pins" \
  --no-upload > "$tmp/openssl.out"
grep -q 'Published openssl 1.261108' "$tmp/openssl.out"
jq -e '.packages[] | select(.name == "openssl" and .track == "openssl-3.0.8.tar.gz" and .resolved == "hash-o" and .inputs == "inputs-o" and .url == "https://github.com/roojs/pixiewood-pkgs/releases/download/1.261108/openssl-arm-v31-3.0.8.pixie")' "$tmp/pins" >/dev/null
jq -e '.packages[] | select(.name == "glib" and .url == "https://example.invalid/glib.tar.xz")' "$tmp/pins" >/dev/null
if grep -q 'example.invalid/openssl' "$tmp/pins"; then
  echo "the finished package kept its old URL" >&2
  exit 1
fi

"$ROOT/scripts/publish-package.sh" \
  --name gtk \
  --tarball "$tmp/gtk.tar.xz" \
  --arch aarch64 \
  --gtk gnome \
  --track ae709f96 \
  --resolved ae709f96 \
  --inputs inputs-gtk \
  --created 2026-11-08T01:02:03Z \
  --repo roojs/pixiewood-pkgs \
  --file "$tmp/pins" \
  --no-upload > "$tmp/gtk.out"
grep -q 'Published gtk 1.261108' "$tmp/gtk.out"
jq -e '.packages[] | select(.name == "gtk" and (.url | endswith("gtk-arm-v31-unstable.pixie")))' "$tmp/pins" >/dev/null
jq -e '.packages[] | select(.name == "glib" and .track == "gtrack")' "$tmp/pins" >/dev/null

jq -n '{packages: []}' > "$tmp/unstable-pins"
printf 'bytes\n' > "$tmp/pango.tar.xz"
"$ROOT/scripts/publish-package.sh" \
  --name pango \
  --tarball "$tmp/pango.tar.xz" \
  --arch aarch64 \
  --gtk GNOME.main \
  --track 1.90 \
  --resolved pango-hash \
  --inputs pango-in \
  --created 2026-11-08T01:02:03Z \
  --repo roojs/pixiewood-pkgs \
  --file "$tmp/unstable-pins" \
  --unstable-lane \
  --no-upload > "$tmp/pango.out"
jq -e '.packages[] | select(.name == "pango" and (.url | endswith("pango-arm-v31-unstable.pixie")))' "$tmp/unstable-pins" >/dev/null

if "$ROOT/scripts/publish-package.sh" \
  --name openssl \
  --tarball "$tmp/missing.tar.xz" \
  --arch aarch64 \
  --gtk gnome \
  --track track \
  --resolved resolved \
  --inputs inputs \
  --created 2026-11-08T01:02:03Z \
  --file "$tmp/pins" \
  --no-upload > "$tmp/missing.out" 2> "$tmp/missing.err"; then
  echo "a missing tarball was published" >&2
  exit 1
fi

grep -q 'publish-package.sh' "$ROOT/scripts/prove-package.sh"
grep -q 'PROVE_PUBLISH' "$ROOT/scripts/prove-package.sh"
grep -q 'PROVE_PUBLISH' "$ROOT/.github/workflows/stable-release.yml"
grep -q 'contents: write' "$ROOT/.github/workflows/stable-release.yml"
grep -q 'scripts/update-wraps.sh' "$ROOT/.github/workflows/stable-release.yml"
grep -q 'PROVE_PUBLISH' "$ROOT/.github/workflows/unstable-release.yml"
grep -q 'PROVE_UNSTABLE_LANE' "$ROOT/.github/workflows/unstable-release.yml"
grep -q 'PIN_COMMIT_SKIP_RELEASE' "$ROOT/.github/workflows/unstable-release.yml"
grep -q -- '--unstable' "$ROOT/.github/workflows/unstable-release.yml"
[ -f "$ROOT/.github/workflows/monitor-upstreams.yml" ]
grep -q 'cron: "17 6 \* \* \*"' "$ROOT/.github/workflows/monitor-upstreams.yml"
grep -q 'scripts/update-wraps.sh' "$ROOT/.github/workflows/monitor-upstreams.yml"

hdr="$tmp/headers"
mkdir -p "$hdr/generated" "$hdr/upstream" "$hdr/dest"
printf 'GENERATED\n' > "$hdr/generated/ssl.h"
printf 'CONFIG\n' > "$hdr/generated/configuration.h"
printf 'UPSTREAM\n' > "$hdr/upstream/ssl.h"
printf 'CONF\n' > "$hdr/upstream/opensslconf.h"
sh "$ROOT/packages/openssl/packagefiles/openssl/install-headers.sh" \
  "$hdr/generated" "$hdr/upstream" "$hdr/dest"
grep -qx GENERATED "$hdr/dest/ssl.h"
grep -qx CONFIG "$hdr/dest/configuration.h"
grep -qx CONF "$hdr/dest/opensslconf.h"

[ "$(package_track_label openssl-3.0.8.tar.gz)" = 3.0.8 ]
[ "$(package_track_label libjpeg-turbo-3.1.1.tar.gz)" = 3.1.1 ]
[ "$(package_track_label sqlite-amalgamation-3530200.zip)" = 3530200 ]
[ "$(package_track_label 2.90.0)" = 2.90.0 ]
[ "$(package_track_label v1.0.16)" = 1.0.16 ]
[ "$(package_track_label main)" = unstable ]
[ "$(package_track_label HEAD)" = unstable ]
[ "$(package_track_label ae709f962a51f9108a1e6381bcfbd05bbaecc840)" = unstable ]
[ "$(package_track_label android-ime)" = unstable ]
[ "$(package_abi_label arm64-v8a)" = arm ]
[ "$(package_abi_label x86_64)" = x86 ]
[ "$(package_asset_name openssl arm64-v8a 3.0.8)" = openssl-arm-v31-3.0.8.pixie ]
[ "$(package_asset_name openssl x86_64 3.0.8)" = openssl-x86-v31-3.0.8.pixie ]
[ "$(package_release_label main)" = unstable ]
[ "$(package_release_label 14.4.0)" = 14.4.0 ]
ver="$tmp/gtkver"
mkdir -p "$ver/lib/arm64-v8a/pkgconfig"
printf '%s\n' 'prefix=/' 'Name: GTK' 'Version: 4.24.1' > "$ver/lib/arm64-v8a/pkgconfig/gtk4.pc"
tar -C "$ver" -cJf "$tmp/gtkver.tar.xz" .
[ "$(package_release_label ae709f962a51f9108a1e6381bcfbd05bbaecc840 "$tmp/gtkver.tar.xz" arm64-v8a gtk)" = 4.24.1 ]
[ "$(package_release_label main "$tmp/gtkver.tar.xz" arm64-v8a gtk)" = unstable ]

echo "publish package: ok"
