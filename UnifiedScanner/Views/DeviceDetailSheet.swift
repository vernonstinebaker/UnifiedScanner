import SwiftUI

struct DeviceDetailSheet: View {
    let device: Device
    let settings: AppSettings
    var onRename: ((String?) -> Void)?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            UnifiedDeviceDetail(device: device, settings: settings, onRename: onRename)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
                .onAppear {
                    LoggingService.debug("DeviceDetailSheet.onAppear device=\(device.id)", category: .general)
                }
        }
    }
}
