# Porting notes

This tree is [robotdana/spellr](https://github.com/robotdana/spellr) 0.12.0,
rewritten in [iyi](https://iyi.dev) 0.22.0. The behaviour and the command
line are meant to match; where the languages differ, this file says so.

## What maps to what

| Ruby | iyi |
|---|---|
| `lib/spellr/*.rb` | `spellr/*.iyi`, one module per file |
| `exe/spellr` | `spellr.iyi`, built to `spellr-bin` |
| `lib/.spellr.yml` | `spellr/default_config.yml` |
| `lib/spellr/key_tuner/data.yml` | `spellr/key_tuner/data.yml` |
| RSpec specs | `spellr/*_test.iyi`, run by `iyi test` |
| `Gemfile`, `spellr.gemspec`, `Rakefile` | `iyi.mod`, `Makefile` |

The wordlists and the classifier data are copied unchanged, then compressed
into the binary by `bin/embed` (see below). `AGENTS.md` has the working
notes for agents.

## Build and data

`make build` compiles with `--release` (`-O3`). `make debug` builds `-O0`
for iteration; it is several times slower at run time, so benchmarks use the
release binary.

The wordlists (`wordlists/**/*.txt`), the classifier data
(`spellr/key_tuner/data.yml`) and the default config
(`spellr/default_config.yml`) are compressed with zstd by `bin/embed` and
compiled into the binary by `read_file` macros in `spellr/embedded.iyi`.
The `.zst` files are build inputs and are checked in: a normal build needs
iyi, not `zstd`. After changing one of those data files, run `make embed`
and rebuild; otherwise the binary keeps the old copy.

`spellr/paths.iyi` reads the embedded copy for those bundled paths. Project
wordlists and the project's `.spellr.yml` still come from disk, and
`SPELLR_LIB` points at an external tree (the directory holding `wordlists/`
and `spellr/`) and takes precedence over the embedded data. Embedding costs
about 15 ms of zstd decoding at startup and grows the release binary from
1.2 MB to 2.0 MB; the data itself is 3.5 MB uncompressed.

## Differences the language forced

* **No lookaround or backreferences.** iyi's regular-expression engine
  refuses both, so the whole line scanner is hand-written rather than one
  regex. `spellr/term_scanner.iyi` covers the four word patterns
  (`TitleCase`, `ALLCAPS`, `lowercase`, `uncased`) with their possessive and
  acronym boundaries, and `spellr/line_tokenizer.iyi` covers the urls, keys,
  hex, escapes and `spellr:` controls. The regular-expression engine is now
  only used for the configured file globs (`spellr/pattern.iyi`), the key
  classifier's training data, and the final candidate-key check.
* **No exceptions.** Errors are values. The one error the command line
  reports — a missing or unreadable config file — is a member of the parse
  result, and unreadable files are skipped after a check rather than caught.
* **No global mutable `Spellr.config`.** The `Config` is built by the CLI and
  passed down, so words are read from the module graph rather than from
  singleton state.
* **`--parallel` is real, and its output is ordered.** Each worker owns a
  `Config` (and so its own wordlist caches) and takes files from a shared
  counter; the per-file reports come back over a channel and are merged in
  file order, so the result matches `--no-parallel`. A report carries only
  strings and counters, which iyi's `Share` rule allows across a
  `spawn(unit: :new)`. The pool is capped at four workers; more workers
  duplicated the wordlists and classifier faster than they saved. Trees
  under 64 files stay serial to avoid paying for workers at all.
  `--interactive` is still refused with `--parallel`, as in Ruby.
  std's `Math.exp` reads a
  module-level table the reach rule refuses, so the classifier uses a local
  table-free `exp` (`spellr/key_tuner/exp.iyi`).
* **Interactive mode reads lines, not keystrokes.** iyi's prelude offers
  whole-line input; a raw single-key terminal session is not provided. The
  commands are `a`, `s`, `S`, `r <word>`, `R <word>`, `h`, a suggestion's
  number, or `q`. Everything else — the suggestions, the edits, the global
  skips and replacements — behaves as before.
* **`.gitignore` is read at the project root only.** Ignore lists and
  include lists from `.spellr.yml` still merge with the defaults and support
  `!`, `*`, `**`, `?` and classes.
* **The wordlist generators are not ported.** `bin/generate/*` used Ruby's
  introspection and network access to SCOWL and MDN, and
  `bin/possible_key_data/train` used the Ruby objects to rebuild
  `data.yml`. The generated files are checked in and used as they are.

## Running it somewhere else

The wordlists, classifier data and default config are compiled into the
binary, zstd-compressed by `bin/embed`, so a moved `spellr-bin` needs no
files beside it. `SPELLR_LIB` still points at an external tree (the
directory holding `wordlists/` and `spellr/`) and wins when set.
