#!/usr/bin/env bash
# Decide where a package comes from, for prove and for a real sysroot build.
# A published release version is used as it stands. An unstable pin is used when
# that package's recipe has not changed since the pin was committed. Otherwise
# a tarball in the package cache is used when it matches this resolve.
# Otherwise the package is built.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=gtk-target.sh
source "$ROOT/scripts/gtk-target.sh"
# shellcheck source=package-recipe.sh
source "$ROOT/scripts/package-recipe.sh"
# shellcheck source=pins.sh
source "$ROOT/scripts/pins.sh"
# shellcheck source=upstream-index.sh
source "$ROOT/scripts/upstream-index.sh"

obtain_pin_fields() {
  local file=$1 abi=$2 label=$3 name=$4
  local got_abi got_gtk got_name track resolved inputs url line
  local -a rows=()
  [ -f "$file" ] || return 1
  mapfile -t rows < <(pins_rows "$file")
  for line in "${rows[@]}"; do
    [ -n "$line" ] || continue
    IFS=$'\t' read -r got_abi got_gtk got_name track resolved inputs url _ <<< "$line"
    if [ "$got_abi" = "$abi" ] && [ "$got_gtk" = "$label" ] && [ "$got_name" = "$name" ] && [ -n "$url" ]; then
      printf '%s\t%s\t%s\t%s\n' "$track" "$resolved" "$inputs" "$url"
      return 0
    fi
  done
  return 1
}

# Keep in sync with index_shared_hash() in upstream-index.sh.
obtain_shared_recipe_paths() {
  printf '%s\n' \
    "$ROOT/cross" \
    "$ROOT/android-distro.conf" \
    "$ROOT/scripts/build-pixie.sh" \
    "$ROOT/scripts/vapi-stage.sh" \
    "$ROOT/scripts/pixie-tree.sh" \
    "$ROOT/scripts/gtk-target.sh" \
    "$ROOT/scripts/package-recipe.sh" \
    "$ROOT/scripts/build-changed.sh"
}

# Files that change the bytes of this package.
obtain_recipe_paths() {
  local name=$1 gtk_target=${2:-}
  obtain_shared_recipe_paths
  printf '%s\n' "$ROOT/packages/$name"
  if [ "$name" = gtk ]; then
    printf '%s\n' "$ROOT/scripts/gtk-part.sh"
  fi
  if [ -n "$gtk_target" ] && package_recipe_has_override "$ROOT" "$name" "$gtk_target"; then
    printf '%s\n' "$ROOT/packages/$name/overrides/${gtk_target}.wrap"
  fi
}

obtain_pin_commit() {
  local file=$1
  local top
  top="$(cd "$ROOT" && pwd)"
  case "$file" in
    "$top"/release.pins|"$ROOT"/release.pins|"$top"/unstable.pins|"$ROOT"/unstable.pins)
      git -C "$ROOT" log -1 --format=%H -- "$file" 2>/dev/null || true
      ;;
  esac
}

obtain_pin_current() {
  local name=$1 pin_resolved=$2 pin_inputs=$3 current_resolved=$4 current_inputs=$5 pins=$6 gtk=${7:-}
  local commit path
  if [ -n "$current_resolved" ] && [ "$pin_resolved" != "$current_resolved" ]; then
    return 1
  fi
  commit="$(obtain_pin_commit "$pins")"
  if [ -z "$commit" ]; then
    if [ -n "$current_inputs" ] && [ "$pin_inputs" != "$current_inputs" ]; then
      return 1
    fi
    return 0
  fi
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    if ! git -C "$ROOT" diff --quiet "$commit" HEAD -- "$path"; then
      return 1
    fi
  done < <(obtain_recipe_paths "$name" "$gtk")
  return 0
}

obtain_cache_path() {
  local cache=$1 abi=$2 name=$3
  [ -n "$cache" ] || return 1
  [ -f "$cache/$abi/$name.tar.xz" ] || return 1
  if [ -n "${4:-}" ]; then
    [ -f "$cache/$abi/$name.inputs" ] || return 1
    [ "$(cat "$cache/$abi/$name.inputs")" = "$4" ] || return 1
  fi
  printf '%s\n' "$cache/$abi/$name.tar.xz"
}

