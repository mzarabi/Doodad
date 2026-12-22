export DEVELOPER_DIR ?= /Applications/Xcode.app/Contents/Developer

# Ad-hoc signing by default. macOS ties permissions like Accessibility to the signature,
# and an ad-hoc signature changes on every build, so you'd have to grant access again each
# time. Set SIGN_IDENTITY to a stable certificate in Local.mk (gitignored) to avoid that:
#   SIGN_IDENTITY = My Self-Signed Cert
SIGN_IDENTITY ?= -
-include Local.mk

XCB = xcodebuild -scheme Doodad -destination 'platform=macOS' -derivedDataPath build.noindex \
	CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$(SIGN_IDENTITY)"
APP = build.noindex/Build/Products/Debug/Doodad.app

# Run xcodebuild, show only the lines matching $(2), and exit with xcodebuild's own status so a
# failed build stops make (a plain pipe into grep would hide the failure).
define run_xcb
log=$$(mktemp); $(XCB) $(1) >$$log 2>&1; status=$$?; \
grep -E "$(2)" $$log | grep -v -e SourcePackages -e iOSSimulator; rm -f $$log; exit $$status
endef

.PHONY: generate build test lint run install clean release

generate:
	@xcodegen generate -q

build: generate
	@$(call run_xcb,build,error:|warning:|\*\* BUILD)

test: generate
	@$(call run_xcb,test,error:|✔|✘|\*\* TEST)

# Style and correctness checks. Needs SwiftLint: brew install swiftlint
lint:
	@swiftlint lint --quiet --strict

run: build
	@pkill -x Doodad || true
	@while pgrep -xq Doodad; do sleep 0.2; done
	@open $(APP)

# Release build copied to /Applications, replacing (and relaunching) any running copy.
install: generate
	@$(call run_xcb,-configuration Release build,error:|\*\* BUILD)
	@osascript -e 'quit app "Doodad"' 2>/dev/null || true
	@while pgrep -xq Doodad; do sleep 0.2; done
	@rm -rf /Applications/Doodad.app
	@ditto build.noindex/Build/Products/Release/Doodad.app /Applications/Doodad.app
	@echo "Installed to /Applications/Doodad.app"
	@open /Applications/Doodad.app

# Publish a GitHub release and update the Homebrew cask. DRY_RUN=1 only builds the zip.
release: generate
	@SIGN_IDENTITY="$(SIGN_IDENTITY)" scripts/release.sh Doodad "arm64 x86_64"

clean:
	rm -rf build.noindex Doodad.xcodeproj
