# `make check` is the one answer to "is it done". Its steps run in this order, stop at the first red
# one, and change no file in git. A new check is a new target here, added to CHECKS: the quick ones
# come first, the slowest last.
CHECKS := toolchain format build tests

.PHONY: check check-screen app version dmg uninstall trial readings disk engine cost cost-app peak frame pictures readme-pictures pictures-in-log pictures-from-log $(CHECKS)
.NOTPARALLEL:

# What make starts below a shell for Intel runs translated, and system_profiler then answers as an Intel Mac: the battery
# would read `not available`. So make stops there, before any recipe (plan 13, R11-4). The app itself was still built for
# arm64 there, on GitHub's Mac. Only a translated program reads 1 here: where there is no such key or no sysctl, as on
# Linux, make goes on.
ifeq ($(shell sysctl -n sysctl.proc_translated 2> /dev/null),1)
$(error start make from a native shell: arch -arm64 make $(or $(MAKECMDGOALS),check))
endif

# The folder of the package may have a space in its name, and so may any folder above it: in a recipe, a path that
# begins with $(CURDIR) stands in quotes (plan 13, R11-5). GitHub runs in a folder with a space.

check: $(CHECKS)

# The Xcode that `make check` is held to stands in .xcode-version, and the workflow takes its Xcode from there (plan 13,
# D10). The lint and the warnings change with the toolchain, so another Xcode in use is said, in one line and not as an
# error. Where there is no Xcode, nothing is said.
toolchain:
	@used=$$(xcodebuild -version 2> /dev/null | head -n 1); held="Xcode $$(cat .xcode-version)"; \
	[ -z "$$used" ] || [ "$$used" = "$$held" ] || \
		echo "note: $$used is in use, and make check is held to $$held (.xcode-version)"

# The format and the lint rules, both: it changes nothing.
# `swift format --in-place --recursive Package.swift Sources Tests` repairs the format.
format:
	swift format lint --strict --recursive Package.swift Sources Tests

# Whoever builds after it with the same words uses what is there.
STRICT := -Xswiftc -warnings-as-errors

build:
	swift build --build-tests $(STRICT)

# The tests run in two steps: all but the suite `OnScreen`, the window tests, and then that suite alone. AppKit may stop
# the loop of the main thread, and what runs after that runs inside an exit: so that can touch window tests only. The
# pattern names the target and the suite, for `OnScreen` alone is also a part of the names of other tests. The second
# step runs also after a red first one, so that one run says all that is red.
#
# Swift takes it for a success when something quits the tests half way. Each of the two test targets runs by itself, so
# there have to be as many last lines as first ones, over both steps. A step that runs no test is red too: a pattern that
# matches nothing would else be a success. So are fewer runs with a test than are due: the first step of `tests` runs
# both test targets, and should one of them be lost, all else would hold. And so is any line that begins with `error:`.
SCREEN := ^LanternLookTests\.OnScreen/
TESTS_SAID := $(CURDIR)/.build/tests.txt

# They take under 4 minutes on GitHub's Mac. A run that hangs says nothing of itself, for no limit of a test ends one that
# holds its thread: past this many seconds the stack of each thread is printed, and the run is ended and is red. That
# holds for each step.
TESTS_LIMIT := 600

# The steps, as words of `swift test` that go before the pattern, what is set for their runs alone, and how many runs
# with a test are due over all of them. `once` is one run with its limit: the sleep is ended with the run, and only a
# sleep that has run its time goes on to say that they hang.
define RUN_TESTS
@set -o pipefail; \
once() { \
	env $(2) swift test --skip-build $$1 '$(SCREEN)' & run=$$!; \
	{ sleep $(TESTS_LIMIT) > /dev/null 2>&1 && { \
		echo "error: the tests hang: they are not over after $(TESTS_LIMIT) seconds, and stand here:"; \
		for tests in $$(pgrep -P $$run); do sample $$tests 1 -mayDie 2>&1; kill -9 $$tests; done; kill $$run; }; } & watch=$$!; \
	ended=0; wait $$run || ended=$$?; \
	pkill -P $$watch; kill $$watch 2> /dev/null; return $$ended; \
}; \
: > "$(TESTS_SAID)"; red=0; \
for step in $(1); do \
	before=$$(grep -c "Test run with [1-9]" "$(TESTS_SAID)"); \
	once $$step | tee -a "$(TESTS_SAID)" || red=1; \
	[ $$(grep -c "Test run with [1-9]" "$(TESTS_SAID)") -gt $$before ] || \
		{ echo "error: no test has run with $$step"; red=1; }; \