# Print "pin URL", "cache PATH", or "build".
obtain_wrap_track() {
  local name=$1 gtk_target=${2:-} wrap
  if ! wrap="$(package_recipe_wrap "$ROOT" "$name" "$gtk_target" 2>/dev/null)"; then
    return 0
  fi
  [ -f "$wrap" ] || return 0
  if grep -q '^\[wrap-git\]' "$wrap"; then
    wrap_field "$wrap" revision
  elif grep -q '^\[wrap-file\]' "$wrap"; then
    wrap_field "$wrap" source_filename
  fi
}

obtain_decide() {
  local name=$1 abi=$2 gtk=$3 cache=$4 pins=$5 current_resolved=$6 current_inputs=$7
  local label fields pin_track pin_resolved pin_inputs pin_url cached
  local pin_label cur_track cur_label pin_commit
  label="$(package_pin_label "$name" "$gtk")"
  if fields="$(obtain_pin_fields "$pins" "$abi" "$label" "$name")"; then
    IFS=$'\t' read -r pin_track pin_resolved pin_inputs pin_url <<< "$fields"
    pin_label="$(package_track_label "$pin_track")"
    cur_track="$(obtain_wrap_track "$name" "$gtk")"
    cur_label="$(package_track_label "$cur_track")"
    pin_commit="$(obtain_pin_commit "$pins")"
    if [ "$cur_label" != unstable ] && [ "$pin_label" = "$cur_label" ]; then
      if [ -z "$pin_commit" ]; then
        if [ -n "$current_inputs" ] && [ "$pin_inputs" != "$current_inputs" ]; then
          :
        else
          printf 'pin\t%s\n' "$pin_url"
          return 0
        fi
      fi
      if [ -n "$current_inputs" ] && [ "$pin_inputs" != "$current_inputs" ]; then
        :
      elif obtain_pin_current "$name" "$pin_resolved" "$pin_inputs" "$current_resolved" "$current_inputs" "$pins" "$gtk"; then
        printf 'pin\t%s\n' "$pin_url"
        return 0
      fi
    fi
    if [ "$cur_label" != unstable ] \
      && failure_seen "$abi" "$name" "$cur_track" "$current_inputs"; then
      printf 'pin\t%s\n' "$pin_url"
      return 0
    fi
    if [ "$cur_label" = unstable ] || [ -z "$cur_track" ]; then
      if obtain_pin_current "$name" "$pin_resolved" "$pin_inputs" "$current_resolved" "$current_inputs" "$pins" "$gtk"; then
        printf 'pin\t%s\n' "$pin_url"
        return 0
      fi
    fi
  fi
  if cached="$(obtain_cache_path "$cache" "$abi" "$name" "$current_inputs")"; then
    printf 'cache\t%s\n' "$cached"
    return 0
  fi
  printf 'build\n'
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  name="" abi="" gtk="${GTK_TARGET:-gnome}" cache="" pins="$ROOT/release.pins"
  resolved="" inputs=""
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --name) name=$2; shift 2 ;;
      --abi) abi=$2; shift 2 ;;
      --gtk) gtk=$2; shift 2 ;;
      --cache) cache=$2; shift 2 ;;
      --pins) pins=$2; shift 2 ;;
      --resolved) resolved=$2; shift 2 ;;
      --inputs) inputs=$2; shift 2 ;;
      *) echo "Unknown argument: $1" >&2; exit 2 ;;
    esac
  done
  if [ -z "$name" ] || [ -z "$abi" ]; then
    echo "Usage: $0 --name NAME --abi ABI [--gtk TARGET] [--cache DIR] [--pins FILE] [--resolved SHA] [--inputs HASH]" >&2
    exit 2
  fi
  obtain_decide "$name" "$abi" "$gtk" "$cache" "$pins" "$resolved" "$inputs"
fi
