#!/usr/bin/env bash
# Fetch a pre-gtk sysroot for building gtk @ main / IME in another tree.
# Stable rows from release.pins; any same-named row in unstable.pins wins.
# Does not fetch gtk or packages after gtk in build-order.txt.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=require-pixie.sh
source "$ROOT/scripts/require-pixie.sh"

release="$ROOT/release.pins"
unstable="$ROOT/unstable.pins"
dest=""
abi=""
gtk="${GTK_TARGET:-GNOME.main}"
stop_at=gtk

usage() {
  echo "Usage: $0 --dest DIR --abi arm64-v8a|x86_64 [--gtk TARGET] [--release FILE] [--unstable FILE]" >&2
  echo "Requires pixie-pkg on PATH (see scripts/require-pixie.sh)." >&2
  exit 2
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --dest) dest=$2; shift 2 ;;
    --abi) abi=$2; shift 2 ;;
    --gtk) gtk=$2; shift 2 ;;
    --release) release=$2; shift 2 ;;
    --unstable) unstable=$2; shift 2 ;;
    -h|--help) usage ;;
    *) echo "Unknown argument: $1" >&2; usage ;;
  esac
done

if [ -z "$dest" ] || [ -z "$abi" ]; then
  usage
fi
for f in "$release" "$unstable"; do
  if [ ! -f "$f" ]; then
    echo "Missing pin list: $f" >&2
    exit 1
  fi
done

order="$(mktemp)"
awk -v stop="$stop_at" '
  NF && $1 !~ /^#/ {
    if ($1 == stop) exit
    print $1
  }
' "$ROOT/build-order.txt" > "$order"

merged="$(mktemp)"
jq -n \
  --slurpfile rel "$release" \
  --slurpfile unst "$unstable" \
  --arg abi "$abi" \
  --rawfile order "$order" '
  def order_names:
    ($order | split("\n") | map(select(length > 0)));
  (order_names) as $want
  | (reduce ($unst[0].packages // [] | .[] | select(.abi == $abi)) as $p ({}; .[$p.name] = $p))
    as $over
  | {
      packages: [
        ($rel[0].packages // [])
        | .[]
        | select(.abi == $abi)
        | select(.name as $n | $want | index($n))
        | select(.name as $n | $over | has($n) | not)
      ]
      + [ $over | .[] ]
      | sort_by(.name)
    }
  ' > "$merged"

count="$(jq '.packages | length' "$merged")"
if [ "$count" -eq 0 ]; then
  echo "No packages to fetch for $abi (check release.pins and unstable.pins)." >&2
  exit 1
fi

echo "Fetching $count pre-gtk packages (gtk=$gtk) -> $dest"
mkdir -p "$dest"
require_pixie
pixie-pkg fetch --dest "$dest" --pins "$merged" --abi "$abi"
echo "Unstable sysroot ready: $dest"
echo "Packages:"
jq -r '.packages[] | "  \(.name)  \(.url)"' "$merged"
rm -f "$merged" "$order"