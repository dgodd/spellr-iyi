# v0.12.1

- Fix the Docker build: include the embedded wordlists and install a linker in
  the build stage

# v0.12.0

- Port robotdana/spellr 0.12.0 to iyi 0.22.0
- Check files in parallel across four workers
- Embed the wordlists and classifier data in the binary

This changelog covers the iyi implementation only; the Ruby gem's history is
at <https://github.com/robotdana/spellr/blob/main/CHANGELOG.md>.
