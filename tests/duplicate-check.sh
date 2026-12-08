#!/usr/bin/env bash
# shellcheck shell=bash
#
# Guards the duplicate-name rule: two fragments with the same name must be
# rejected before anything is rendered.

set -eu

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
builder="$repo_root/bin/ssh-config-build"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM

cat > "$work/dupes.json" <<'JSON'
{
  "fragments": [
    {"order": 10, "name": "edge", "pattern": "edge.example", "options": {"User": "reader"}},
    {"order": 20, "name": "edge", "pattern": "edge2.example", "options": {"User": "reader"}}
  ]
}
JSON

status=0
if "$builder" --config "$work/dupes.json" >"$work/out" 2>"$work/err"; then
  printf 'FAIL duplicate names were accepted\n'
  status=1
else
  code=$?
  if [ "$code" -ne 2 ]; then
    printf 'FAIL duplicate names exited %s, expected 2\n' "$code"
    status=1
  elif ! grep -q 'duplicate fragment name: edge' "$work/err"; then
    printf 'FAIL duplicate message missing\n'
    status=1
  else
    printf 'ok   duplicate names rejected\n'
  fi
fi

exit "$status"