done; \
exit $$red
@! grep -q "^error:" "$(TESTS_SAID)" || { echo "error: the tests have said an error, above"; exit 1; }
@began=$$(grep -c "Test run started" "$(TESTS_SAID)"); ended=$$(grep -c "Test run with" "$(TESTS_SAID)"); \
[ "$$ended" -gt 0 ] && [ "$$began" = "$$ended" ] || \
	{ echo "error: the tests have ended before their end: $$began began, $$ended ended"; exit 1; }
@runs=$$(grep -c "Test run with [1-9]" "$(TESTS_SAID)"); [ "$$runs" -ge $(3) ] || \
	{ echo "error: tests have run in $$runs runs, and $(3) are due: a test target is lost"; exit 1; }
endef

# Three runs: the two test targets in the first step, and the window tests in the second.
tests:
	$(call RUN_TESTS,--skip --filter,,3)

# The window tests on the Mac that it is typed on, where `make check` leaves them out (plan 13, D8): they run only where
# `CI` is set, and here it is set for their run alone. No part of `check`.
check-screen: build
	@echo "Windows will open on this Mac and take the keyboard for some minutes: do not type until they are done."
	$(call RUN_TESTS,--filter,CI=1,1)

# The folder of the design: the icon of the app, and the frames.
DESIGN := design

# Lantern.app, put together in .build/ and signed for this Mac alone. Nothing here installs it. A trial has an
# identifier and a place of its own, so that macOS never takes it for the app of the operator.
# Its program has to be for Apple silicon, `arm64`, which is asked of the program itself.
# It is signed with the hardened runtime and no entitlement, so that no other program's code is loaded into it with the
# folders that the user has allowed it to read (plan 11, D2). The signature is read back.
BUNDLE_ID := io.github.alxb1t.lantern
IN := .build
BUNDLE := $(IN)/Lantern.app
APP_ICON := $(DESIGN)/icons/app-icon-alone-1024.png

# The app links no code that only a command line program runs: that lies in LanternTools (plan 17). `make app` asks the
# program of the bundle with the shell function `holds_no_tools`, which reads the lines of `nm` from a file or from its
# standard input. It is red for a name of the module LanternTools, and for one of the loop or of the report of `make
# peak`, wherever those lie. Swift writes a word of a name once, and then a letter for it: what the tools add to a type
# of LanternKit bears `0A5Tools`, and not `12LanternTools`. A program without its names would pass by all that, so it is
# red too when it does not name the app's own `AppEngine`. The test of `HoldsNoToolsTests` runs this line.
HOLDS_NO_TOOLS = holds_no_tools() { names=$$(cat "$$@") || return 1; found=$$(printf '%s\n' "$$names" | grep -E '12LanternTools|0[a-zA-Z]5Tools|8BusyLoop|10PeakReport' | head -n 5); [ -z "$$found" ] || { echo "error: the app holds code of the command line programs, such as:"; printf '%s\n' "$$found"; return 1; }; [ "$$(printf '%s\n' "$$names" | grep -c 9AppEngine)" -gt 0 ] || { echo "error: the names are stripped: the program names no AppEngine, so nothing can be said of what it holds"; return 1; }; }

