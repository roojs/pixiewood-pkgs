#!/usr/bin/env bash
# The pin lists are published on the project GitHub Pages site.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

bash -n "$ROOT/scripts/pins-page.sh"

row() {
  local name=$1 track=$2
  jq -n --arg name "$name" --arg track "$track" '{
    packages: [{
      abi: "arm64-v8a",
      repo: "https://gitlab.gnome.org/GNOME/gtk.git",
      name: $name,
      track: $track,
      resolved: $track,
      inputs: "inputs",
      url: ("https://example.invalid/" + $name + ".pixie")
    }]
  }'
}

site="$tmp/site"
work="$tmp/work"
mkdir -p "$site" "$work"
row openssl old > "$site/release.pins"
row fontconfig old-snap > "$site/unstable.pins"
row openssl git > "$work/release.pins"
row fontconfig git-snap > "$work/unstable.pins"

"$ROOT/scripts/pins-page.sh" fetch --dest "$work" --url "file://${site}"
jq -e '.packages[0].track == "old"' "$work/release.pins" >/dev/null
jq -e '.packages[0].track == "old-snap"' "$work/unstable.pins" >/dev/null
jq -e '.packages[0].track == "old"' "$work/.pins-page-base/release.pins" >/dev/null

kept="$tmp/kept"
mkdir -p "$kept"
row openssl stay > "$kept/release.pins"
row fontconfig stay-snap > "$kept/unstable.pins"
if "$ROOT/scripts/pins-page.sh" fetch --dest "$kept" --url "file://${tmp}/missing" >/dev/null 2>"$tmp/missing.err"; then
  :
fi
jq -e '.packages[0].track == "stay"' "$kept/release.pins" >/dev/null
jq -e '.packages[0].track == "stay-snap"' "$kept/unstable.pins" >/dev/null

# This run changed openssl. The site has a newer fontconfig and a package this run does not have.
base="$tmp/merge"
localpins="$tmp/local"
remote="$tmp/remote"
mkdir -p "$base" "$localpins" "$remote" "$base/.pins-page-base"
jq -n '{packages: [
  {abi:"arm64-v8a", repo:"https://gitlab.gnome.org/GNOME/gtk.git", name:"openssl", track:"1", resolved:"1", inputs:"i", url:"https://example.invalid/openssl.pixie"},
  {abi:"arm64-v8a", repo:"https://gitlab.gnome.org/GNOME/gtk.git", name:"fontconfig", track:"1", resolved:"1", inputs:"i", url:"https://example.invalid/fontconfig.pixie"}
]}' > "$base/.pins-page-base/release.pins"
cp "$base/.pins-page-base/release.pins" "$base/release.pins"
jq -n '{packages: [
  {abi:"arm64-v8a", repo:"https://gitlab.gnome.org/GNOME/gtk.git", name:"openssl", track:"2", resolved:"2", inputs:"i", url:"https://example.invalid/openssl-2.pixie"},
  {abi:"arm64-v8a", repo:"https://gitlab.gnome.org/GNOME/gtk.git", name:"fontconfig", track:"1", resolved:"1", inputs:"i", url:"https://example.invalid/fontconfig.pixie"}
]}' > "$base/release.pins"
jq -n '{packages: [
  {abi:"arm64-v8a", repo:"https://gitlab.gnome.org/GNOME/gtk.git", name:"openssl", track:"1", resolved:"1", inputs:"i", url:"https://example.invalid/openssl.pixie"},
  {abi:"arm64-v8a", repo:"https://gitlab.gnome.org/GNOME/gtk.git", name:"fontconfig", track:"9", resolved:"9", inputs:"i", url:"https://example.invalid/fontconfig-9.pixie"},
  {abi:"arm64-v8a", repo:"https://gitlab.gnome.org/GNOME/gtk.git", name:"glib", track:"9", resolved:"9", inputs:"i", url:"https://example.invalid/glib.pixie"}
]}' > "$remote/release.pins"
cp "$site/unstable.pins" "$base/unstable.pins"
cp "$site/unstable.pins" "$base/.pins-page-base/unstable.pins"
cp "$site/unstable.pins" "$remote/unstable.pins"

