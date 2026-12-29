import SwiftUI

struct UnifiedDeviceDetail: View {
    let inputDevice: Device
    let settings: AppSettings
    var onRename: ((String?) -> Void)?

    @Environment(\.openURL) var openURL
    @State var viewModel: DeviceDetailViewModel
    @State var isPresentingRename = false
    @State var draftName = ""
    @State private var feedbackMessage: String?

    init(device: Device, settings: AppSettings, onRename: ((String?) -> Void)? = nil) {
        inputDevice = device
        self.settings = settings
        self.onRename = onRename
        _viewModel = State(initialValue: DeviceDetailViewModel(device: device))
    }

    var device: Device { viewModel.device }
    var primaryTitle: String { DeviceQuery.displayName(for: device) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.space(.md)) {
                header
                overviewSection
                networkSection
                if !discoverySources.isEmpty { discoverySection }
                if !device.displayServices.isEmpty { servicesSection }
                if !device.openPorts.isEmpty { portsSection }
                if settings.showFingerprints, let fingerprints = device.fingerprints, !fingerprints.isEmpty {
                    fingerprintSection(fingerprints)
                }
            }
            .padding(Theme.space(.lg))
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.color(.bgRoot))
        .navigationTitle("Device Details")
        #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
        #endif
            .overlay(alignment: .bottom) {
                if let feedbackMessage {
                    Label(feedbackMessage, systemImage: "checkmark.circle.fill")
                        .font(Theme.Typography.caption)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.regularMaterial, in: Capsule())
                        .overlay { Capsule().strokeBorder(Theme.color(.separator), lineWidth: 1) }
                        .padding(.bottom, 16)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .onChange(of: inputDevice) { _, updated in viewModel.update(device: updated) }
            .sheet(isPresented: $isPresentingRename) {
                RenameDeviceSheet(currentName: draftName) { newName in onRename?(newName) }
            }
    }

    func showFeedback(_ message: String) {
        withAnimation(.easeOut(duration: 0.16)) { feedbackMessage = message }
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            await MainActor.run {
                if feedbackMessage == message {
                    withAnimation(.easeOut(duration: 0.2)) { feedbackMessage = nil }
                }
            }
        }
    }
}
