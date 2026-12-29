# ISSUES.md — UnifiedScanner Issue Log

## Open Issues (Discovered in Preflight)

1. **[Build / Tests] `PortScanServiceTests.swift` fails under Swift 6.4.4 strict concurrency**
   - Error: `Sending value of non-Sendable type '@concurrent () async -> ()' risks causing data races`.
   - Status: Open — will fix while migrating to Swift Testing.

2. **[Build / Signing] Mac Team Provisioning Profile missing Multicast Networking & iCloud entitlements**
   - `UnifiedScanner.entitlements` declares `com.apple.developer.networking.multicast`, `com.apple.developer.networking.wifi-info`, `com.apple.developer.icloud-container-identifiers` (empty), and `com.apple.developer.ubiquity-kvstore-identifier`.
   - Signed Release builds for macOS device/local install require checking `-allowProvisioningUpdates` / entitlement validity or recording Apple Developer Portal capability approval in `NEEDS_HUMAN.md`.
   - Status: Open — investigate in Phase 1/3.

3. **[Fleet / Tooling] Missing `Inject Git Version` build phase, `.swiftlint.yml`, `.swiftformat`, and `Makefile`**
   - Status: Open — Phase 1.

4. **[Architecture] Legacy `ObservableObject` / Combine across 7 types and 32 XCTest files**
   - Status: Open — Phase 2.

5. **[Assets] Empty `AppIcon.appiconset` and `AccentColor.colorset`**
   - Status: Open — Phase 3 (icon generation started).

6. **[Security / Code Quality] Force unwraps / force tries / `print()` logging / unused dead code**
   - `BonjourBrowseService.swift` uses `try! NSRegularExpression(...)`.
   - `BonjourResolveService.swift` uses `rawBuf.baseAddress!` and `hostname!`.
   - `SSHHostKeyService.swift` uses `try await group.next()!`.
   - `ContentView.swift` has unused `deviceListCompact`, `sheetContent`, `summaryFooter`, `dismissSheetSelection`.
   - `UnifiedScannerApp.swift` has unused `restartDiscovery()`, duplicate `#if os(macOS)`/`#else` `SimplePingKitService()` branch, and ignores `UNIFIEDSCANNER_DISABLE_NETWORK_DISCOVERY` for ARP/port/HTTP/SSH services.
   - `UnifiedDeviceDetail.swift` allocates a `DateFormatter` per view instance.
   - `SnapshotService.swift` line 231 has `if true`, uses `Date()` instead of `clock.now` in `upsert`, swallows errors, uses `OUILookupService.shared` directly inside `sanitize(device:)` instead of injected lookup, and adds an unremoved `NotificationCenter` observer.
   - `SnapshotService.swift` `shouldKeepIP` / `isLocalIPv4` duplicates IP parsing logic and ignores RFC-5737 doc IPs if used in demo fixtures.
   - Status: Open — Phases 1–3.

7. **[UI / UX] Dark-only theme, overlapping footer, missing search/filter/sort, missing empty/error states, missing Settings About/version, non-macOS-native Settings Form**
   - `SettingsView` applies `Theme.color(.textPrimary)` (white) inside a system `Form`, breaking Light Mode legibility.
   - `SummaryFooterView` floats inside a `ZStack` over the bottom of `DeviceListView` without safe-area bottom inset, obscuring the last rows.
   - `DeviceRowView` / `UnifiedDeviceDetail` lack `monospacedDigit()`, rich VoiceOver labels, copy buttons, search/filter/sort, and clean Light/Dark contrast.
   - Status: Open — Phase 3.

8. **[Portability / Docs] `README.md` lists outdated Xcode 15 / Swift 5.9 prerequisites and `xcodebuild test -scheme UnifiedScannerTests` (scheme does not exist; only `UnifiedScanner` scheme exists)**
   - Status: Open — Phase 3/4.