"$ROOT/scripts/pins-page.sh" stage --dest "$base" --out "$localpins" --url "file://${remote}"
jq -e '.packages[] | select(.name == "openssl" and .track == "2")' "$localpins/release.pins" >/dev/null
jq -e '.packages[] | select(.name == "fontconfig" and .track == "9")' "$localpins/release.pins" >/dev/null
jq -e '.packages[] | select(.name == "glib" and .track == "9")' "$localpins/release.pins" >/dev/null
grep -q 'href="release.pins"' "$localpins/index.html"
grep -q 'href="unstable.pins"' "$localpins/index.html"
grep -q 'stable' "$localpins/index.html"
grep -q '<th scope="col">Stable</th>' "$localpins/index.html"
grep -q '<th scope="col">Unstable</th>' "$localpins/index.html"
grep -q '<th scope="row">openssl</th><td><a href="https://example.invalid/openssl-2.pixie">2</a></td><td class="none">—</td>' "$localpins/index.html"
grep -q '<th scope="row">fontconfig</th>' "$localpins/index.html"
grep -q 'fontconfig</th>.*unstable</a>' "$localpins/index.html"

offline="$tmp/offline"
mkdir -p "$offline"
row openssl local-only > "$work/release.pins"
"$ROOT/scripts/pins-page.sh" stage --dest "$work" --out "$offline" --url "file://${tmp}/missing"
jq -e '.packages[0].track == "local-only"' "$offline/release.pins" >/dev/null
[ -f "$offline/index.html" ]

named="$tmp/named"
named_out="$tmp/named-out"
mkdir -p "$named" "$named_out"
jq -n '{packages: [{
  abi:"arm64-v8a",
  repo:"https://gitlab.gnome.org/GNOME/gtk.git",
  name:"gtk",
  track:"ae709f962a51f9108a1e6381bcfbd05bbaecc840",
  resolved:"ae709f962a51f9108a1e6381bcfbd05bbaecc840",
  inputs:"i",
  url:"https://github.com/roojs/pixiewood-pkgs/releases/download/1.261109/gtk-arm-v31-4.24.1.pixie"
}]}' > "$named/release.pins"
jq -n '{packages:[]}' > "$named/unstable.pins"
"$ROOT/scripts/pins-page.sh" stage --dest "$named" --out "$named_out" --url "file://${tmp}/missing"
grep -q '<th scope="row">gtk</th><td><a href="https://github.com/roojs/pixiewood-pkgs/releases/download/1.261109/gtk-arm-v31-4.24.1.pixie">4.24.1</a></td>' "$named_out/index.html"
grep -q 'numbered versions; unstable rows' "$named_out/index.html"

grep -q 'commit-pin-lists.sh' "$ROOT/.github/workflows/stable-release.yml"
grep -q 'scripts/update-wraps.sh' "$ROOT/.github/workflows/stable-release.yml"
grep -q 'commit-pin-lists.sh' "$ROOT/.github/workflows/unstable-release.yml"
grep -q 'pins-page.sh fetch' "$ROOT/.github/workflows/stable-release.yml"
grep -q 'pins-page.sh stage' "$ROOT/.github/workflows/stable-release.yml"
grep -q 'deploy-pages' "$ROOT/.github/workflows/stable-release.yml"
grep -q 'pins-page.sh fetch' "$ROOT/.github/workflows/unstable-release.yml"
grep -q 'pins-page.sh stage' "$ROOT/.github/workflows/unstable-release.yml"
grep -q 'deploy-pages' "$ROOT/.github/workflows/unstable-release.yml"
[ -f "$ROOT/.github/workflows/monitor-upstreams.yml" ]
grep -q 'scripts/update-wraps.sh' "$ROOT/.github/workflows/monitor-upstreams.yml"
[ ! -f "$ROOT/.github/workflows/prove-package.yml" ]

echo "pins page: ok"
