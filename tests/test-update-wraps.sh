#!/usr/bin/env bash
# A version in a wrap moves to the newest release on that line.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../scripts/update-wraps.sh
source "$ROOT/scripts/update-wraps.sh"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

empty_commit() {
  local repo=$1 message=$2 tree commit parent
  tree="$(git -C "$repo" mktree </dev/null)"
  if parent="$(git -C "$repo" rev-parse -q --verify HEAD 2>/dev/null)"; then
    commit="$(git -C "$repo" commit-tree "$tree" -p "$parent" -m "$message")"
  else
    commit="$(git -C "$repo" commit-tree "$tree" -m "$message")"
  fi
  git -C "$repo" update-ref HEAD "$commit"
}

list="$tmp/tags"
cat > "$list" << 'EOF'
1.56.0
1.58.1
1.58.3
1.58.4-rc1
1.60.0
2.0.0
v1.58.5
EOF
[ "$(pick_release 1.58.2 1 "$list")" = "1.60.0" ]
[ "$(pick_release 1.58.2 2 "$list")" = "v1.58.5" ]
[ -z "$(pick_release 1.60.0 1 "$list")" ]

cat > "$list" << 'EOF'
0.21.4
0.21.9
0.23.0
EOF
[ "$(pick_release 0.21.5 1 "$list")" = "0.21.9" ]

cat > "$list" << 'EOF'
v1.0.17
1.0.18
v1.0.18
EOF
[ "$(pick_release v1.0.16 2 "$list")" = "v1.0.18" ]

if ! revision_is_fixed main || ! revision_is_fixed ae709f962a51f9108a1e6381bcfbd05bbaecc840; then
  echo "a branch or a commit would be moved" >&2
  exit 1
fi
if revision_is_fixed 1.58.2; then
  echo "a version was treated as fixed" >&2
  exit 1
fi

remote="$tmp/upstream"
mkdir -p "$remote"
git -C "$remote" init -q
git -C "$remote" config user.email "test@example.com"
git -C "$remote" config user.name "test"
GIT_AUTHOR_DATE='2020-01-01T00:00:00Z' GIT_COMMITTER_DATE='2020-01-01T00:00:00Z' \
  empty_commit "$remote" start
git -C "$remote" tag 1.2.3
GIT_AUTHOR_DATE='2024-01-01T00:00:00Z' GIT_COMMITTER_DATE='2024-01-01T00:00:00Z' \
  empty_commit "$remote" next
git -C "$remote" tag 1.2.4
git -C "$remote" tag 1.3.0
git -C "$remote" tag 2.0.0
git -C "$remote" tag 1.3.1-rc1

pkg="$tmp/packages/demo"
mkdir -p "$pkg"
cat > "$pkg/demo.wrap" << EOF
[wrap-git]
directory = demo
url = $remote
revision = 1.2.3
EOF
update_wrap "$pkg/demo.wrap"
grep -q '^revision = 1.3.0$' "$pkg/demo.wrap"

oldrev="$tmp/old-upstream"
mkdir -p "$oldrev"
git -C "$oldrev" init -q
git -C "$oldrev" config user.email "test@example.com"
git -C "$oldrev" config user.name "test"
GIT_AUTHOR_DATE='2020-01-01T00:00:00Z' GIT_COMMITTER_DATE='2020-01-01T00:00:00Z' \
  empty_commit "$oldrev" old
git -C "$oldrev" tag 1.2.0
git -C "$oldrev" tag 1.9.0
GIT_AUTHOR_DATE='2024-01-01T00:00:00Z' GIT_COMMITTER_DATE='2024-01-01T00:00:00Z' \
  empty_commit "$oldrev" new
git -C "$oldrev" tag 1.3.0
cat > "$pkg/dated.wrap" << EOF
[wrap-git]
directory = demo
url = $oldrev
revision = 1.2.0
EOF
update_wrap "$pkg/dated.wrap"
grep -q '^revision = 1.3.0$' "$pkg/dated.wrap"

cat > "$pkg/fixed.wrap" << EOF
[wrap-git]
directory = demo
url = $remote
revision = main
EOF
update_wrap "$pkg/fixed.wrap"
grep -q '^revision = main$' "$pkg/fixed.wrap"

meson="$tmp/meson.build"
cat > "$meson" << 'EOF'
glib_major_req = 2
glib_minor_req = 90
pango_major_req = 1
pango_minor_req = 59
glib_req = '>= 2.89.3'
pango_req = '>= @0@.@1@'.format(pango_major_req, pango_minor_req)
harfbuzz_req = '>= 8.4.0'
EOF
[ "$(meson_req_version "$meson" pango)" = "1.59" ]
[ "$(meson_req_version "$meson" glib)" = "2.90" ]
[ "$(meson_req_version "$meson" harfbuzz)" = "8.4.0" ]

