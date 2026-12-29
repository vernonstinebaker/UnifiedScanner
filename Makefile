IOS_SIM_DEST ?= generic/platform=iOS Simulator
PROJECT := UnifiedScanner.xcodeproj
SCHEME := UnifiedScanner

.PHONY: lint format check build-mac build-ios-sim test test-mac test-ios dead-code

lint:
	swiftlint --strict
	swiftformat UnifiedScanner UnifiedScannerTests UnifiedScannerUITests --lint

format:
	swiftformat UnifiedScanner UnifiedScannerTests UnifiedScannerUITests

check: lint build-mac build-ios-sim

build-mac:
	xcodebuild build -project $(PROJECT) -scheme $(SCHEME) -configuration Release -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO -quiet

build-ios-sim:
	xcodebuild build -project $(PROJECT) -scheme $(SCHEME) -configuration Release -destination '$(IOS_SIM_DEST)' CODE_SIGNING_ALLOWED=NO -quiet

test-mac:
	xcodebuild test -project $(PROJECT) -scheme $(SCHEME) -destination 'platform=macOS' -skip-testing:UnifiedScannerUITests CODE_SIGNING_ALLOWED=NO

test-ios:
	@echo "Run iOS Simulator tests on a desktop Mac host with an available simulator destination."
	@echo "Example: xcodebuild test -project $(PROJECT) -scheme $(SCHEME) -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skip-testing:UnifiedScannerUITests"

test: test-mac

dead-code:
	@if command -v periphery >/dev/null 2>&1; then \
		periphery scan --project $(PROJECT) --schemes $(SCHEME) --targets UnifiedScanner; \
	else \
		echo "periphery not installed; install via 'brew install peripheryapp/periphery/periphery'"; \
		exit 1; \
	fi
