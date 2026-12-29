# NEEDS_HUMAN.md — UnifiedScanner

Items requiring human action, Apple Developer account approval, or physical hardware verification.

## Apple Developer / Distribution
1. **Multicast Networking Entitlement Approval (`com.apple.developer.networking.multicast`)**
   - Wildcard Mac Team Provisioning Profiles do not include Multicast Networking by default; Apple requires capability approval on the App ID (`plus.agility.UnifiedScanner`) for signed device/distribution builds with multicast enabled.
2. **iCloud Key-Value Store Provisioning**
   - `UnifiedScanner.entitlements` enables `com.apple.developer.ubiquity-kvstore-identifier` (`$(TeamIdentifierPrefix)$(CFBundleIdentifier)`) and an empty `com.apple.developer.icloud-container-identifiers` array. Confirm the App ID in Apple Developer Portal has the iCloud capability enabled for automatic signing on Mac/iOS devices.
3. **App Store Connect / TestFlight / Physical Device Deployment**
   - Release builds are verified for macOS and iOS Simulator. Physical iPhone/iPad deployment, App Store Connect upload, and notarization require human confirmation and Apple Developer portal entitlements above.

## Public Dependency Mirror
4. **Mirror `SimplePingKit` to GitHub (Optional for Public External Builds)**
   - `UnifiedScanner.xcodeproj/project.xcproj` currently points to a private LAN repository URL for `SimplePingKit` (`vernonstinebaker/SimplePingKit` does not yet exist on GitHub). Publishing a public GitHub mirror of `SimplePingKit` and updating the package URL will allow third-party clones outside the local network to resolve dependencies out of the box.

## Live Hardware / LAN Verification
5. **Real LAN Discovery & Permissions**
   - Automated QA rounds run against deterministic synthetic fixtures with live discovery disabled. Please manually verify on real hardware:
     - macOS Local Network & Location Services prompts + Wi-Fi SSID display + ARP table discovery + live `ssh-keyscan` / HTTP fingerprinting.
     - iOS/iPadOS Local Network & Location Services prompts + live ICMP ping sweep (`SimplePingKit`) + Bonjour/mDNS resolution across real devices.
     - iCloud Key-Value Store sync across two Apple devices signed into the same Apple ID.
6. **Interactive macOS `UnifiedScannerUITests` Verification**
   - `UnifiedScannerUITests` (`testDemoLaunchShowsDevicesAndDetail`, `testEmptyStateShowsGuidance`, `testOfflineStateShowsBanner`) passed on iOS Simulator (3/3), and macOS offscreen 2× snapshots render all 11 screens/states cleanly.
   - Running macOS `UnifiedScannerUITests` (`testMacSettingsPortTierAddAndDelete`) over headless SSH stalled waiting for an interactive GUI/Accessibility session. Run `xcodebuild test -project UnifiedScanner.xcodeproj -scheme UnifiedScanner -destination 'platform=macOS' -only-testing:UnifiedScannerUITests CODE_SIGNING_ALLOWED=NO` interactively in Xcode or a logged-in desktop session to confirm macOS UI automation end to end.
