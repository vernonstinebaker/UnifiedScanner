import Foundation
import SwiftUI

public struct PortScanTier: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var name: String
    public var ports: [UInt16]
    public var isEnabled: Bool

    public init(id: UUID = UUID(), name: String, ports: [UInt16], isEnabled: Bool = true) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.ports = Array(Set(ports)).sorted()
        self.isEnabled = isEnabled
    }

    public var formattedPorts: String {
        ports.map(String.init).joined(separator: ", ")
    }

    public static func parsePorts(from text: String) -> [UInt16] {
        let separators = CharacterSet(charactersIn: ",; \t\n")
        let tokens = text.components(separatedBy: separators)
        let parsed = tokens.compactMap { token -> UInt16? in
            let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, let port = UInt16(trimmed), port > 0 else { return nil }
            return port
        }
        return Array(Set(parsed)).sorted()
    }

    public static var defaults: [PortScanTier] {
        [
            PortScanTier(
                id: UUID(uuidString: "10000000-0000-0000-0000-000000000001") ?? UUID(),
                name: "Tier 0 · Core",
                ports: [22, 80, 443],
                isEnabled: true
            ),
            PortScanTier(
                id: UUID(uuidString: "10000000-0000-0000-0000-000000000002") ?? UUID(),
                name: "Tier 1 · Services",
                ports: [53, 139, 445, 515, 631, 5900, 7000, 8080, 8443],
                isEnabled: false
            )
        ]
    }
}