# The commit that the bundle was built from is written into it as `LanternCommit`, before it is signed: the short hash,
# with `+` after it when the tree had changes. Without git, or outside a repo, the key is left out (plan 13, D4).
app:
	swift build -c release --product app
	rm -rf "$(BUNDLE)"
	mkdir -p "$(BUNDLE)/Contents/MacOS" "$(BUNDLE)/Contents/Resources"
	cp "$$(swift build -c release --show-bin-path)/app" "$(BUNDLE)/Contents/MacOS/Lantern"
	@archs=$$(lipo -archs "$(BUNDLE)/Contents/MacOS/Lantern"); echo " $$archs " | grep -q " arm64 " || \
		{ echo "error: the program is not for arm64: lipo names \"$$archs\""; exit 1; }
	@names=$$(nm "$(BUNDLE)/Contents/MacOS/Lantern") || { echo "error: nm cannot read the program"; exit 1; }; \
	$(HOLDS_NO_TOOLS); printf '%s\n' "$$names" | holds_no_tools
	cp Sources/app/Info.plist "$(BUNDLE)/Contents/Info.plist"
	plutil -replace CFBundleIdentifier -string "$(BUNDLE_ID)" "$(BUNDLE)/Contents/Info.plist"
	@if [ -e .git ] && commit=$$(git rev-parse --short HEAD 2> /dev/null); then \
		changes=$$(git status --porcelain --untracked-files=normal) && [ -z "$$changes" ] || commit="$$commit+"; \
		plutil -replace LanternCommit -string "$$commit" "$(BUNDLE)/Contents/Info.plist"; \
	fi
	plutil -lint "$(BUNDLE)/Contents/Info.plist"
	@set -e; folder=$$(mktemp -d "$(CURDIR)/.build/icon.XXXXXX"); trap 'rm -rf "$$folder"' EXIT; \
	mkdir "$$folder/Lantern.iconset"; \
	for points in 16 32 128 256 512; do \
		sips -z $$points $$points "$(APP_ICON)" \
			--out "$$folder/Lantern.iconset/icon_$${points}x$${points}.png" >/dev/null; \
		sips -z $$((points * 2)) $$((points * 2)) "$(APP_ICON)" \
			--out "$$folder/Lantern.iconset/icon_$${points}x$${points}@2x.png" >/dev/null; \
	done; \
	iconutil --convert icns --output "$(BUNDLE)/Contents/Resources/Lantern.icns" "$$folder/Lantern.iconset"
	codesign --force --options runtime --sign - "$(BUNDLE)"
	codesign --verify --strict --verbose=2 "$(BUNDLE)"
	@signed=$$(codesign -dv "$(BUNDLE)" 2>&1); echo "$$signed" | grep "flags=" || true; \
	echo "$$signed" | grep -q '^CodeDirectory .*flags=0x[0-9a-f]*([a-z,-]*runtime[,)]' || \
		{ echo "error: the signature does not name the hardened runtime"; exit 1; }
	@echo "$(CURDIR)/$(BUNDLE)"

# The version stands once, in Sources/app/Info.plist (plan 13, D3). It is read only when a recipe asks for it: where
# there is no `plutil`, as on Linux, every other target goes on.
VERSION = $(shell plutil -extract CFBundleShortVersionString raw -o - Sources/app/Info.plist)

version:
	@version="$(VERSION)"; [ -n "$$version" ] && echo "$$version" || \
		{ echo "error: the version cannot be read from Sources/app/Info.plist"; exit 1; }

# Takes Lantern off this Mac (README, *Remove*): the app in Applications, its data folder with the record and the
# settings, and the preferences that macOS keeps for it. It removes what has these names and nothing else, and says each
# thing that it removed. It ends no program: while Lantern runs it stops, and says how to quit it. What the user allowed
# stays in System Settings. It is the user's to run, and never a session's. A test gives it names in a folder of its
# own; a name that is not Lantern's is refused.
UNINSTALL_APP ?= /Applications/Lantern.app
UNINSTALL_DATA ?= $(HOME)/Library/Application Support/io.github.alxb1t.lantern
UNINSTALL_DOMAIN ?= io.github.alxb1t.lantern
UNINSTALL_PROGRAM ?= Lantern

uninstall:
	@app="$(UNINSTALL_APP)"; data="$(UNINSTALL_DATA)"; domain="$(UNINSTALL_DOMAIN)"; \
	case "$$app" in */Lantern.app) ;; *) echo "error: $$app is no Lantern.app"; exit 1;; esac; \
	case "$$data" in */io.github.alxb1t.lantern) ;; *) echo "error: $$data is not the data folder of Lantern"; exit 1;; esac; \
	if pgrep -x "$(UNINSTALL_PROGRAM)" > /dev/null; then \
		echo "Lantern runs, and this ends no program. Switch off Start at login in its settings, then Quit Lantern with a right-click on the lantern, and run this again."; \
		exit 1; \
	fi; \
	removed=0; \
	for path in "$$app" "$$data"; do \
		[ -e "$$path" ] || continue; \
		rm -rf "$$path" || { echo "error: $$path could not be removed"; exit 1; }; \
		echo "removed $$path"; removed=1; \
	done; \
	if defaults read "$$domain" > /dev/null 2>&1; then \
		defaults delete "$$domain" && echo "removed the preferences of $$domain" && removed=1; \
	fi; \
	[ $$removed = 1 ] || echo "Nothing of Lantern is on this Mac."; \
	echo "What you allowed stays in System Settings: under Notifications, under Privacy & Security, and under General, Login Items & Extensions."

