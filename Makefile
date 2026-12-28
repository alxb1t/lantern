# `make check` is the one answer to "is it done". Its steps run in this order, stop at the first red
# one, and change no file in git. A new check is a new target here, added to CHECKS: the quick ones
# come first, the slowest last.
CHECKS := format build tests

.PHONY: check readings engine cost frame pictures-in-log pictures-from-log $(CHECKS)
.NOTPARALLEL:

check: $(CHECKS)

# The format and the lint rules, both: it changes nothing.
# `swift format --in-place --recursive Package.swift Sources Tests` repairs the format.
format:
	swift format lint --strict --recursive Package.swift Sources Tests

build:
	swift build --build-tests -Xswiftc -warnings-as-errors

# Swift takes it for a success when something quits the tests half way, so their last line has to be there.
TESTS_SAID := $(CURDIR)/.build/tests.txt

tests:
	set -o pipefail; swift test --skip-build | tee $(TESTS_SAID)
	@grep -q "Test run with" $(TESTS_SAID) || { echo "The tests have ended before their end"; exit 1; }

# Every value the app will show, read from this Mac and printed: what it is, how it was read, how long it took.
# Of the folders it shows the size of one, .build here: `make readings FOLDER=~/.npm` asks for another.
readings:
	swift run -c release readings $(if $(FOLDER),"$(FOLDER)")

# The engine by itself, with a line for each minute that it records, for each service that begins to fail, for each
# reading of the health, and when its schedule gives way. Ctrl-C ends it, and it goes on with the same
# record the next time. A trial keeps its record away from the app's: `make engine LANTERN_FOLDER=/tmp/trial`.
engine:
	swift run -c release engine

# What the engine costs, held against its limits: it runs by itself for 20 minutes, with a record of its own that is gone
# afterwards. Then the CPU, the memory and what gave way for them. It is red above a limit. `make cost MINUTES=2` is a
# trial, and dearer by the minute: the start costs the most.
cost:
	swift run -c release cost $(MINUTES)

# A frame of the design as a picture, at twice its size: `make frame NAME=load-now.dark` writes
# .build/frames/load-now.dark.png. The frame's size is read from the first line of its own style.
# Chrome is where a cloud session has it, or where a Mac has it. As root, which a cloud session is, it needs
# its sandbox off.
CHROME ?= $(shell test -x /usr/bin/google-chrome && echo /usr/bin/google-chrome || echo "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
CHROME_AS_ROOT := $(shell test "$$(id -u)" = 0 && echo --no-sandbox)
FRAMES := $(CURDIR)/.build/frames
FRAME := docs/design/html/$(NAME).html

frame:
	@test -f "$(FRAME)" || { echo "There is no frame $(FRAME): NAME is a file of docs/design/html, without .html"; exit 1; }
	@mkdir -p $(FRAMES)
	@size=$$(sed -n 's/.*<div style="width: \([0-9]*\)px; height: \([0-9]*\)px.*/\1,\2/p' "$(FRAME)" | head -1); \
	test -n "$$size" || { echo "$(FRAME) does not say its size"; exit 1; }; \
	"$(CHROME)" --headless=new $(CHROME_AS_ROOT) --hide-scrollbars --force-device-scale-factor=2 --window-size=$$size \
		--screenshot="$(FRAMES)/$(NAME).png" "file://$(CURDIR)/$(FRAME)" >/dev/null 2>&1; \
	test -f "$(FRAMES)/$(NAME).png" || { echo "Chrome drew nothing: is it at $(CHROME)?"; exit 1; }
	@echo "$(FRAMES)/$(NAME).png"

# A cloud session has no Mac to draw a picture on, and cannot fetch a file from GitHub's: there the pictures are printed
# into the log of the run, as text. `make pictures-from-log LOG=job.log` turns such a log into pictures again, in
# .build/pictures/.
PICTURES := $(CURDIR)/.build/pictures

pictures-in-log: pictures
	@for picture in $(PICTURES)/*.png; do \
		echo "PICTURE $$(basename "$$picture")"; base64 < "$$picture" | tr -d '\n' | fold -w 4000; echo; echo "PICTURE END"; \
	done

pictures-from-log:
	@mkdir -p $(PICTURES)
	@awk -v folder="$(PICTURES)" '{ sub(/^[^ ]*Z /, ""); sub(/\r$$/, "") } \
		/^PICTURE END$$/ { close(to); to = ""; next } \
		/^PICTURE [a-z0-9.-]+\.png$$/ { to = "base64 -d > \"" folder "/" $$2 "\""; print $$2; next } \
		to { print | to }' "$(LOG)"