@MainActor
@Observable
final class AppSettings {
    enum AppearanceMode: String, CaseIterable, Identifiable {
        case system
        case light
        case dark

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .system: "System"
            case .light: "Light"
            case .dark: "Dark"
            }
        }

        var colorScheme: ColorScheme? {
            switch self {
            case .system: nil
            case .light: .light
            case .dark: .dark
            }
        }
    }

    enum LoggingLevel: String, CaseIterable, Identifiable {
        case off
        case error
        case warn
        case info
        case debug

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .off: "Off"
            case .error: "Error"
            case .warn: "Warn"
            case .info: "Info"
            case .debug: "Debug"
            }
        }

        var scanLoggerLevel: LoggingService.Level {
            switch self {
            case .off: .off
            case .error: .error
            case .warn: .warn
            case .info: .info
            case .debug: .debug
            }
        }
    }

    var loggingLevel: LoggingLevel {
        didSet {
            persist()
            LoggingService.setMinimumLevel(loggingLevel.scanLoggerLevel)
        }
    }

    var enabledLogCategories: Set<LoggingService.Category> {
        didSet {
            if enabledLogCategories.isEmpty {
                enabledLogCategories = [.general]
                return
            }
            persist()
            LoggingService.setEnabledCategories(enabledLogCategories)
        }
    }

    var showFingerprints: Bool {
        didSet { persist() }
    }

    var showInterface: Bool {
        didSet { persist() }
    }

    var autoScanOnLaunch: Bool {
        didSet { persist() }
    }

    var appearance: AppearanceMode {
        didSet { persist() }
    }

    var portScanTimeout: Double {
        didSet {
            let clamped = min(max(portScanTimeout, 0.5), 5.0)
            if portScanTimeout != clamped {
                portScanTimeout = clamped
                return
            }
            persist()
        }
    }

    var portTiers: [PortScanTier] {
        didSet { persist() }
    }

    var activeScanPorts: [UInt16] {
        Array(Set(portTiers.filter(\.isEnabled).flatMap(\.ports))).sorted()
    }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let loggingLevelKey = "unifiedscanner:settings:loggingLevel"
    @ObservationIgnored private let loggingCategoriesKey = "unifiedscanner:settings:loggingCategories"
    @ObservationIgnored private let fingerprintsKey = "unifiedscanner:settings:showFingerprints"
    @ObservationIgnored private let showInterfaceKey = "unifiedscanner:settings:showInterface"
    @ObservationIgnored private let autoScanKey = "unifiedscanner:settings:autoScanOnLaunch"
    @ObservationIgnored private let appearanceKey = "unifiedscanner:settings:appearance"
    @ObservationIgnored private let portTimeoutKey = "unifiedscanner:settings:portScanTimeout"
    @ObservationIgnored private let portTiersKey = "unifiedscanner:settings:portTiers"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let raw = defaults.string(forKey: loggingLevelKey), let level = LoggingLevel(rawValue: raw) {
            loggingLevel = level
        } else {
            loggingLevel = .info
        }

        if let rawCategories = defaults.array(forKey: loggingCategoriesKey) as? [String] {
            let parsed = rawCategories.compactMap { LoggingService.Category(rawValue: $0) }
            enabledLogCategories = parsed.isEmpty ? Set(LoggingService.Category.allCases) : Set(parsed)
        } else {
            enabledLogCategories = Set(LoggingService.Category.allCases)
        }

        showFingerprints = defaults.object(forKey: fingerprintsKey) != nil
            ? defaults.bool(forKey: fingerprintsKey)
            : true

        showInterface = defaults.object(forKey: showInterfaceKey) != nil
            ? defaults.bool(forKey: showInterfaceKey)
            : false

        autoScanOnLaunch = defaults.object(forKey: autoScanKey) != nil
            ? defaults.bool(forKey: autoScanKey)
            : true

        if
            let rawAppearance = defaults.string(forKey: appearanceKey),
            let mode = AppearanceMode(rawValue: rawAppearance)
        {
            appearance = mode
        } else {
            appearance = .system
        }

        if defaults.object(forKey: portTimeoutKey) != nil {
            portScanTimeout = min(max(defaults.double(forKey: portTimeoutKey), 0.5), 5.0)
        } else {
            portScanTimeout = 1.5
        }

        if
            let data = defaults.data(forKey: portTiersKey),
            let decoded = try? JSONDecoder().decode([PortScanTier].self, from: data),
            !decoded.isEmpty
        {
            portTiers = decoded
        } else {
            portTiers = PortScanTier.defaults
        }

        LoggingService.setMinimumLevel(loggingLevel.scanLoggerLevel)
        LoggingService.setEnabledCategories(enabledLogCategories)
    }

    func saveTier(_ tier: PortScanTier) {
        if let index = portTiers.firstIndex(where: { $0.id == tier.id }) {
            portTiers[index] = tier
        } else {
            portTiers.append(tier)
        }
    }

    func deleteTier(id: UUID) {
        portTiers.removeAll { $0.id == id }
    }

    func resetToDefaults() {
        loggingLevel = .info
        enabledLogCategories = Set(LoggingService.Category.allCases)
        showFingerprints = true
        showInterface = false
        autoScanOnLaunch = true
        appearance = .system
        portScanTimeout = 1.5
        portTiers = PortScanTier.defaults
    }

    func binding(for category: LoggingService.Category) -> Binding<Bool> {
        Binding(
            get: { self.enabledLogCategories.contains(category) },
            set: { isOn in
                if isOn {
                    self.enabledLogCategories.insert(category)
                } else {
                    self.enabledLogCategories.remove(category)
                }
            }
        )
    }

    private func persist() {
        defaults.set(loggingLevel.rawValue, forKey: loggingLevelKey)
        defaults.set(enabledLogCategories.map(\.rawValue), forKey: loggingCategoriesKey)
        defaults.set(showFingerprints, forKey: fingerprintsKey)
        defaults.set(showInterface, forKey: showInterfaceKey)
        defaults.set(autoScanOnLaunch, forKey: autoScanKey)
        defaults.set(appearance.rawValue, forKey: appearanceKey)
        defaults.set(portScanTimeout, forKey: portTimeoutKey)
        if let encoded = try? JSONEncoder().encode(portTiers) {
            defaults.set(encoded, forKey: portTiersKey)
        }
    }
}
