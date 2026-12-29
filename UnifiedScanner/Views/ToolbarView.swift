import SwiftUI

struct ToolbarActions {
    let startBonjour: () -> Void
    let stopBonjour: () -> Void
    let startScan: () -> Void
    let stopScan: () -> Void
    let exportSnapshot: () -> Void
}

@MainActor
struct ToolbarView {
    @ToolbarContentBuilder
    static func toolbarContent(
        isBonjourRunning: Binding<Bool>,
        isScanRunning: Binding<Bool>,
        showSettings: Binding<Bool>,
        actions: ToolbarActions
    ) -> some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                if isBonjourRunning.wrappedValue { actions.stopBonjour() } else { actions.startBonjour() }
            } label: {
                Label(
                    isBonjourRunning.wrappedValue ? "Stop Bonjour" : "Start Bonjour",
                    systemImage: isBonjourRunning.wrappedValue ? "wifi.slash" : "dot.radiowaves.left.and.right"
                )
            }
            .keyboardShortcut("b", modifiers: .command)
            #if os(macOS)
                .help(isBonjourRunning.wrappedValue ? "Stop Bonjour (⌘B)" : "Start Bonjour (⌘B)")
            #endif

            Button {
                if isScanRunning.wrappedValue { actions.stopScan() } else { actions.startScan() }
            } label: {
                Label(
                    isScanRunning.wrappedValue ? "Stop Scan" : "Run Scan",
                    systemImage: isScanRunning.wrappedValue ? "stop.circle" : "arrow.clockwise"
                )
            }
            .keyboardShortcut("r", modifiers: .command)
            #if os(macOS)
                .help(isScanRunning.wrappedValue ? "Stop Scan (⌘R)" : "Run Scan (⌘R)")
            #endif

            Button(action: actions.exportSnapshot) {
                Label("Export", systemImage: "square.and.arrow.up")
            }
            .keyboardShortcut("e", modifiers: .command)
            #if os(macOS)
                .help("Export JSON snapshot (⌘E)")
            #endif

            Button {
                showSettings.wrappedValue = true
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
            .accessibilityLabel("Settings")
            .keyboardShortcut(",", modifiers: .command)
            #if os(macOS)
                .help("Settings (⌘,)")
            #endif
        }
    }
}
