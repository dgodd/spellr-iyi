# Spellr (iyi)

Spell check your source code for fun and occasionally finding bugs.

This is [robotdana/spellr](https://github.com/robotdana/spellr) 0.12.0,
rewritten in [iyi](https://iyi.dev) 0.22.0. It is inspired by
<https://github.com/myint/scspell> and uses wordlists from
[SCOWL](http://wordlist.aspell.net) and
[MDN](http://wiki.developer.mozilla.org/).

## What makes a spell checker a source code spell checker?

1. It tokenizes CamelCase and snake_case and kebab-case and checks these as
   independent words, including CAMELCase with acronyms.
2. It skips urls.
3. It skips things that heuristically look like base64 or hex strings rather
   than words. This uses a bayesian classifier and is not magic. Find the
   balance of false-positive to false-negative that works for you with the
   `key_heuristic_weight` [configuration](#configuration) option.
4. It comes with wordlists for built-in commands in some common programming
   languages, and recognizes hashbangs.
5. Configure whether you want US, AU, CA, GB, GBs, or GBz English (or all of
   them).
6. It checks directories recursively, obeying `.gitignore`.
7. It is easy to add terms to wordlists.
8. It is easy to integrate with CI pipelines.
9. It is very configurable.

## A brief aside on "correct" spelling

There is no correct way to spell anything. You cannot trust dictionaries;
they only react to the way everyone else uses words. Any agreement about
certain spellings is a collective hallucination, and is a terrible proxy for
attention or intelligence or education or value. Those who get to declare
what "correct" spelling is, or even what counts as a real word, tend to be
those groups that have more social power, and it is (sometimes
unconsciously) used as a way to maintain that power.

However, in a programming context spelling things _consistently_ is useful,
where method definitions must match method calls, and comments about these
are clearer when also matching. It also makes grepping easier, not that
you'd find the word 'grepping' in most dictionaries.

## Building

You need [iyi](https://iyi.dev) 0.22.0 or later. From the root of this
repository:

```bash
$ iyi build --release spellr.iyi -o spellr-bin
```

`--release` is `-O3`; an unoptimized build is an order of magnitude slower.
Use plain `iyi build` (or `make debug`) only while iterating.

Or:

```bash
$ make build      # iyi build --release
$ make debug      # iyi build (unoptimized)
$ make embed      # regenerate the embedded zstd blobs
$ make test       # iyi test
$ make check      # iyi check spellr.iyi
```

The wordlists, classifier data and default config are compiled into the
binary, compressed with zstd, so `spellr-bin` can be copied on its own and
needs nothing beside it. The `.zst` blobs are checked in, so a normal build
needs iyi but not `zstd`. After changing one of those files, run `make embed`
(which needs the `zstd` CLI) and rebuild.

`SPELLR_LIB` overrides the embedded copy with an external tree — the
directory holding `wordlists/` and `spellr/`:

```bash
$ SPELLR_LIB=/path/to/spellr-iyi ./spellr-bin
```

Project wordlists (`.spellr_wordlists/`) and the project's `.spellr.yml`
still come from the project being checked, not from the binary.

### With Docker

```bash
$ docker build -t spellr .
$ docker run -it -v "$PWD:/app" spellr
```

This is otherwise identical to running the binary.

## Usage

The main way to interact with `spellr` is through the executable.

```bash
$ spellr-bin             # run the spell checker
$ spellr-bin --interactive # run the spell checker interactively
$ spellr-bin --wordlist  # output all words that fail in spellr wordlist format
$ spellr-bin --quiet     # suppress all output
$ spellr-bin --autocorrect # for if you're feeling lucky
$ spellr-bin --parallel    # scan files in parallel (the default)
$ spellr-bin --no-parallel
```

To check a single file or subset of files, add paths or globs:

```bash
$ spellr-bin --interactive path/to/my/file.txt and/another/file.sh
$ spellr-bin --wordlist '*.rb' '*_test.js'
```

Support commands:

```bash
$ spellr-bin --dry-run # list files that will be checked
$ spellr-bin --version # the current version
$ spellr-bin --help    # the list of flags available
```

### First run

Feel free to just `spellr-bin --interactive` and go, but I prefer this
process when first adding spellr to a large project.

```bash
$ spellr-bin --dry-run
```

Look at the list of files; are there some that shouldn't be checked
(generated files etc.)? .gitignored files and some binary file extensions
are already skipped by default.

Add any additional files to ignore to a `.spellr.yml` file in your project
root directory:

```yml
excludes:
  - ignore
  - /generated
  - "!files"
  - in/*
  - .gitignore
  - "*.format"
```

Then output the existing words that fail the default dictionaries:

```bash
$ spellr-bin --wordlist > .spellr_wordlists/english.txt
```

Open `.spellr_wordlists/english.txt` and remove those lines that look like
typos or mistakes, leaving the file in ascii order.

Now run the interactive spell checker:

```bash
$ spellr-bin --interactive
```

### Interactive spell checking

```bash
$ spellr-bin --interactive
```

You'll be shown each word that's not found in a dictionary, its location
(`path:line:column`), the suggestions, and a prompt:

```
file.rb:1:0 notaword
Did you mean: [1] notwork, [2] nonword
[a]dd, [r]eplace, [s]kip, [h]elp, [^C] to exit:
```

Type `h` for the list of commands:

```
[1]...[n] Replace the word with the numbered suggestion
[a] Add the word to a word list
[r] Replace the word
[R] Replace this and all future instances
[s] Skip the word
[S] Skip this and all future instances
[h] Show this help
[q] Exit spellr
```

Unlike the Ruby original, this port reads a whole line per command rather
than a single keystroke: iyi's prelude reads lines, and a raw single-key
terminal session is not part of it. `r` and `R` ask for the replacement on
the next line. `r candy` also works.

A word added with `a` goes to the project wordlist for the language that
matches the file (`.spellr_wordlists/<language>.txt`).

### Disabling the tokenizer

If the tokenizer finds a word you don't want to add to the wordlist (perhaps
it's an intentional example of a typo, or a non-word string not excluded by
the heuristic), add any kind of comment containing `spellr:disable-line` to
the line:

```ruby
open('mispeled_filename.txt') # spellr:disable-line
```

You can also disable multiple lines by surrounding the offending code with
`spellr:disable` and `spellr:enable`:

```ruby
# spellr:disable
it "Test typo of the: teh" do
  fill_in(field, with: "teh")
end
# spellr:enable
```

If your language supports inline comments you can surround in the same line:

```html
<span><!-- spellr:disable -->nonsenseword<!-- spellr:enable --></span>
```

## Configuration

Spellr's configuration is a `.spellr.yml` file in your project root. It is
combined with the defaults in `spellr/default_config.yml`. There are
top-level keys and per-language keys:

```yml
word_minimum_length: 3 # words shorter than this are ignored
key_minimum_length: 6 # strings shorter than this are not considered keys
key_heuristic_weight: 5 # higher values mean strings are more likely to be keys
excludes:
  - ignore
  - "!files"
  - in/*
  - .gitignore
  - "*.format"
includes:
  - limit to
  - "files*"
  - in/*
  - .gitignore-esque
  - "*.format"
```

Also within this file are language definitions:

```yml
languages:
  english: # this must match the name of the file in wordlists/
    locale: # US, AU, CA, GB, GBs, or GBz
      - US
      - AU
  ruby:
    includes:
      - patterns*
      - "*_here.rb"
      - limit-which-files
      - the/wordlist/**/*
      - /applies_to/
    key: r # the letter used to choose this wordlist interactively
    hashbangs:
      - ruby # a file whose first line contains this matches even without
             # an extension pattern
```

If you want a file to have a file-specific wordlist, e.g. for terms specific
to logstash:

```yml
languages:
  logstash: # this can be anything
    includes:
      - path/to/logstash/file
```

The project wordlist lives at `.spellr_wordlists/<language>.txt`.

## Ignoring the configured patterns

Sometimes you want to spell check something that would usually be ignored,
e.g. `.git/COMMIT_EDITMSG`:

```bash
$ spellr-bin --suppress-file-rules .git/COMMIT_EDITMSG
```

**Note: this still ignores files outside of the current directory.**

## Performance

The compiled binary is much faster than the Ruby 0.12.0 gem on the same
corpus. On the Ruby repository's own 94 files a release build takes about
0.04 s, against 0.20 s for Ruby with `--no-parallel` and 0.22 s with its
parallel worker pool. On 300 synthetic source files it takes about 0.05 s,
against 0.41 s for Ruby sequential and 0.26 s for Ruby's parallel run; on
1,200 synthetic files, about 0.09 s against 1.32 s and 0.46 s. Measured on
macOS arm64 with the page cache warm, iyi 0.22.0, built with `--release`.

The bundled wordlists are embedded as zstd blobs; decoding them costs
about 15 ms at startup, and that is included in the numbers above.

What got it there:

* the bundled wordlists are held as one string plus the byte offset of each
  line, not as 266,000 separate strings; the strings are materialised only
  for suggestions and when a word is added;
* all-ASCII lines scan bytes and never build an array of characters;
* the line scanner is hand-written end to end: urls, keys, hex, escapes and
  the `spellr:` controls are matched by the same byte cursor as words, so
  the regular-expression engine is not run per token;
* a file's first line is read once from a 256-byte prefix, rather than once
  per language that has hashbang patterns; and
* each file is read once, validated as UTF-8, and handed to the tokenizer.

`--parallel` scans files on up to four workers and merges the reports in
file order, so the output is identical to `--no-parallel`. Small trees stay
serial because each worker loads its own wordlists (see `PORTING.md`).

## Development

```bash
$ make test             # iyi test
$ make check            # iyi check spellr.iyi
$ make build            # release binary
$ make embed            # regenerate embedded data after a wordlist change
$ ./spellr-bin --quiet  # the repository checks itself
```

The tests live beside the modules as `*_test.iyi`. `iyi test` runs every
one, half as many at once as there are cores.

`AGENTS.md` has the working notes for agents; `PORTING.md` records the
places where iyi differs from Ruby and what that cost this port.

## Contributing

Bug reports and pull requests are welcome.

## License

The program is available as open source under the terms of the
[MIT License](LICENSE.txt). Wordlists packaged with it have their own
licenses; see them in [wordlists/](wordlists).
