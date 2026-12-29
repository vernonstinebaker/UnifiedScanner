# AGENTS.md — UnifiedScanner

Guidance for AI coding agents working on **UnifiedScanner**.

> UnifiedScanner is a native SwiftUI app that unifies the strongest capabilities from the legacy BonjourScanner and netscan prototypes into a single, modern network discovery experience for macOS, iOS, and iPadOS. It combines multi-source discovery (Bonjour/mDNS, macOS ARP route dump, iOS/iPadOS ICMP via SimplePingKit), deterministic merging, rule-based classification, configurable TCP port tiers, HTTP/TLS and SSH host-key fingerprinting, and local-first JSON snapshot export.

<!-- FLEET-STANDARDS-BEGIN -->
## Fleet Standards & Alignment (2026-12-29)

### Visibility & Privacy
- **Visibility tier:** Public + Portfolio (existing portfolio entry)
- **Source of truth:** Private primary git remote (`vds/UnifiedScanner`) with GitHub push mirror (`vernonstinebaker/UnifiedScanner`, `sync_on_commit: true`, `interval: "8h0m0s"`).
- **Portfolio:** Update the portfolio site (`index.html`, `projects/unifiedscanner.html`, `assets/`, `data/stats-config.json`, `data/stats.js`) following its `AGENTS.md` and `PLAN.md`.
- **License:** MIT (keep existing `LICENSE` intact).
- **Redaction:** Never expose private hostnames, LAN/Tailscale IPs, team IDs, tokens, or personal paths in code, fixtures, screenshots, or docs. Never mention internal git infrastructure or local paths in public portfolio HTML/SVG.

### Architecture & Code Style
- **Swift 6 strict concurrency**; target SDK 26.0+ / macOS & iOS deployment targets matching `project.xcproj`.
- **State management:** `@MainActor @Observable` (avoid `ObservableObject` and Combine for new/migrated state).
- **UI-free core logic:** Keep reusable parsers, models, networking, and DTOs Foundation-only with zero SwiftUI/UIKit imports.
- **Testing:** Prefer **Swift Testing** (`@Suite`, `@Test`, `#expect`) following TDD (Red → Green → Refactor) plus mutation checks on critical invariants. Keep `UnifiedScannerUITests` as XCTest.
- **Lint & format:** Match sibling Swift repos with `.swiftlint.yml` (`swiftlint --strict`) and `.swiftformat` (`swiftformat --lint`). One primary type per file; no force-unwraps in production code.
- **Authoritative plan:** Keep `PLAN.md` (including its Session Recovery & Status Ledger) updated at every milestone.
- **UI testing & screenshots:** Skip `*UITests` and interactive Simulator launches on headless build hosts; run UI tests and screenshot capture on a dedicated desktop Mac over SSH, staging in `/tmp`, and shut down booted simulators immediately afterward.

### Xcode Project, Signing & Versioning
- **Xcode project format:** Xcode 27 JSON `project.xcproj` (never `project.pbxproj`, never XcodeGen). Canonicalize with `xcprojformatter --update` after edits; use `xcodeproj` CLI for settings/targets/groups.
- **Signing:** Never commit `DEVELOPMENT_TEAM` in the project file. Use `Config/Signing.xcconfig` (`#include? "Local.xcconfig"`), a gitignored `Config/Local.xcconfig`, and a committed `Config/Local.xcconfig.example` placeholder.
- **App versioning (`Inject Git Version`):** Conditional build phase writing `CFBundleShortVersionString` = `YYYY.M.D`, `CFBundleVersion` = `YYYYMMDDNN`, and `GitCommit` = short hash **only when changed** (preserving the incremental CodeSign seal). Display all three in Settings/About. Deploy macOS bundles with `ditto` and verify `codesign --verify --deep --strict`.
- **App icon:** Populated custom radar-constellation icon in `UnifiedScanner/Assets.xcassets/AppIcon.appiconset/` and `docs/assets/AppIcon-1024.png`.
<!-- FLEET-STANDARDS-END -->
