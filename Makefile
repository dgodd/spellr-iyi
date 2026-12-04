IYI ?= iyi

.PHONY: build debug embed test check spellr clean

build:
	$(IYI) build --release spellr.iyi -o spellr-bin

debug:
	$(IYI) build spellr.iyi -o spellr-bin

embed:
	./bin/embed

test:
	$(IYI) test

check:
	$(IYI) check spellr.iyi

spellr: build
	./spellr-bin

clean:
	rm -f spellr-bin spellr-bin.dwarf
