# Per-GTK-target package recipes. Source this file; do not execute it.
# Stable wraps stay at packages/<name>/<name>.wrap. Unstable / HEAD context
# uses packages/<name>/overrides/<gtk-target>.wrap when present.

# pkg_dir is packages/<name>/ (trailing slash ok).
package_recipe_wrap_dir() {
  local pkg_dir=$1 name=$2 gtk_target=${3:-}
  pkg_dir="${pkg_dir%/}"
  local base="$pkg_dir/$name.wrap"
  local over=""
  if [ -n "$gtk_target" ]; then
    over="$pkg_dir/overrides/${gtk_target}.wrap"
    if [ -f "$over" ]; then
      printf '%s\n' "$over"
      return 0
    fi
  fi
  if [ -f "$base" ]; then
    printf '%s\n' "$base"
    return 0
  fi
  return 1
}

package_recipe_wrap() {
  local root=$1 name=$2 gtk_target=${3:-}
  if package_recipe_wrap_dir "$root/packages/$name" "$name" "$gtk_target"; then
    return 0
  fi
  echo "Package wrap missing: $name" >&2
  return 1
}

package_recipe_has_override() {
  local root=$1 name=$2 gtk_target=$3
  [ -f "${root%/}/packages/$name/overrides/${gtk_target}.wrap" ]
}

package_gtk_wrap_pin() {
  local root=$1 base_name=$2 gtk_target=${3:-}
  local default="$root/packages/gtk/${base_name}.wrap.pin"
  local over=""
  if [ -n "$gtk_target" ]; then
    over="$root/packages/gtk/overrides/${gtk_target}/${base_name}.wrap.pin"
    if [ -f "$over" ]; then
      printf '%s\n' "$over"
      return 0
    fi
  fi
  if [ -f "$default" ]; then
    printf '%s\n' "$default"
    return 0
  fi
  return 1
}