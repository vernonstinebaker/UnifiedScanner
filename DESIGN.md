# DESIGN.md — UnifiedScanner Design System

## Identity & Character
UnifiedScanner is a calm, precision-instrument network discovery utility for Apple platforms. Its visual language draws from the radar-constellation app icon: cool midnight-slate surfaces and luminous emerald-mint status telemetry in Dark Mode, paired with crisp architectural light-slate cards and deep teal accents in Light Mode.

## Color System (Adaptive Light & Dark)
| Token | Light | Dark | Usage |
| --- | --- | --- | --- |
| `bgRoot` | `#F3F5F9` | `#0F1422` | App canvas & split-view backdrop |
| `bgCard` | `#FFFFFF` | `#171D30` | Device rows, detail cards, status card |
| `bgElevated` | `#E8EEF5` | `#222A42` | Icon wells, recessed port rows, neutral pills |
| `separator` | `#0F172A @ 8%` | `#FFFFFF @ 9%` | Hairline card and section borders |
| `accentPrimary` | `#0F766E` | `#1FF0A6` | Active indicators, primary interactive tint, IP highlight |
| `accentSecondary` | `#0369A1` | `#60A5FA` | Service tags & protocol chips |
| `accentWarn` | `#B45309` | `#F59E0B` | Filtered ports, medium confidence, warnings |
| `accentDanger` | `#BE123C` | `#F87171` | Low confidence, errors, destructive actions |
| `statusOnline` | `#059669` | `#1FF0A6` | Reachable device indicators |
| `statusOffline` | `#94A3B8` | `#64748B` | Unreachable/historical devices (calm, non-alarming) |

`AccentColor.colorset` uses deep teal (`#0F766E` Light / `#0EA6A4` Dark) so white text on primary buttons stays WCAG AA+ readable in both appearances.

## Typography
- System SF fonts with `.rounded` headings and `.default` body text, scaling cleanly with Dynamic Type.
- **Tabular numerals (`.monospacedDigit()`)** on all device counts, online counters, service totals, latency values (`ms`), port numbers, and timeout readouts.
- Monospaced style for IP addresses, MAC addresses, port specs, and fingerprint hashes (text-selectable in detail views).

## Layout & Navigation
- **Compact (iPhone):** `NavigationStack` with network status header, search/filter bar, scrollable device cards with safe-area-inset summary footer, and snapshot-backed detail sheets (`sheet(item:)`) to eliminate mutation races.
- **Regular (macOS / iPad):** `NavigationSplitView` sidebar (status card, search, filter pills, sort menu, device list, safe-area-inset footer) paired with the full device detail canvas.
- **macOS Settings (`llmchat-mac-settings-ui`):** Fixed 210pt sidebar (`General`, `Discovery`, `Logging`, `Snapshot`, `About`), 1pt divider, full-bleed `SettingsHeader`, `SettingsSubsection` uppercase micro-labels, `InputSurface` cards, labeled **Add Tier** button, one shared Add/Edit tier sheet, visible pencil/trash actions per row, and live `CFBundleShortVersionString (CFBundleVersion, GitCommit)` stamp in About.
- **iOS/iPadOS Settings:** Native grouped `NavigationStack` sheet exposing the same controls, port tier management, JSON export, and About stamp.

## States, Motion & Accessibility
- Dedicated empty, filtered-empty, offline/no-network, and scanning-progress states (never blank screens).
- Subtle snappy/ease-out transitions gated on `@Environment(\.accessibilityReduceMotion)`.
- Full VoiceOver labels on device rows (name, form factor, vendor, IP, online state, RTT, service count), status dots, copy buttons, port actions, and toolbar items.
- Keyboard shortcuts: `⌘R` Scan, `⌘B` Toggle Bonjour, `⌘E` Export JSON, `⌘,` Settings, `⎋` Close Settings.

## App Icon
Minimalist full-bleed 1024×1024 midnight-slate radial radar icon with three concentric cobalt/teal rings, a subtle emerald sweep wedge, luminous center hub, and five geometric device nodes (`UnifiedScanner/Assets.xcassets/AppIcon.appiconset/` and `docs/assets/AppIcon-1024.png`).
