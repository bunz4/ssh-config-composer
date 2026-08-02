# ssh-config-composer

A small composer for `~/.ssh/config`. Host fragments are kept as separate
records in one manifest; the builder sorts them by an explicit `order` field
and writes a single config whose `Host` blocks follow that order. The intent
is reproducibility: the same manifest always produces the same config,
byte for byte.

## Behaviour

- `order` is an integer; fragments sort ascending, ties break on `name`.
- Options inside a fragment are emitted in manifest order, one per line,
  indented under the `Host` line.
- A fragment needs `order`, `name`, `pattern`, and `options`; anything else
  in the record is ignored.
- `--check` compares manifest order with sorted order and exits non-zero
  when they differ, which is useful before committing a reordered list.
- `--strict` turns unknown option keys into an error instead of a warning.
- A missing manifest, malformed JSON, or a duplicate fragment name exits
  with code 2 and one line on stderr.

## Usage

    bin/ssh-config-build --config config/fragments.json --out build/ssh_config
    bin/ssh-config-build --config config/fragments.json --check

A fragment looks like this:

    {"order": 20, "name": "bastion", "pattern": "bastion",
     "options": {"User": "archivist", "Port": "2222"}}

## Caveats

- Only the subset of ssh_config the manifest can express is emitted;
  `Match` blocks are out of scope.
- The manifest is JSON rather than YAML because parsing goes through
  Python's stdlib `json` module and nothing else is installed.
- Ordering is the whole point, so the tool refuses to guess: every fragment
  must carry `order`.

## Tests

    tests/run-tests.sh