# The disk image of a release, .build/Lantern-<version>.dmg: the bundle of `make app` and a link to /Applications, and
# nothing else (plan 13, D5). The image is not signed. It is made in a folder of its own under .build/ and attached
# there, read-only and out of sight, to look into it. It gets its name in .build/ only when all is right. It is taken
# off again however the recipe ends, and the recipe is red when something stays mounted. `hdiutil create` fails now and
# then on GitHub's Mac with `Resource busy`: it has three tries.
dmg: app
	@version="$(VERSION)"; [ -n "$$version" ] || { echo "error: the version cannot be read"; exit 1; }; \
	image="$(CURDIR)/.build/Lantern-$$version.dmg"; rm -f "$$image"; \
	folder=; mount_point=; \
	mounted() { mount | grep -q -F " on $$mount_point ("; }; \
	detach() { \
		mounted || return 0; \
		hdiutil detach "$$mount_point" && return 0; \
		sleep 2; hdiutil detach "$$mount_point" && return 0; \
		hdiutil detach "$$mount_point" -force; \
	}; \
	ends() { \
		status=$$?; \
		[ -z "$$folder" ] || rm -rf "$$folder/image"; \
		if [ -n "$$mount_point" ]; then \
			detach; \
			if mounted; then echo "error: the image is still mounted at $$mount_point"; exit 1; fi; \
		fi; \
		[ -z "$$folder" ] || rm -rf "$$folder"; \
		exit $$status; \
	}; \
	trap 'exit 1' HUP INT TERM; trap ends EXIT; \
	folder=$$(mktemp -d "$(CURDIR)/.build/dmg.XXXXXX") || exit 1; \
	mkdir "$$folder/image" "$$folder/mount" || exit 1; \
	mount_point=$$(cd "$$folder/mount" && pwd -P) || exit 1; \
	ditto "$(BUNDLE)" "$$folder/image/Lantern.app" && ln -s /Applications "$$folder/image/Applications" || exit 1; \
	made="$$folder/Lantern.dmg"; try=1; \
	until hdiutil create -volname Lantern -srcfolder "$$folder/image" -fs HFS+ -format UDZO -ov "$$made"; do \
		[ $$try -lt 3 ] || { echo "error: hdiutil create has failed 3 times"; exit 1; }; \
		echo "hdiutil create has failed, try $$try of 3: it tries again in 5 seconds"; \
		try=$$((try + 1)); sleep 5; \
	done; \
	hdiutil verify "$$made" || exit 1; \
	hdiutil attach "$$made" -readonly -nobrowse -noautoopen -mountpoint "$$mount_point" || exit 1; \
	mounted || { echo "error: the image is not mounted at $$mount_point"; hdiutil detach "$$mount_point"; exit 1; }; \
	names=$$(LC_ALL=C ls -A "$$mount_point"); \
	[ "$$names" = "$$(printf 'Applications\nLantern.app')" ] || \
		{ echo "error: the image holds not just Lantern.app and Applications, but:"; echo "$$names"; exit 1; }; \
	[ "$$(readlink "$$mount_point/Applications")" = /Applications ] || \
		{ echo "error: Applications in the image is no link to /Applications"; exit 1; }; \
	codesign --verify --strict --verbose=2 "$$mount_point/Lantern.app" || \
		{ echo "error: the signature of the app in the image does not hold"; exit 1; }; \
	for key in CFBundleShortVersionString CFBundleVersion; do \
		said=$$(plutil -extract $$key raw -o - "$$mount_point/Lantern.app/Contents/Info.plist"); \
		[ "$$said" = "$$version" ] || \
			{ echo "error: $$key of the app in the image is \"$$said\", not $$version"; exit 1; }; \
	done; \
	detach; \
	! mounted || exit 1; \
	mv "$$made" "$$image" || exit 1; \
	echo "size: $$(wc -c < "$$image" | tr -d ' ') bytes"; \
	sum=$$(shasum -a 256 "$$image") || exit 1; echo "SHA-256: $${sum%% *}"; \
	echo "$$image"

# The bundle that `trial` and `cost-app` put together. Both remove it when they end, however they end (plan 13, R11-7):
# left there, it could be opened by hand. The path is written out, so that no empty variable can widen what is removed.
TRIAL_APP := .build/trial/Lantern.app
BUILD_TRIAL_APP = trap 'rm -rf "$(TRIAL_APP)"; exit 1' HUP INT TERM; \
	"$(MAKE)" app BUNDLE_ID=$(BUNDLE_ID).trial IN=.build/trial || { rm -rf "$(TRIAL_APP)"; exit 1; }

