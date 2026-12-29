# DECISIONS.md — UnifiedScanner

## Architecture & Modernization Decisions

### 2026-12-29 — Keep local-first single-app target structure
- **Context:** `UnifiedScanner` currently has 37 app Swift files with filesystem-synchronized folder groups in `UnifiedScanner.xcodeproj/project.xcproj`. `PLAN.md` explicitly records the local-first Option A decision (no premature SwiftPM modularization).
- **Decision:** Keep the existing single-target layout (`UnifiedScanner`, `UnifiedScannerTests`, `UnifiedScannerUITests`) while ensuring domain models/utilities remain UI-free (`Foundation`-only) and all project changes go through `xcodeproj` CLI / `xcprojformatter`.
- **Rationale:** Minimizes churn while achieving full Swift 6 strict concurrency, `@MainActor @Observable`, Swift Testing, and clean architecture.

### 2026-12-29 — Use `xcodeproj` CLI for `project.xcproj` modifications
- **Context:** We must never hand-edit `.xcproj` / `.pbxproj` files directly.
- **Decision:** Use `/Applications/Xcode.app/Contents/Developer/usr/bin/xcodeproj target phase add-script` to add the conditional `Inject Git Version` Run Script build phase and `xcodeproj setting set` for any build-setting updates, followed by `xcprojformatter --update`.

### 2026-12-29 — Synthetic golden-fixture mode for deterministic UI tests & screenshots
- **Context:** Public portfolio screenshots and automated UI tests must never expose real private hostnames, LAN/Tailscale IPs, or hardware identifiers.
- **Decision:** Support an opt-in launch environment variable `UNIFIEDSCANNER_DEMO_FIXTURES=1` (and `--demo-fixtures` launch argument) that populates `SnapshotService` and `NetworkInfoService` with realistic, RFC-5737 / RFC-1918 synthetic devices (`192.0.2.x` / `203.0.113.x` / `198.51.100.x` or `192.168.10.x` — actually use RFC-5737 `192.0.2.x` + documentation MACs `02:00:00:00:00:XX` — wait, verify `SnapshotService.sanitize` allows them! We'll use `192.168.10.x` or allow RFC-5737 documentation IPs in demo mode; using RFC-5737 `192.0.2.x` is even safer against looking like anyone's real LAN IP!). Also disable live network discovery when `UNIFIEDSCANNER_DEMO_FIXTURES=1` or `UNIFIEDSCANNER_DISABLE_NETWORK_DISCOVERY=1` is set.

### 2026-12-29 — Adaptive Light & Dark appearances
- **Context:** The legacy app forced `.preferredColorScheme(.dark)` and hardcoded dark hex values in `Theme`.
- **Decision:** Remove forced dark mode, introduce adaptive dynamic Light & Dark semantic color tokens in `Theme.swift`, populate `AccentColor.colorset` with a crisp teal-cobalt brand accent, and verify both Light & Dark appearances in screenshots.

### 2026-12-29 — macOS Settings adopting `llmchat-mac-settings-ui`
- **Context:** Fleet standard calls for `llmchat-mac-settings-ui` sidebar + glass surface + uppercase section labels + stat cards on macOS Settings screens, plus displaying `CFBundleShortVersionString (CFBundleVersion, GitCommit)` in Settings/About.
- **Decision:** Build a cohesive, cross-platform Settings experience: on macOS, a sidebar-driven settings window (General, Discovery, Logging, About) using `GlassSurface`/`InputSurface`/`SettingsHeader`/`SettingsSubsection`/`TagBadge` styling; on iOS/iPadOS, a clean native grouped/sheet Settings view sharing the same options and About version readout. Include editable Custom Service/Port profiles or Watchlist/Ignored subnets? Wait — let's stick strictly to real working features (Logging level + category toggles, Display options, Discovery settings like port tiers / scan timeout / auto-scan on launch, Snapshot management / JSON export & clear, and About with live version/build/commit stamp). If we add configurable Port Tiers list with labeled Add button, one Add/Edit dialog, and visible pencil/trash row actions, it actually completes `PLAN.md` item 47 AND showcases the `llmchat-mac-settings-ui` CRUD row pattern with 100% real working behavior!

### 2026-12-29 — Keep `UnifiedScannerUITests` as XCTest
- **Context:** `XCUIAutomation` UI tests cannot be migrated to Swift Testing.
- **Decision:** Migrate all 32 unit test files in `UnifiedScannerTests/` to Swift Testing (`@Suite`, `@Test`, `#expect`), keeping `UnifiedScannerUITests/` as XCTest and executing it only on the remote desktop Mac over SSH.
