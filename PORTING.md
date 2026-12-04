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

The wordlists and the classifier data are copied unchanged.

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
* **`--parallel` is accepted and ignored.** The output is the same, and it
  is written in a deterministic file order. The flag survives because
  scripts and configs pass it. iyi's `Share` rules make sharing the mutable
  wordlist caches across `spawn(unit: :new)` tasks a redesign; the
  sequential path is tuned instead (README, "Performance"), and is faster
  than Ruby's sequential run and about level with its parallel one.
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

The wordlists and classifier data are found beside the source at compile
time. A binary moved away from this tree needs `SPELLR_LIB` pointed at the
tree's root (the directory holding `wordlists/` and `spellr/`).
