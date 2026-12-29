# ISSUES.md — UnifiedScanner Issue Log

## Resolved in Phase 1–2 (Committed `a4b210d`)

1. **[Build / Tests] `PortScanServiceTests.swift` failed under Swift 6.4.4 strict concurrency**
   - Migrated to Swift Testing with typed `Task<DeviceChange?, Never>` returning values instead of mutating captured variables.

2. **[Fleet / Tooling] Missing `Inject Git Version` build phase, `.swiftlint.yml`, `.swiftformat`, and `Makefile`**
   - Added conditional `Inject Git Version` script phase (`YYYY.M.D`, `YYYYMMDDNN`, `GitCommit`), `.swiftlint.yml`, `.swiftformat`, `Makefile`, and `Scripts/check_version.sh`. Verified output matches git metadata.

3. **[Architecture] Legacy `ObservableObject` / Combine across 7 types and 32 XCTest files**
   - Migrated all state types to `@MainActor @Observable` (zero Combine) and all 32 unit test suites to Swift Testing (`@Suite`/`@Test`/`#expect`/`#require`), plus 5 new suites (111 tests in 40 suites).

4. **[Assets] Empty `AppIcon.appiconset` and `AccentColor.colorset`**
   - Generated custom radar-constellation icon (`AppIcon.appiconset` + `docs/assets/AppIcon-1024.png`) and adaptive teal `AccentColor` (Light `#0F766E`, Dark `#0EA6A4`).

5. **[Security / Code Quality] Force unwraps / force tries / unused dead code**
   - Removed `try!` in `BonjourBrowseService`, force unwraps in `BonjourResolveService` & `SSHHostKeyService`, added `defer` process cleanup in `SSHHostKeyService`, cleared resolve state on `stop()`, decoded HTML entities in `HTTPFingerprinter`, removed dead methods in `ContentView` / `UnifiedScannerApp`, replaced per-view `DateFormatter` with `.formatted(date:time:)`, injected `OUILookup` & `clock` & `allowDocumentationRanges` in `SnapshotService`, and replaced unremoved observer with RAII `NotificationObserverToken`.

6. **[Tests] Parallel Swift Testing race on global `rulePipelineRegistry`**
   - Added `pipeline:` and `ouiLookup:` override parameters to `ClassificationService.classify(...)`. Verified 3 consecutive parallel runs pass 111/111.

## Resolved in Round 2 (QA Round 1 Visual & Functional Fixes)

7. **[Privacy / UI] `.emptyState` and `.disabledDiscovery` fell through to live `NetworkInfoService()`**
   - Triggered iOS Location Services permission prompt and exposed a live LAN subnet in Round 1 captures (`iphone-empty-light.png`, `iphone-offline-dark.png`). Deleted both PNGs immediately.
   - Fixed by routing `.demoFixtures`, `.emptyState`, and `.disabledDiscovery` to `NetworkInfoService(demoInterface: .demo(), demoWiFi: "Studio-Demo")` and `.offlineError` to `NetworkInfoService(forcesOffline: true)`.

8. **[UI / Contrast] Active filter pill unreadable in Dark Mode (white text on light mint)**
   - Fixed in `DeviceListView.swift`: active filter chip now uses `Color.accentColor` with white foreground text.

9. **[UI / Clipping] Service pill text clipped mid-character (`"Homel"`) and crowded rows**
   - Fixed with `PillFlowLayout` (`Layout` protocol) + `.lineLimit(1).fixedSize()` in `ServiceTagsView.swift`, and `maxVisible: 2` on `DeviceRowView.swift`.

10. **[UI / Hierarchy] Duplicate device name title on iPad detail & missing form factor subtitle**
    - Fixed `UnifiedDeviceDetail.swift` (`.navigationTitle("Device Details")` + inline display mode) and `UnifiedDeviceDetail+Sections.swift` (subtitle includes form factor).

11. **[UI / Chrome] Floating footer harsh edge, mismatched iOS Settings tint, generic empty detail pane**
    - Added gradient fade behind `SummaryFooterView`, `.tint(Color.accentColor)` on iOS Settings, `.monospacedDigit()` on iOS Snapshot/About values, `.accessibilityLabel` on macOS Settings toggle cards, and context-aware empty/offline detail placeholders in `ContentView+Layouts.swift`.

12. **[QA / Tooling] `UnifiedScannerUITests` skipped in scheme & macOS `screencapture` blocked over SSH**
    - Enabled `UnifiedScannerUITests` (`skipped = "NO"`) in `UnifiedScanner.xcscheme` and removed stray `" PING_INFO_LOG"` env var and empty launch arg.
    - Added `MacSnapshotExporter.swift` offscreen 2× PNG renderer for `UNIFIEDSCANNER_SNAPSHOT_DIR`.

13. **[UI / Network Status] Subnet readout lacked CIDR suffix & icons were ambiguous**
    - `NetworkInfoService.networkDescription` now returns `cidrDescription` (e.g. `192.0.2.0/24`); `StatusSectionView` uses `network`, `laptopcomputer`/`iphone`, and `wifi`/`wifi.slash`.

## Resolved in Round 3 (QA Round 2 Visual & Cross-Platform Fixes)

14. **[Tests / iOS] `ARPServiceTests.swift` failed to compile for iOS Simulator**
    - Guarded macOS-only helper tests (`macString`, `broadcastAddress`, `advancePointer`) with `#if os(macOS)`.