# The shell function `shows`, which `trial` and `cost-app` wait with: whether the file of what the app says has a line
# of its icon that shows a load. That is one that begins `Lantern, `, but for the one without data, marked or not: a
# trial waits for no single word of the label (plan 13, D15). The test of `TrialWaitTests` runs this line.
SHOWS_LOAD = shows() { grep -v -x -e 'Lantern, no data yet' -e 'Lantern, no data yet, warning' "$$1" | grep -q '^Lantern, '; }

# First it starts the app as somebody would who opens the trial's bundle by hand, without a folder of its own: that one
# ends at once, with exit code 1 and the words that say why, and makes no data folder (D13). So that it could not reach
# the user's even if it did not end there, it is given an empty home folder.
# Then it starts the app from the build folder, with a record of its own, and waits until its icon shows the load of this
# Mac. Then it starts it a second time, with the folder of the first: that one finds the lock held, ends by itself with its
# own words, and the first opens its window, which nobody sees. What it proves of the second: that it ended at the lock,
# before anything of the record is opened, and that it left no file that is not the first's. The first writes its record
# all the time, so the record itself can show nothing of it.
# Then ten copies take over, one after the other: the one that runs is ended as macOS would, and at once the next is
# started on the same folder, while that one is ending. Each has to show the load: it has the lock and the record then
# (plan 12, D4). At last the tenth is ended. For a few seconds a second lantern stands in the menu bar.
# Each copy writes its words into a file of its own, so that one that is ending cannot speak for the next.
# Before all that it holds the two version keys of the bundle against those of Sources/app/Info.plist.
# The bundle is gone at the end, and the last line is red when it is not.
trial:
	@$(BUILD_TRIAL_APP)
	@lantern=; second=; next=; folder=; \
	trap 'exit 1' HUP INT TERM; \
	trap 'kill -9 $$lantern $$second $$next 2>/dev/null; rm -rf "$$folder" "$(TRIAL_APP)"' EXIT; \
	for key in CFBundleShortVersionString CFBundleVersion; do \
		built=$$(plutil -extract $$key raw -o - "$(TRIAL_APP)/Contents/Info.plist"); \
		[ -n "$$built" ] && [ "$$built" = "$$(plutil -extract $$key raw -o - Sources/app/Info.plist)" ] || \
			{ echo "$$key of the bundle is \"$$built\", not that of Sources/app/Info.plist"; exit 1; }; \
	done; \
	commit=$$(plutil -extract LanternCommit raw -o - "$(TRIAL_APP)/Contents/Info.plist" 2> /dev/null) || commit=none; \
	echo "The bundle says version $$built, commit $$commit"; \
	folder=$$(mktemp -d "$(CURDIR)/.build/trial/record.XXXXXX"); said="$$folder/said.txt"; data="$$folder/data"; \
	app="$(TRIAL_APP)/Contents/MacOS/Lantern"; export LANTERN_UNSEEN=1; \
	$(SHOWS_LOAD); \
	ends() { left=300; while kill -0 $$1 2>/dev/null; do \
		[ $$left -gt 0 ] || return 1; sleep 0.1; left=$$((left - 1)); done; }; \
	refused="$$folder/refused.txt"; \
	env -u LANTERN_FOLDER CFFIXED_USER_HOME="$$folder/home" "$$app" 2> "$$refused" & lantern=$$!; \
	ends $$lantern || { cat "$$refused"; echo "A trial without a folder of its own does not end"; exit 1; }; \
	status=0; wait $$lantern || status=$$?; lantern=; cat "$$refused"; \
	[ $$status = 1 ] && grep -q "needs a folder of its own" "$$refused" || \
		{ echo "A trial without a folder of its own is not refused: exit $$status"; exit 1; }; \
	[ ! -e "$$folder/home/Library/Application Support/$(BUNDLE_ID)" ] || \
		{ echo "A trial that is refused has made a data folder"; exit 1; }; \
	LANTERN_FOLDER="$$data" "$$app" 2> "$$said" & lantern=$$!; \
	tenths=0; until shows "$$said" || [ $$tenths -ge 600 ]; do sleep 0.1; tenths=$$((tenths + 1)); done; \
	shows "$$said" || { cat "$$said"; echo "The icon shows no load after a minute"; exit 1; }; \
	echo "The load was there after about $$((tenths / 10)) seconds"; \
	LANTERN_FOLDER="$$data" "$$app" 2> "$$folder/second.txt" & second=$$!; \
	tenths=0; while kill -0 $$second 2>/dev/null; do \
		[ $$tenths -lt 300 ] || { kill -9 $$second; echo "The second start does not end"; exit 1; }; \
		sleep 0.1; tenths=$$((tenths + 1)); \
	done; \
	wait $$second || { status=$$?; cat "$$folder/second.txt"; \
		echo "The second start has ended with an error: $$status"; exit 1; }; \
	second=; cat "$$folder/second.txt"; \
	grep -q -x "Lantern runs already, and opens its window" "$$folder/second.txt" || \
		{ echo "The second start does not say that the app runs"; exit 1; }; \
	kill -0 $$lantern 2>/dev/null || { echo "The first has ended with the second"; exit 1; }; \
	opened() { grep -q "The window shows Load" "$$said"; }; \
	tenths=0; until opened || [ $$tenths -ge 100 ]; do sleep 0.1; tenths=$$((tenths + 1)); done; \
	cat "$$said"; \
	opened || { echo "The first has not opened its window"; exit 1; }; \
	words="$$said"; turn=1; while [ $$turn -le 10 ]; do \
		after="$$folder/copy$$turn.txt"; \
		kill -TERM $$lantern; \
		LANTERN_FOLDER="$$data" "$$app" 2> "$$after" & next=$$!; \
		tenths=0; until shows "$$after" || [ $$tenths -ge 300 ] || ! kill -0 $$next 2>/dev/null \
			|| grep -q "The engine does not run" "$$after"; do sleep 0.1; tenths=$$((tenths + 1)); done; \
		shows "$$after" || { cat "$$after"; \
			echo "Copy $$turn of 10, started while the one before was ending, shows no load"; exit 1; }; \
		ends $$lantern || { cat "$$words"; echo "The app does not end"; exit 1; }; \
		wait $$lantern || { status=$$?; cat "$$words"; echo "The app has ended with an error: $$status"; exit 1; }; \
		lantern=$$next; next=; words="$$after"; turn=$$((turn + 1)); \
	done; \
	echo "Ten copies took over, and each showed the load"; \
	kill -TERM $$lantern; \
	ends $$lantern || { cat "$$words"; echo "The app does not end"; exit 1; }; \
	wait $$lantern || { status=$$?; cat "$$words"; echo "The app has ended with an error: $$status"; exit 1; }; \
	test -s "$$data/lantern.db" || { echo "The app has kept no record"; exit 1; }; \
	test -f "$$data/lock" || { echo "The app has taken no lock"; exit 1; }; \
	others=$$(ls -A "$$data" | grep -v -x -E 'lock|lantern\.db(-wal|-shm|-journal)?|settings\.json|window\.json' || true); \
	[ -z "$$others" ] || { echo "The data folder holds what is not Lantern's: $$others"; exit 1; }; \
	echo "The app has ended in order"
	@[ ! -e "$(TRIAL_APP)" ] || { echo "The trial has left its bundle: $(TRIAL_APP)"; exit 1; }

