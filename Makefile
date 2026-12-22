# Quack Express — command-line build/run/test/lint, so you never have to open Xcode.
#
# The shared targets — generate, build, test, lint, the release lane, the App
# Store listing and screenshot sync — come from slipway (Scripts/slipway,
# configured by slipway.yml; see its README.md). This Makefile adds Quack's
# own: running the apps and linting the docs. Run `make` (or `make help`) to
# list them all.

include Scripts/slipway/slipway.mk

##@ Build & test

# The docs are linted like the code: the release lane edits CHANGELOG.md by
# pattern, so a malformed heading is a real bug.
lint: lint-markdown

.PHONY: lint-markdown
lint-markdown:  ## markdownlint on every .md, at the pinned version CI uses
	@Scripts/lint-markdown.sh

##@ Run

.PHONY: run-mac
run-mac: $(SLIPWAY_XCODEPROJ)  ## Build + launch the macOS app
	@Scripts/run.sh

.PHONY: run-iphone
run-iphone: $(SLIPWAY_XCODEPROJ)  ## Build + launch on an iPhone simulator (DEVICE="SE" / "17 Pro" to pick)
	@Scripts/run-ios.sh iphone "$(DEVICE)"

.PHONY: run-ipad
run-ipad: $(SLIPWAY_XCODEPROJ)  ## Build + launch on an iPad simulator (DEVICE="Air" / "13-inch" to pick)
	@Scripts/run-ios.sh ipad "$(DEVICE)"
