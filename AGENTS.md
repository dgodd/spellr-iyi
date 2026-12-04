# AGENTS.md

Working notes for agents changing this repository. User-facing docs are in
`README.md`; the Ruby-to-iyi differences are in `PORTING.md`.

## What this is

This tree is [robotdana/spellr](https://github.com/robotdana/spellr) 0.12.0
rewritten in [iyi](https://iyi.dev) 0.22.0: a source-code spell checker.
`spellr.iyi` is the executable; modules live under `spellr/`, and tests are
`spellr/*_test.iyi`.

## Build, test, check

Run these from the repository root:

```bash
make build              # iyi build --release -o spellr-bin
make debug              # iyi build -O0 -o spellr-bin (iteration only)
make embed              # regenerate the embedded zstd blobs (needs zstd)
make test               # iyi test
make check              # iyi check spellr.iyi
iyi fmt                 # format; then `iyi fmt --check`
./spellr-bin --quiet    # the repository checks itself; must exit 0
```

Before finishing a code change, run: `iyi fmt --check`, `iyi check
spellr.iyi`, `iyi test`, a release build, and `./spellr-bin --quiet`.
`iyi test` also accepts `--release`, `--affected FILE`, `--run TEXT` and
`--chaos`; the default builds and runs each `*_test.iyi` as its own program.

`spellr-bin` is gitignored. Do not commit it.

## Data and the single binary

These files are embedded in the binary as zstd blobs:

- `wordlists/**/*.txt` (and locale lists such as `wordlists/english/US.txt`)
- `spellr/key_tuner/data.yml`
- `spellr/default_config.yml`

`spellr/embedded.iyi` embeds the matching `.zst` files through macro
`read_file` and decompresses them with `std/zstd`. The `.zst` files are
checked-in build inputs; `make embed` regenerates them from the source
`.txt`/`.yml` files. Rules:

- Edit the `.txt`/`.yml` source, never the `.zst` by hand.
- After changing any embedded file: `make embed && make build`, and commit
  the regenerated `.zst` alongside the source.
- If a wordlist file is added or removed, add or remove its branch in
  `spellr/embedded.iyi` as well; `bin/embed` only regenerates the blobs.
- `SPELLR_LIB=/path/to/tree` makes `spellr/paths.iyi` read disk copies
  instead; without it, bundled paths always use the embedded copy.
- Project wordlists (`.spellr_wordlists/`) and `.spellr.yml` are read from
  the project being checked, not from the binary.
- `.spellr.yml` excludes `*.zst` and `bin/embed` from the self-check.

Embedding adds ~15 ms of zstd decoding at startup. Do not benchmark `-O0`;
it is several times slower than the release build.

## Wordlists

- `.spellr_wordlists/english.txt` holds words this source tree uses; the
  self-check flags every new identifier or prose word. Add the word and keep
  the file sorted with `LC_ALL=C sort -u`.
- `.spellr_wordlists/lorem.txt` is the test-only list for the `lorem`
  language (`spellr/*_test.iyi` and `.spellr.yml`), including non-ASCII
  test text; do not move those into the source wordlist. `ruby.txt` and
  `shell.txt` are the project lists for those languages.
- The bundled `wordlists/` are upstream data. Change them only deliberately,
  and run `make embed` afterwards.
- Wordlist membership is byte-sorted; preserve case rules when adding.

## Repository map

| Path | What it does |
|---|---|
| `spellr.iyi` | executable entry point |
| `spellr/cli.iyi`, `cli_options.iyi` | argument parsing, help, dispatch |
| `spellr/config*.iyi`, `language.iyi` | config merge, languages, wordlists |
| `spellr/file_list.iyi`, `pattern.iyi`, `file.iyi` | file selection and reads |
| `spellr/check.iyi` | serial and parallel file checking |
| `spellr/tokenizer.iyi`, `line_tokenizer.iyi`, `term_scanner.iyi` | word scanning |
| `spellr/reporters.iyi`, `*_reporter.iyi`, `file_report.iyi`, `output.iyi` | output and merging |
| `spellr/wordlist.iyi`, `normalize.iyi`, `suggester.iyi` | membership and suggestions |
| `spellr/key_tuner/` | Bayesian key heuristic, training data, table-free `exp` |
| `spellr/embedded.iyi`, `paths.iyi`, `bin/embed` | bundled data |
| `spellr/test_helper.iyi` | temp dirs, tokenizers, output capture |

## iyi constraints worth knowing

These are costs of the language, not style choices; `PORTING.md` has the
full story.

- The regex engine has no lookaround, backreferences or `\h`, and deep
  nesting fails to compile. The line scanner is hand-written for that
  reason. `Regex#match?` matches the whole string; `===` searches anywhere;
  `match_at` is anchored at a byte offset.
- Export needs `pub` on every public def, class, enum and constant; there is
  no `pub module`. Raw pointers need a module-level `@[Unsafe("why")]`.
- There are no exceptions. Errors are union members; `raise` is a panic.
- Do not `break` out of a captured block or proc; set a flag and check it.
- `@x ||=` needs an explicit type annotation, and there is no `not_nil!`;
  use `if value = maybe` or a default.
- `Array#sorted` and `sort_in_place` exist; `sort` does not.
- `String#[]` is byte-indexed; `size` counts characters. `String#chars`
  needs `import std/text`.
- Avoid locals named `out`, `err` and `in`; they collide with parser names.
- Tests use `test "name" do ... end` with `assert_eq`, `assert_ne`,
  `assert_nil`, `assert_in_delta`, `assert_includes`; `Memory` captures IO.

## Parallel model

`--parallel` is real and its output must stay identical to
`--no-parallel`.

- `Check#check` splits work only when `@files.size >= MIN_PARALLEL_FILES`
  (64), and uses at most `MAX_WORKERS` (4). More workers duplicated the
  wordlists and classifier faster than they saved.
- Each worker owns a `Config` and a `NaiveBayes`; files come from a shared
  `FileClaim` counter (a class, because capturing an `Atomic` struct copies
  the word).
- Per-file results cross threads as `FileReport` (strings and `Int32` only,
  so the struct is `Share`). The main thread merges them in file index
  order.
- A `spawn(unit: :new)` block may capture only `Share` values. `String`,
  `List`, `Channel`, `Mutex` and `Regex` are shareable; `Array`, `Hash`,
  `Config`, `NaiveBayes` and `Token` are not. Do not introduce module-level
  mutable state reached by workers.
- std's `Math.exp` reaches the module-level `EXP_TAB`, which the parallel
  reach rule refuses. The classifier uses `spellr/key_tuner/exp.iyi`'s
  table-free `natural_exp`; keep it in step with the Gaussian classifier.
- `--interactive` is still incompatible with `--parallel`. Normal,
  wordlist and autocorrect reporters are supported and tested in parallel.
- When changing this path, compare `--parallel` and `--no-parallel` output
  (including `--wordlist` and `--autocorrect`) on a tree with at least 64
  files, and benchmark with `--release`.

## Measuring performance

Use release binaries, a warm page cache, and report the minimum and median
of about 9–11 runs. Wall-clock differences at this scale are large, and
`-O0` is not representative. Current figures are in `README.md`
("Performance"). Startup includes ~15 ms of zstd decoding for the embedded
wordlists.

## Housekeeping

- Do not leave temporary scripts, benchmark corpora or instrumentation in
  the tree; use `/tmp` and clean up.
- Keep each `.spellr_wordlists/*.txt` sorted; put test-only words in
  `lorem.txt`, not `english.txt`.
- Run `iyi fmt` before finishing; it also reformats the branch-heavy
  `spellr/embedded.iyi`.
- Do not commit or push unless asked.