# Every value the app shows, read from this Mac and printed: what it is, how it was read, how long it took.
# Of the folders it shows the size of one, .build here: `make readings FOLDER=~/.npm` asks for another.
readings:
	swift run -c release readings $(if $(FOLDER),"$(FOLDER)")

# The known places that macOS does not guard, ~/.cache, ~/.npm, ~/go/pkg/mod and ~/.ollama/models, scanned at the
# lowest priority: the size of each, when it was last used, and what the scan cost. Then, not beside it, `du -sk` reads
# each that was there, and the two sizes are set against each other. It is red above 5%. It writes only into .build/.
DISK := .build/disk

disk:
	@mkdir -p "$(DISK)"
	swift run -c release disk "$(DISK)/scanned.txt"
	@echo; : > "$(DISK)/du.txt"; cut -f 2- "$(DISK)/scanned.txt" | while IFS= read -r path; do \
		du -sk "$$path" >> "$(DISK)/du.txt" || true; \
	done
	@swift run -c release disk --against "$(DISK)/scanned.txt" "$(DISK)/du.txt"

# The engine by itself, with a line for each minute that it records, for each service that begins to fail, for each
# reading of the health, and when its schedule gives way. Ctrl-C ends it, and it goes on with the same
# record the next time. It keeps its record in .build/engine/: `make engine LANTERN_FOLDER=…` names another folder by
# its full path, the app's own too (plan 13, D14).
engine:
	LANTERN_FOLDER="$${LANTERN_FOLDER-$(CURDIR)/.build/engine}" swift run -c release engine

