# UnifiedScanner

UnifiedScanner is a native SwiftUI network discovery app for **macOS, iOS, and iPadOS** that unifies the capabilities of the legacy BonjourScanner and netscan prototypes into a single local-first experience. It combines multi-source discovery, deterministic merging, rule-based device classification, port/HTTP/SSH fingerprinting, and JSON snapshot export.

## Highlights
- **Unified canonical device model** normalizing IPv4/IPv6 addresses, MAC addresses, Bonjour services, open TCP ports, vendor/model hints, and fingerprints.
- **Swift 6 strict concurrency & `@MainActor @Observable`** state architecture with zero Combine or `ObservableObject` boilerplate.
- **Multi-source discovery & enrichment** via `DiscoveryCoordinator` and `DeviceMutationBus`:
  - Bonjour / mDNS browse and resolve with TXT record parsing (all platforms)
  - Sandbox-safe `NET_RT_DUMP` ARP table inspection with UDP warmup (macOS)
  - Concurrent ICMP ping reachability via `SimplePingKit` (iOS / iPadOS)
  - Configurable **TCP Port Tiers** (add, edit, toggle, delete), probe timeout (`0.5–5.0 s`), HTTP/TLS header & certificate fingerprinting, and SSH host-key capture
- **Deterministic classification pipeline** combining rule strategies, Apple model identifiers, and bundled OUI vendor prefixes with confidence indicators.
- **Modern adaptive UI** (distinct Light & Dark themes, tabular numerals, Reduce Motion support, VoiceOver labels, keyboard shortcuts `⌘R` / `⌘B` / `⌘E` / `⌘,`, search/filter/sort controls, custom device renaming, empty/offline/error states, and a sidebar-driven macOS Settings window displaying build version/commit).
- **Local-first persistence & export** using UserDefaults and iCloud Key-Value Store, plus deterministic sorted ISO-8601 JSON snapshot export.
- **Synthetic demo fixtures** (`192.0.2.0/24` RFC-5737 / `02:00:00:` MACs) for deterministic previews, automated testing, and screenshots without exposing real LAN data.

## Supported Platforms
- **macOS 26.0+:** Bonjour/mDNS, ARP route-dump table inspection, UDP warmup, TCP port tiers, HTTP/TLS fingerprinting, and `ssh-keyscan` capture (raw ICMP is omitted due to entitlement restrictions).
- **iOS / iPadOS 26.0+:** Bonjour/mDNS, concurrent ICMP reachability via `SimplePingKit`, TCP port tiers, and HTTP/TLS fingerprinting (ARP route dump is skipped).

## Getting Started
### Prerequisites
- Xcode 27 or newer (Swift 6 toolchain)
- macOS 26.0+ and/or iOS/iPadOS 26.0+ SDKs
- Optional tooling: `swiftlint`, `swiftformat`
- Local signing config: copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` (gitignored) and set `DEVELOPMENT_TEAM` for signed builds.

### Build, Test & Lint
```bash
# Lint and verify formatting
make lint

# Release builds (unsigned)
make build-mac
make build-ios-sim

# Run Swift Testing unit suite on macOS
make test-mac

# Run unit tests directly via xcodebuild
xcodebuild test -project UnifiedScanner.xcodeproj -scheme UnifiedScanner \
  -destination 'platform=macOS' -skip-testing:UnifiedScannerUITests CODE_SIGNING_ALLOWED=NO

# Run iOS Simulator unit & UI tests
xcodebuild test -project UnifiedScanner.xcodeproj -scheme UnifiedScanner \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' CODE_SIGNING_ALLOWED=NO

# Verify embedded Git version stamp on a built .app
Scripts/check_version.sh path/to/UnifiedScanner.app
```

### Synthetic Demo & Deterministic Launch Modes
Use environment variables (or matching CLI flags) to launch with deterministic state and zero live network traffic:
- `UNIFIEDSCANNER_DEMO_FIXTURES=1` (`--demo-fixtures`) — 10 RFC-5737 synthetic devices (online & offline)
- `UNIFIEDSCANNER_EMPTY_STATE=1` (`--empty-state`) — clean empty state without Location Services prompts
- `UNIFIEDSCANNER_OFFLINE_ERROR=1` (`--offline-error`) — offline/no-network state
- `UNIFIEDSCANNER_DISABLE_NETWORK_DISCOVERY=1` (`--disable-discovery`) — disable live network providers
- `UNIFIEDSCANNER_APPEARANCE=light|dark` — override color scheme for launch verification
- `UNIFIEDSCANNER_OPEN_SETTINGS=1` / `UNIFIEDSCANNER_OPEN_FIRST_DETAIL=1` — open Settings or first compact detail sheet on launch

## Repository Layout
- `UnifiedScanner/` — SwiftUI app source, services, models, utilities, adaptive assets, and `AppIcon.appiconset`.
- `UnifiedScannerTests/` — 40 Swift Testing suites covering models, queries, fixtures, export, merge semantics, classification, discovery coordination, port/HTTP/SSH services, settings, and view models.
- `UnifiedScannerUITests/` — XCTest UI automation covering demo fixtures, empty state, offline state, and macOS Settings CRUD.
- `Config/` — `Signing.xcconfig` (`#include? "Local.xcconfig"`) and `Local.xcconfig.example`.
- `Scripts/check_version.sh` — Validates the conditional `Inject Git Version` (`YYYY.M.D`, `YYYYMMDDNN`, `GitCommit`) bundle stamp.
- `docs/` — `assets/AppIcon-1024.png` and synthetic-fixture `screenshots/`.
- `PLAN.md`, `DESIGN.md`, `DECISIONS.md`, `ISSUES.md`, `PROGRESS.md`, `NEEDS_HUMAN.md` — architecture, visual system, QA logs, and human-gated items.

## Known Limitations & Human-Gated Items
See [`NEEDS_HUMAN.md`](NEEDS_HUMAN.md) for full details:
- **Entitlements for signed builds:** `UnifiedScanner.entitlements` requests Multicast Networking (`com.apple.developer.networking.multicast`), Wi-Fi Info, and iCloud Key-Value Store; wildcard provisioning profiles lack multicast approval, so CI/local verification uses `CODE_SIGNING_ALLOWED=NO` until the App ID entitlements are approved in Apple Developer Portal.
- **Dependency resolution:** `UnifiedScanner.xcodeproj/project.xcproj` currently points to a private repository URL for `SimplePingKit`. Publishing a public GitHub mirror and updating the package URL is needed for standalone third-party clones.
- **Live LAN & hardware checks:** Automated QA runs strictly against synthetic RFC-5737 fixtures. Live Bonjour/ARP/ICMP scanning, Location Services SSID prompts, iCloud KVS cross-device sync, notarization, and physical-device deployment require manual verification on real hardware.
- **Build-phase note:** The conditional `Inject Git Version` script writes only when changed to preserve the CodeSign seal; Xcode reports its standard "no outputs" notice because `xcodeproj` CLI does not expose a `--run-on-every-build` flag.

## License and Support
This project is licensed under the MIT License (see [`LICENSE`](LICENSE)). The software is provided "as is", without warranty of any kind, including merchantability or fitness for a particular purpose. There is no guarantee of ongoing development, maintenance, or support.
