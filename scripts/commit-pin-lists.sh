#!/usr/bin/env bash
# Commit release.pins, unstable.pins, and failures.tsv after a publish run.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "Not a git repository: $ROOT" >&2
  exit 1
fi

git config user.name "${GIT_AUTHOR_NAME:-github-actions[bot]}"
git config user.email "${GIT_AUTHOR_EMAIL:-41898282+github-actions[bot]@users.noreply.github.com}"

shopt -s nullglob
changed=0
for file in failures.tsv release.pins unstable.pins; do
  if [ "$file" = release.pins ] && [ "${PIN_COMMIT_SKIP_RELEASE:-0}" = 1 ]; then
    continue
  fi
  if [ -f "$file" ] && [ -n "$(git status --porcelain -- "$file")" ]; then
    git add -- "$file"
    changed=1
  fi
done

if [ "$changed" -eq 0 ]; then
  exit 0
fi

if git diff --cached --quiet; then
  exit 0
fi

msg="Update published pin lists."
if git diff --cached --name-only | grep -qx failures.tsv \
  && ! git diff --cached --name-only | grep -qvx failures.tsv; then
  msg="Remember a library version that did not build."
elif git diff --cached --name-only | grep -qx failures.tsv; then
  msg="Update published pin lists and build failures."
fi

git commit -m "$msg"
git pull --rebase --autostash origin main
git push origin HEAD:main