# Fragment ordering

The composer never infers precedence from filenames or from manifest
position. Each fragment carries an integer `order`, and the emitted config
follows that integer.

## Rules

1. Ascending `order`.
2. Ties break on `name`, compared bytewise under `LC_ALL=C`.
3. Options keep their manifest order inside a fragment.
4. A name that appears twice is a hard error, not a merge.
5. Unknown option keys warn by default and fail under `--strict`.

## Why not sort by file name

Fragments tend to arrive from different machines with different naming
habits. Sorting by name would make the merged config depend on whoever
created the file, which is the drift this tool exists to remove. An explicit
integer is boring and reproducible.

## Checking order before commit

`bin/ssh-config-build --check` compares the manifest order with the sorted
order and exits non-zero when they differ. Running it in a pre-commit hook
keeps diffs honest: a reordered fragment list shows up as a reordered diff.

## Edge cases

- Two fragments with the same `order` are legal; `name` decides.
- An empty `options` object renders a bare `Host` line.
- Patterns are emitted verbatim, so globs and negations behave as ssh
  expects.
