#!/usr/bin/env bash
# shellcheck shell=bash
#
# Regression tests for ssh-config-build. Each case writes a throwaway
# manifest, runs the builder, and inspects the rendered output.

set -eu

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
builder="$repo_root/bin/ssh-config-build"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM

pass=0
fail=0

ok() { pass=$((pass + 1)); printf 'ok   %s\n' "$1"; }
not_ok() { fail=$((fail + 1)); printf 'FAIL %s\n' "$1"; }

write_manifest() {
  cat > "$1" <<JSON
{
  "fragments": [
    {"order": $2, "name": "late", "pattern": "late.example",
     "options": {"User": "reader"}},
    {"order": $3, "name": "early", "pattern": "early.example",
     "options": {"Port": "2222"}}
  ]
}
JSON
}

write_manifest "$work/ordered.json" 10 20
write_manifest "$work/reversed.json" 30 5

out=$("$builder" --config "$work/reversed.json")
first=$(printf '%s\n' "$out" | grep -n '^Host' | head -n 1 | cut -d: -f2-)
case "$first" in
  "Host early.example") ok "lower order renders first" ;;
  *) not_ok "lower order renders first" ;;
esac

if "$builder" --config "$work/ordered.json" --check >/dev/null 2>&1; then
  ok "check accepts canonical order"
else
  not_ok "check accepts canonical order"
fi

if "$builder" --config "$work/reversed.json" --check >/dev/null 2>&1; then
  not_ok "check rejects reordered manifest"
else
  ok "check rejects reordered manifest"
fi

cat > "$work/dupes.json" <<'JSON'
{
  "fragments": [
    {"order": 10, "name": "edge", "pattern": "a.example", "options": {}},
    {"order": 20, "name": "edge", "pattern": "b.example", "options": {}}
  ]
}
JSON

if "$builder" --config "$work/dupes.json" >/dev/null 2>&1; then
  not_ok "duplicate names rejected"
else
  [ "$?" -eq 2 ] && ok "duplicate names rejected" || not_ok "duplicate names rejected"
fi

if "$builder" --config "$work/missing.json" >/dev/null 2>&1; then
  not_ok "missing manifest exits 2"
else
  [ "$?" -eq 2 ] && ok "missing manifest exits 2" || not_ok "missing manifest exits 2"
fi

cat > "$work/unknown.json" <<'JSON'
{
  "fragments": [
    {"order": 10, "name": "odd", "pattern": "odd.example",
     "options": {"MadeUpKey": "1"}}
  ]
}
JSON

if "$builder" --config "$work/unknown.json" 2>/dev/null | grep -q 'MadeUpKey 1'; then
  ok "unknown keys still render"
else
  not_ok "unknown keys still render"
fi

if "$builder" --config "$work/unknown.json" --strict >/dev/null 2>&1; then
  not_ok "strict rejects unknown keys"
else
  ok "strict rejects unknown keys"
fi

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
