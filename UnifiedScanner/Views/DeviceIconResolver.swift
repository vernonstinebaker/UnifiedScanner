import Foundation

enum DeviceIconResolver {
    private static let keywordIcons: [(tokens: [String], icon: String)] = [
        (["homepod", "audioaccessory"], "homepod"),
        (["appletv", "apple tv"], "appletv"),
        (["airport"], "wifi.router"),
        (["iphone", "ipod"], "iphone"),
        (["ipad"], "ipad"),
        (["macbook"], "laptopcomputer"),
        (["imac"], "desktopcomputer"),
        (["mac mini", "macmini"], "macmini")
    ]

    private static let formFactorIcons: [DeviceFormFactor: String] = [
        .router: "wifi.router",
        .laptop: "laptopcomputer",
        .tv: "tv",
        .printer: "printer",
        .phone: "iphone",
        .tablet: "ipad",
        .server: "server.rack",
        .camera: "video",
        .speaker: "hifispeaker",
        .iot: "dot.radiowaves.left.and.right",
        .hub: "dot.radiowaves.left.and.right",
        .accessory: "dot.radiowaves.left.and.right",
        .gameConsole: "gamecontroller"
    ]

    static func iconName(for device: Device) -> String {
        let context = normalizedContext(for: device)
        if let keywordMatch = keywordIcons.first(where: { rule in
            context.contains { entry in rule.tokens.contains { entry.contains($0) } }
        }) {
            return keywordMatch.icon
        }

        if let formFactor = device.classification?.formFactor {
            if formFactor == .computer {
                return computerIcon(for: context)
            }
            if let mapped = formFactorIcons[formFactor] {
                return mapped
            }
        }

        if device.displayServices.contains(where: { $0.type == .airplay || $0.type == .airplayAudio }) {
            return "tv"
        }
        if device.displayServices.contains(where: { $0.type == .printer || $0.type == .ipp }) {
            return "printer"
        }
        if
            let hostname = device.hostname?.lowercased(),
            hostname.contains("router") || hostname.contains("gateway")
        {
            return "wifi.router"
        }
        return "wifi"
    }

    private static func computerIcon(for context: [String]) -> String {
        if context.contains(where: { $0.contains("macmini") || $0.contains("mac mini") }) { return "macmini" }
        if context.contains(where: { $0.contains("macbook") || $0.contains("laptop") }) { return "laptopcomputer" }
        return "desktopcomputer"
    }

    private static func normalizedContext(for device: Device) -> [String] {
        var pieces: [String] = []
        if let vendor = device.vendor { pieces.append(vendor) }
        if let modelHint = device.modelHint { pieces.append(modelHint) }
        if let hostname = device.hostname { pieces.append(hostname) }
        if let rawType = device.classification?.rawType { pieces.append(rawType) }
        if let fingerprints = device.fingerprints?.values {
            pieces.append(contentsOf: fingerprints)
        }
        return pieces.map { $0.lowercased() }.filter { !$0.isEmpty }
    }
}