# What the engine costs, held against its limits: it runs by itself for 20 minutes, with a record of its own that is gone
# afterwards. Then the CPU, the memory and what gave way for them. It is red above a limit. `make cost MINUTES=2` is a
# trial, and dearer by the minute: the start costs the most.
cost:
	swift run -c release cost $(MINUTES)

# The same for the finished app: the bundle of a trial, with a record of its own, runs for 20 minutes without a window,
# and the CPU time of it and of the tools it has started, and its memory, are read by its number. It is red above a
# limit, and it stops only the app that it has started, however it ends. Its record stays in .build/trial/, and its
# bundle does not.
# `make cost-app MINUTES=2` is a trial. For that long a second lantern stands in the menu bar.
# `make cost-app WINDOW=1` measures it with its window open (plan 12, D16): once the load is there the app is started a
# second time, as `make trial` does, and the first opens its window, which nobody sees. It is red only above the limit
# of the memory with a window, and when the window was not opened, for then nothing of a window was measured. What the
# app said is in said.txt beside its record. Only `WINDOW=1` counts: `screen` sets a WINDOW of its own.
cost-app:
	swift build -c release --product cost
	@$(BUILD_TRIAL_APP)
	@lantern=; second=; \
	trap '[ -z "$$lantern$$second" ] || kill -9 $$lantern $$second 2>/dev/null; rm -rf "$(TRIAL_APP)"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	folder=$$(mktemp -d "$(CURDIR)/.build/trial/record.XXXXXX"); said="$$folder/said.txt"; \
	cost="$$(swift build -c release --show-bin-path)/cost"; app="$(TRIAL_APP)/Contents/MacOS/Lantern"; \
	export LANTERN_UNSEEN=1; \
	LANTERN_FOLDER="$$folder/data" "$$app" 2> "$$said" & lantern=$$!; \
	if [ "$(WINDOW)" = 1 ]; then \
		$(SHOWS_LOAD); \
		tenths=0; until shows "$$said" || [ $$tenths -ge 600 ]; do sleep 0.1; tenths=$$((tenths + 1)); done; \
		shows "$$said" || { cat "$$said"; echo "The icon shows no load after a minute"; exit 1; }; \
		LANTERN_FOLDER="$$folder/data" "$$app" 2> "$$folder/second.txt" & second=$$!; \
		tenths=0; while kill -0 $$second 2>/dev/null; do \
			[ $$tenths -lt 300 ] || { echo "The second start does not end"; exit 1; }; \
			sleep 0.1; tenths=$$((tenths + 1)); \
		done; \
		wait $$second || { cat "$$folder/second.txt"; echo "The second start has ended with an error"; exit 1; }; \
		second=; \
		opened() { grep -q "The window shows " "$$said"; }; \
		tenths=0; until opened || [ $$tenths -ge 100 ]; do sleep 0.1; tenths=$$((tenths + 1)); done; \
		opened || { cat "$$said" "$$folder/second.txt"; \
			echo "The app has not opened its window, so there is nothing of a window to measure"; exit 1; }; \
		echo "The window is open. What the app says: $$said"; \
	fi; \
	"$$cost" --process $$lantern $(if $(filter 1,$(WINDOW)),--window) $(MINUTES) || { tail -n 5 "$$said"; exit 1; }; \
	test -s "$$folder/data/lantern.db" || { echo "The app has kept no record, so what it cost says nothing"; exit 1; }

# A real peak on this Mac, printed with its processes: busy loops, a quarter more than the load above which the Mac is
# overloaded (163 on 10 cores), run for 4 minutes, with an engine of its own that keeps its record in a folder that is gone afterwards.
# It needs mains power, and does not start on battery. It takes about 10 minutes, and Ctrl-C ends it with all its loops.
# It is red when no peak came, when more than one did, or when `peak` is not the first of the list.
# `make peak LOOPS=20` starts another number of them.
peak:
	swift run -c release peak $(LOOPS)