gtk_up="$tmp/gtk-upstream"
mkdir -p "$gtk_up"
git -C "$gtk_up" init -q
git -C "$gtk_up" config user.email "test@example.com"
git -C "$gtk_up" config user.name "test"
GIT_AUTHOR_DATE='2020-01-01T00:00:00Z' GIT_COMMITTER_DATE='2020-01-01T00:00:00Z' \
  empty_commit "$gtk_up" old
git -C "$gtk_up" tag 1.90
GIT_AUTHOR_DATE='2024-01-01T00:00:00Z' GIT_COMMITTER_DATE='2024-01-01T00:00:00Z' \
  empty_commit "$gtk_up" mid
git -C "$gtk_up" tag 1.58.2
git -C "$gtk_up" tag 1.58.3
GIT_AUTHOR_DATE='2026-12-05T00:00:00Z' GIT_COMMITTER_DATE='2026-12-05T00:00:00Z' \
  empty_commit "$gtk_up" req
git -C "$gtk_up" tag 1.59.0

gtkpkg="$tmp/packages/pango"
mkdir -p "$gtkpkg" "$tmp/packages/gtk"
cat > "$gtkpkg/pango.wrap" << EOF
[wrap-git]
directory = pango
url = $gtk_up
revision = 1.58.2
EOF
cat > "$tmp/packages/gtk/pango.wrap.pin" << EOF
[wrap-git]
directory = pango
url = $gtk_up
revision = 1.58.2
EOF
cat > "$tmp/packages/gtk/targets" << 'EOF'
gnome https://gitlab.gnome.org/GNOME/gtk.git ae709f962a51f9108a1e6381bcfbd05bbaecc840 -
EOF

PACKAGES_DIR="$tmp/packages" GTK_TARGETS="$tmp/packages/gtk/targets" GTK_REQUIRE_MESON="$meson" \
  bump_gtk_requires
grep -q '^revision = 1.59.0$' "$gtkpkg/pango.wrap"
grep -q '^revision = 1.59.0$' "$tmp/packages/gtk/pango.wrap.pin"

# A wrap already ahead of the GTK requirement stays where it is.
sed -i 's/^revision = .*/revision = 1.59.0/' "$gtkpkg/pango.wrap"
PACKAGES_DIR="$tmp/packages" GTK_TARGETS="$tmp/packages/gtk/targets" GTK_REQUIRE_MESON="$meson" \
  bump_gtk_requires
grep -q '^revision = 1.59.0$' "$gtkpkg/pango.wrap"

# GTK asking for an older version does not move the wrap down.
cat > "$meson" << 'EOF'
pango_major_req = 1
pango_minor_req = 58
EOF
PACKAGES_DIR="$tmp/packages" GTK_TARGETS="$tmp/packages/gtk/targets" GTK_REQUIRE_MESON="$meson" \
  bump_gtk_requires
grep -q '^revision = 1.59.0$' "$gtkpkg/pango.wrap"

# GTK head requiring a newer library moves the shared stable wrap too.
sed -i 's/^revision = .*/revision = 1.58.2/' "$gtkpkg/pango.wrap"
sed -i 's/^revision = .*/revision = 1.58.2/' "$tmp/packages/gtk/pango.wrap.pin"
mkdir -p "$gtkpkg/overrides" "$tmp/packages/gtk/overrides/GNOME.main" "$tmp/meson"
cat > "$gtkpkg/overrides/GNOME.main.wrap" << EOF
[wrap-git]
directory = pango
url = $gtk_up
revision = 1.58.2
EOF
cat > "$tmp/packages/gtk/overrides/GNOME.main/pango.wrap.pin" << EOF
[wrap-git]
directory = pango
url = $gtk_up
revision = 1.58.2
EOF
cat > "$tmp/packages/gtk/targets" << 'EOF'
gnome https://gitlab.gnome.org/GNOME/gtk.git ae709f962a51f9108a1e6381bcfbd05bbaecc840 -
GNOME.main https://gitlab.gnome.org/GNOME/gtk.git main -
EOF
cat > "$tmp/meson/gnome.meson.build" << 'EOF'
pango_major_req = 1
pango_minor_req = 58
EOF
cat > "$tmp/meson/GNOME.main.meson.build" << 'EOF'
pango_major_req = 1
pango_minor_req = 59
EOF
PACKAGES_DIR="$tmp/packages" GTK_TARGETS="$tmp/packages/gtk/targets" GTK_REQUIRE_MESON_DIR="$tmp/meson" \
  bump_gtk_requires
grep -q '^revision = 1.59.0$' "$gtkpkg/pango.wrap"
grep -q '^revision = 1.59.0$' "$tmp/packages/gtk/pango.wrap.pin"
grep -q '^revision = 1.59.0$' "$gtkpkg/overrides/GNOME.main.wrap"
grep -q '^revision = 1.59.0$' "$tmp/packages/gtk/overrides/GNOME.main/pango.wrap.pin"

echo "update wraps: ok"
