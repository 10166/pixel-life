CONFIG ?= release
COUNT ?= 100
START ?= 0
JOBS ?= 0
FRAMES ?= 300
BIN = $(shell swift build -c $(CONFIG) --show-bin-path)
CHECK = "$(BIN)/PixelCheck"
APP = build/一寸文明.app
UNIVERSAL = --arch arm64 --arch x86_64 --scratch-path .build/Universal
DIAGNOSTICS = smoke stress weather effects preview screening profile contrast lens guide journey soak standard calamities radio radio-lens

.PHONY: app run lab compile test unit sweep epochs storms homelands signals continuity gallery bench compare icon project check-project verify \
        ownership launch-check universal release film stories last-light media highlights report source dmg dmg-existing check-dmg sign-update check-update check-live-update check-saves check-radio check-natural check-pace $(DIAGNOSTICS)

app: compile
	bash Scripts/package.sh $(CONFIG)

compile:
	swift build -c $(CONFIG)

run: app
	open -g "$(APP)"

lab: app
	open -n "$(APP)" --args --lab-window

test: compile
	$(CHECK) --test

unit:
	bash Scripts/check-swift.sh

sweep: compile
	$(CHECK) --sweep $(COUNT)

epochs:
	swift run -c release EpochCheck "$(COUNT)" "$(START)" "$(JOBS)"

storms:
	swift run -c release StormCheck "$(COUNT)" "$(START)" "$(JOBS)"

homelands: compile
	"$(BIN)/StormCheck" --homelands "$(COUNT)" "$(START)" "$(JOBS)"

signals: compile
	"$(BIN)/StormCheck" --radio "$(COUNT)" "$(START)" "$(JOBS)"

gallery: compile
	$(CHECK) --gallery build/Gallery

highlights: compile
	"$(BIN)/InstallerArt" --highlights

media: gallery preview highlights
	bash Scripts/media.sh

film: compile
	$(CHECK) --film

last-light: compile
	$(CHECK) --last-light

stories: compile
	$(CHECK) --stories

bench: compile
	$(CHECK) --bench $(FRAMES)

compare: compile
	$(CHECK) --compare 4320

check-radio: app
	bash Scripts/check-radio.sh

check-natural: app
	python3 -B Scripts/check-natural.py

check-pace: .build/check-pace
	.build/check-pace

.build/check-pace: Scripts/check-pace.swift $(wildcard Sources/WorldCore/[!._]*.swift) Makefile
	mkdir -p .build
	xcrun swiftc -O -whole-module-optimization -swift-version 6 -parse-as-library Sources/WorldCore/[!._]*.swift Scripts/check-pace.swift -o $@

continuity:
	mkdir -p .build
	xcrun swiftc -O -whole-module-optimization -swift-version 6 -parse-as-library Sources/WorldCore/[!._]*.swift Scripts/check-continuity.swift -o .build/check-continuity
	.build/check-continuity "$(COUNT)" "$(START)" "$(JOBS)"

check-saves:
	mkdir -p .build
	xcrun swiftc -O -whole-module-optimization -swift-version 6 -parse-as-library Sources/WorldCore/[!._]*.swift Scripts/check-saves.swift -o .build/check-saves
	.build/check-saves

icon: compile
	$(CHECK) --icon
	iconutil -c icns .build/AppIcon.iconset -o Resources/AppIcon.icns

project:
	python3 Scripts/stories.py
	python3 Scripts/project.py

check-project:
	python3 Scripts/stories.py --check
	python3 Scripts/project.py --check
	plutil -lint PixelLife.xcodeproj/project.pbxproj Resources/Info.plist
	xmllint --noout PixelLife.xcodeproj/xcshareddata/xcschemes/PixelLife.xcscheme

launch-check: app
	xcrun swift Scripts/launch-check.swift

ownership: app
	python3 Scripts/lock-check.py

$(DIAGNOSTICS): app
	bash Scripts/diagnose.sh $@

verify: check-project test unit sweep epochs storms homelands signals check-pace gallery screening preview effects ownership launch-check

source:
	python3 Scripts/source.py

report:
	python3 Scripts/report.py

universal:
	swift build -c release $(UNIVERSAL) --product PixelLife
	bash Scripts/package.sh release "$$(swift build -c release $(UNIVERSAL) --show-bin-path)"

release: universal
	python3 Scripts/archive.py

dmg: release
	bash Scripts/installer.sh

dmg-existing:
	bash Scripts/installer.sh

check-dmg:
	bash Scripts/installer.sh --check

sign-update:
	python3 Scripts/sign-update.py --summary "$$SUMMARY"

check-update:
	bash Scripts/check-update.sh

check-live-update:
	bash Scripts/check-update.sh --online
