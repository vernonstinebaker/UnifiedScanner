# PROGRESS.md — UnifiedScanner Modernization Log

## 2026-12-29 — Phase 0: Preflight & Baseline
- Verified Xcode 27.3 (`27C47`), Swift 6.4.4, `swiftlint` 0.65.1, `swiftformat` 0.64.8, `xcodeproj`/`xcprojformatter`, `gt`, `gh`, `rsync`, ~438 GiB free disk.
- Verified remote desktop Mac reachable over SSH (`macOS 27.4`, `Xcode 27.0`) with `iPhone 17 Pro Max` (iOS 26.5 & 27.0) and `iPad Pro 13-inch (M5)`.
- Confirmed `Config/Signing.xcconfig`, gitignored `Config/Local.xcconfig` symlink, `Config/Local.xcconfig.example`, JSON `project.xcproj`, and existing Gitea → GitHub push mirror (`sync_on_commit: true`, `interval: "8h0m0s"`, `last_error: ""`).
- Baseline unsigned macOS unit tests failed in `PortScanServiceTests.swift` (2 Swift 6.4.4 strict-concurrency errors); signed build failed provisioning check for wildcard profile lacking Multicast Networking & iCloud capabilities (logged in `NEEDS_HUMAN.md`).

## 2026-12-29 — Phase 1 & 2: Fleet Standards, Architecture, Tests & UI Foundation
- Added conditional `Inject Git Version` Run Script build phase via `xcodeproj target phase add-script` (canonicalized with `xcprojformatter --update`), `Scripts/check_version.sh`, and `AppVersionInfo` (`YYYY.M.D (YYYYMMDDNN, shortHash)`).
- Added `.swiftlint.yml` (`strict: true`), `.swiftformat`, and `Makefile` (`lint`, `format`, `check`, `build-mac`, `build-ios-sim`, `test`, `test-mac`, `test-ios`, `dead-code`).
- Migrated all 7 state/model types off `ObservableObject`/Combine to `@MainActor @Observable`: `AppSettings`, `AppEnvironment`, `SnapshotService`, `ScanProgress`, `NetworkInfoService`, `StatusDashboardViewModel`, `DeviceDetailViewModel`.
- Migrated all 32 legacy `XCTest` unit suites to Swift Testing (`@Suite`, `@Test`, `#expect`, `#require`), plus added `AppVersionInfoTests`, `DeviceQueryTests`, `DeviceSnapshotExporterTests`, `DemoFixturesTests`, and `DeviceClassificationRuleTests`.
- Eliminated global mutable state test races by adding optional `pipeline:` and `ouiLookup:` parameters to `ClassificationService.classify(device:pipeline:ouiLookup:)`.
- Fixed bugs & security issues: removed force unwraps/force tries in `BonjourBrowseService`, `BonjourResolveService`, `SSHHostKeyService`; ensured `ssh-keyscan` process termination on timeout; fixed HTML entity decoding in `HTTPFingerprinter`; replaced `DateFormatter` instance creation with `.formatted(date:time:)`; replaced `NotificationCenter` leak with RAII `NotificationObserverToken`; eliminated dead code in `ContentView` and `UnifiedScannerApp`.
- Added real features: synthetic RFC-5737 `DemoFixtures` + `LaunchMode`, `DeviceQuery` (search/filter/sort), `DeviceSnapshotExporter` (JSON export), custom device renaming, configurable **Port Tiers** (labeled Add Tier button, shared Add/Edit sheet, visible pencil/trash row actions), Appearance selector (System/Light/Dark), adaptive Light/Dark `Theme`, `llmchat-mac-settings-ui` macOS Settings shell, empty/filtered-empty/offline banners, safe-area-inset summary footer, and custom 1024×1024 `AppIcon.appiconset` + `docs/assets/AppIcon-1024.png` + adaptive `AccentColor.colorset`.
- Verified:
  - `swiftlint --strict`: **0 violations** across 104 files.
  - `swiftformat --lint`: **0/104 files require formatting**.
  - Parallel Swift Testing suite: **111 tests in 40 suites passed** 3 consecutive runs (~0.4s each).
  - Mutation checks: **3/3 caught** (`DeviceQuery.compareIPs`, `SnapshotMerge.mergePorts`, `AppSettings.activeScanPorts`).
  - Release builds: macOS & iOS Simulator both **BUILD SUCCEEDED** with zero Swift compiler warnings (note: `Inject Git Version` emits the standard Xcode "no outputs" warning unless `run-on-every-build` is configured).
- Next: Run 5 full UI/visual QA rounds on the remote desktop Mac over SSH using synthetic fixtures.