# A frame of the design as a picture, at twice its size: `make frame NAME=load-now.dark` writes
# .build/frames/load-now.dark.png. The frame's size is read from the first line of its own style.
# Chrome is where a cloud session has it, or where a Mac has it. As root, which a cloud session is, it needs
# its sandbox off. It gets a profile folder of its own, beside the pictures: without one it writes in its usual folders,
# outside .build/, and opens connections of its own (plan 11, D14). The frame is given to it as an address: there a
# space, `%`, `#` and `?` of the folder's name are written as `%20`, `%25`, `%23` and `%3F`.
CHROME ?= $(shell test -x /usr/bin/google-chrome && echo /usr/bin/google-chrome || echo "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
CHROME_AS_ROOT := $(shell test "$$(id -u)" = 0 && echo --no-sandbox)
FRAMES := $(CURDIR)/.build/frames
FRAME := $(DESIGN)/html/$(NAME).html

frame:
	@test -f "$(FRAME)" || { echo "There is no frame $(FRAME): NAME is a file of $(DESIGN)/html, without .html"; exit 1; }
	@mkdir -p "$(FRAMES)"
	@page=$$(printf '%s' "$(CURDIR)/$(FRAME)" | sed -e 's/%/%25/g' -e 's/ /%20/g' -e 's/#/%23/g' -e 's/?/%3F/g'); \
	size=$$(sed -n 's/.*<div style="width: \([0-9]*\)px; height: \([0-9]*\)px.*/\1,\2/p' "$(FRAME)" | head -1); \
	test -n "$$size" || { echo "$(FRAME) does not say its size"; exit 1; }; \
	"$(CHROME)" --headless=new $(CHROME_AS_ROOT) --user-data-dir="$(FRAMES)/.chrome" --no-first-run \
		--disable-background-networking --hide-scrollbars --force-device-scale-factor=2 --window-size=$$size \
		--screenshot="$(FRAMES)/$(NAME).png" "file://$$page" >/dev/null 2>&1; \
	test -f "$(FRAMES)/$(NAME).png" || { echo "Chrome drew nothing: is it at $(CHROME)?"; exit 1; }
	@echo "$(FRAMES)/$(NAME).png"

# A cloud session has no Mac to draw a picture on, and cannot fetch a file from GitHub's: there the pictures are printed
# into the log of the run, as text. `make pictures-from-log LOG=job.log` turns such a log into pictures again, in
# .build/pictures/.
#
# `make pictures` draws them: each screen that is built, at twice its size and under the name of its frame. No window
# appears. It is no part of `make check`: a person or an agent compares them with the frames.
PICTURES := $(CURDIR)/.build/pictures

pictures:
	@mkdir -p "$(PICTURES)"
	@rm -f "$(PICTURES)"/*.png
	swift run $(STRICT) pictures "$(PICTURES)"

# The pictures that README.md shows are screenshots, taken into the repo: each screen in the app's own window, on the
# screen and in front, with the sample data of the pretend Mac, as macOS shows it there. For some seconds windows open
# and a second lantern stands in the menu bar. macOS asks once whether the program that started make may record the
# screen: that is for the person at the Mac to answer, and a session does not run this for them where it is refused.
# It is red when one of them is not taken. `theReadmeShowsThePicturesThatTheMakefileLists` holds the list to the folder
# and the README.
README_PICTURES := popover-normal.dark load-now.dark hogs-services.dark disk-scanned.dark health-now.dark

readme-pictures:
	@mkdir -p "$(CURDIR)/docs/pictures"
	swift run $(STRICT) pictures --screenshots "$(CURDIR)/docs/pictures" $(README_PICTURES)

pictures-in-log: pictures
	@for picture in "$(PICTURES)"/*.png; do \
		echo "PICTURE $$(basename "$$picture")"; base64 < "$$picture" | tr -d '\n' | fold -w 4000; echo; echo "PICTURE END"; \
	done

# awk hands each picture to a shell of its own. The folder reaches that shell as a variable, so that no character of
# its name is read as a part of the command.
pictures-from-log:
	@mkdir -p "$(PICTURES)"
	@pictures="$(PICTURES)" awk '{ sub(/^[^ ]*Z /, ""); sub(/\r$$/, "") } \
		/^PICTURE END$$/ { close(to); to = ""; next } \
		/^PICTURE [a-z0-9.-]+\.png$$/ { to = "base64 -d > \"$$pictures/" $$2 "\""; print $$2; next } \
		to { print | to }' "$(LOG)"
