#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../scripts/package-recipe.sh
source "$ROOT/scripts/package-recipe.sh"

wrap="$(package_recipe_wrap "$ROOT" pango gnome)"
grep -q 'revision = 1.58.2' "$wrap"

wrap="$(package_recipe_wrap "$ROOT" pango GNOME.main)"
grep -q 'revision = 1.90' "$wrap"

pin="$(package_gtk_wrap_pin "$ROOT" pango GNOME.main)"
grep -q 'revision = 1.90' "$pin"

if package_gtk_wrap_pin "$ROOT" pango gnome >/dev/null 2>&1; then
  pin="$(package_gtk_wrap_pin "$ROOT" pango gnome)"
  grep -q 'revision = 1.58.2' "$pin"
fi

fc_stable="$(package_recipe_wrap "$ROOT" fontconfig gnome)"
grep -q 'revision = 2.16.2' "$fc_stable"
fc_unstable="$(package_recipe_wrap "$ROOT" fontconfig GNOME.main)"
grep -q 'revision = main' "$fc_unstable"

echo "package recipe: ok"