#!/usr/bin/env bash
# shellcheck shell=bash
#
# Shared helpers for ssh-config-build. Every function reads its arguments and
# writes to stdout; only config_to_tsv touches the filesystem, and only to
# read the manifest.

set -eu

KNOWN_KEYS="HostName User Port IdentityFile ProxyJump ForwardAgent ServerAliveInterval StrictHostKeyChecking"

die() {
  printf 'ssh-config-build: %s\n' "$1" >&2
  exit "${2:-1}"
}

require_python() {
  command -v python3 >/dev/null 2>&1 || die "python3 not found in PATH" 3
}

is_known_key() {
  case " $KNOWN_KEYS " in
    *" $1 "*) return 0 ;;
    *) return 1 ;;
  esac
}

config_to_tsv() {
  require_python
  python3 - "$1" <<'PY'
import json
import sys

path = sys.argv[1]
try:
    with open(path, encoding='utf-8') as handle:
        data = json.load(handle)
except FileNotFoundError:
    raise SystemExit('manifest not found: %s' % path)
except json.JSONDecodeError as exc:
    raise SystemExit('manifest is not valid json: %s' % exc)

fragments = data.get('fragments')
if not isinstance(fragments, list) or not fragments:
    raise SystemExit('manifest needs a non-empty fragments list')

seen = set()
for item in fragments:
    for key in ('order', 'name', 'pattern', 'options'):
        if key not in item:
            raise SystemExit('fragment is missing %s' % key)
    name = item['name']
    if name in seen:
        raise SystemExit('duplicate fragment name: %s' % name)
    seen.add(name)
    options = item['options']
    if not isinstance(options, dict):
        raise SystemExit('options for %s must be an object' % name)
    pairs = ','.join('%s=%s' % (key, value) for key, value in options.items())
    print('%d\t%s\t%s\t%s' % (int(item['order']), name, item['pattern'], pairs))
PY
}

sort_fragments() {
  tab=$(printf '\t')
  LC_ALL=C sort -t "$tab" -k1,1n -k2,2
}

check_sorted() {
  tab=$(printf '\t')
  tmp=$(mktemp) || die "cannot create a temporary file" 4
  cat > "$tmp"
  if LC_ALL=C sort -t "$tab" -k1,1n -k2,2 "$tmp" | diff -u "$tmp" - >/dev/null; then
    rm -f "$tmp"
    return 0
  fi
  rm -f "$tmp"
  return 1
}

render_config() {
  tab=$(printf '\t')
  while IFS="$tab" read -r order name pattern pairs; do
    [ -n "${name:-}" ] || continue
    printf 'Host %s\n' "$pattern"
    printf '  # %s (order %s)\n' "$name" "$order"
    while IFS='=' read -r key value; do
      [ -n "$key" ] || continue
      if ! is_known_key "$key"; then
        if [ "${STRICT:-0}" = "1" ]; then
          printf 'ssh-config-build: unknown option %s in %s\n' "$key" "$name" >&2
          return 3
        fi
        printf 'ssh-config-build: warning: unknown option %s in %s\n' "$key" "$name" >&2
      fi
      printf '  %s %s\n' "$key" "$value"
    done < <(printf '%s\n' "$pairs" | tr ',' '\n')
  done
}