15. **[UI / Dark Mode] `mac-offline-dark.png` sidebar empty state rendered dark text on dark canvas; `PortTierEditorSheet` & `RenameDeviceSheet` lacked explicit adaptive background**
    - Replaced `ContentUnavailableView` in `DeviceListView.swift` with explicit `Theme.color(.textPrimary)` / `.textSecondary` empty & filtered-empty states and `.tint(Color.accentColor)`.
    - Added `.background(Theme.windowBackground)` and `.tint(Color.accentColor)` to `PortTierEditorSheet.swift` and `RenameDeviceSheet`.
    - Updated `MacSnapshotExporter.swift` to set `NSApp.appearance`, `.preferredColorScheme`, `.tint`, and `performAsCurrentDrawingAppearance` during `cacheDisplay`.

16. **[UI / Layout] `"High confi-dence"` wrapped into 3 lines at 780pt minimum macOS width**
    - Added `.lineLimit(1).fixedSize(horizontal: true, vertical: false)` and reduced bar width (`56pt`) in `ConfidenceLevelView`.

17. **[UI / Selection & Chrome] AppKit gray row bar behind rounded cards on macOS; empty/offline clutter & duplicate retry banner; filter strip edge clipping; translucent footer overlap**
    - Switched macOS `DeviceListView` sidebar to `ScrollView` + `LazyVStack` card buttons (zero AppKit row highlight bleed).
    - Hid `controlsBar` when `totalDeviceCount == 0`, suppressed duplicate offline amber banner when `deviceCount == 0`, and moved filter strip padding to `.contentMargins(.horizontal, ...)`.
    - Hardened `SummaryFooterView` backing (`bgCard.opacity(0.96)` + shadow) with full `bgRoot` fade gradient.
    - Switched macOS Settings Logging categories to a symmetrical 3×3 grid, brightened detail copy icons (`textSecondary` + `.help`), and tightened `UnifiedDeviceDetail` spacing so Open Ports peek cleanly above the fold.

## Resolved in Round 4 (First-Time User & Micro-Polish Pass)

18. **[UI / Copy] `PortTierEditorSheet` subtitle truncated with ellipsis at 420pt width**
    - Shortened to `"Label and comma-separated TCP ports (1–65535)."` with `.fixedSize(horizontal: false, vertical: true)`.

19. **[UI / Contrast] Inactive/offscreen macOS empty-state primary button rendered flat gray**
    - Switched `DeviceListEmptyState` action button to `SettingsButtonStyle(isPrimary: true)` / `SettingsButtonStyle()` for crisp white-on-teal contrast everywhere.

20. **[UI / Clarity] Offline status card repeated `"No active network  Not available  Offline"`; Bonjour toolbar icon switched to `wifi.slash` when active**
    - Simplified `StatusDashboardViewModel.statusItems` to a single calm `"Offline — No active network"` pill when offline.
    - Updated `ToolbarView` Bonjour toggle to keep `dot.radiowaves.left.and.right` (tinted `accentPrimary` when active) with `.accessibilityValue("Active"/"Stopped")` and clearer macOS help text (avoids confusing `wifi.slash`).

21. **[QA / Isolation] Shared remote `iPhone 17 Pro Max` simulator collided with a concurrent session (`KnowYourTeam`) during Round 3 capture**
    - Deleted contaminated `iphone-offline-dark.png` immediately and switched iPhone QA captures to a dedicated unused simulator UDID (`iOS 27.3` or free device).

## Resolved in Round 5 (Final Release & Build-Phase Verification)

22. **[Build / Versioning] `Inject Git Version` ran before `ProcessInfoPlistFile` on Xcode 27.0, resetting `About` to `1.0 (1, unknown)`**
    - Replaced script build phase via `xcodeproj target phase remove` + `add-script --input '$(BUILT_PRODUCTS_DIR)/$(INFOPLIST_PATH)'` and canonicalized with `xcprojformatter --update`.
    - Verified `ProcessInfoPlistFile` executes strictly before `Inject Git Version` on both macOS and iOS Simulator Release builds (`Scripts/check_version.sh` matches on both platforms).

## Open Issues (Human-Gated / Accepted)

23. **[Build / Signing] Mac Team Provisioning Profile missing Multicast Networking & iCloud entitlements**
    - `UnifiedScanner.entitlements` declares `com.apple.developer.networking.multicast`, `com.apple.developer.networking.wifi-info`, `com.apple.developer.icloud-container-identifiers` (empty), and `com.apple.developer.ubiquity-kvstore-identifier`.
    - Documented in `NEEDS_HUMAN.md`; builds/tests use `CODE_SIGNING_ALLOWED=NO` until Apple Developer Portal capabilities are approved.

24. **[Build / Warning] `Inject Git Version` phase emits "no outputs" warning**
    - `xcodeproj target phase add-script` CLI lacks `--run-on-every-build`; we do not hand-edit `project.xcproj`. Accepted limitation; script writes only when changed.

25. **[QA / Remote] macOS `UnifiedScannerUITests` timed out headless over SSH**
    - iOS Simulator unit (108/108) and UI (3/3) tests passed, and macOS offscreen 2× snapshots render all 11 screens/states cleanly. Documented interactive macOS UI test step in `NEEDS_HUMAN.md`.
