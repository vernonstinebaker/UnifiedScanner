import Foundation

enum ClassificationRuleHelpers {
    struct HTTPTitleMatch {
        let formFactor: DeviceFormFactor?
        let rawType: String?
        let confidence: ClassificationConfidence
        let reason: String
        let authoritative: Bool
    }

    private static let titleRules: [(tokens: [String], match: HTTPTitleMatch)] = [
        (
            ["synology"],
            .init(
                formFactor: .server,
                rawType: "synology_nas",
                confidence: .high,
                reason: "HTTP title indicates Synology appliance",
                authoritative: true
            )
        ),
        (
            ["routeros", "mikrotik"],
            .init(
                formFactor: .router,
                rawType: "mikrotik_router",
                confidence: .high,
                reason: "HTTP title indicates MikroTik RouterOS",
                authoritative: true
            )
        ),
        (
            ["unifi", "ubiquiti"],
            .init(
                formFactor: .router,
                rawType: "ubiquiti_unifi",
                confidence: .high,
                reason: "HTTP title indicates Ubiquiti UniFi controller",
                authoritative: true
            )
        ),
        (
            ["pfsense"],
            .init(
                formFactor: .router,
                rawType: "pfsense",
                confidence: .high,
                reason: "HTTP title indicates pfSense firewall",
                authoritative: true
            )
        ),
        (
            ["hikvision"],
            .init(
                formFactor: .camera,
                rawType: "hikvision_camera",
                confidence: .medium,
                reason: "HTTP title indicates Hikvision device",
                authoritative: false
            )
        ),
        (
            ["laserjet", "hp printer"],
            .init(
                formFactor: .printer,
                rawType: "hp_printer",
                confidence: .medium,
                reason: "HTTP title indicates HP printer",
                authoritative: false
            )
        ),
        (
            ["qnap"],
            .init(
                formFactor: .server,
                rawType: "qnap_nas",
                confidence: .medium,
                reason: "HTTP title indicates QNAP NAS",
                authoritative: false
            )
        )
    ]

    static func containsAny(_ haystack: String, _ needles: [String]) -> Bool {
        needles.contains { haystack.contains($0) }
    }

    static func classifyHTTPTitle(title: String) -> HTTPTitleMatch? {
        let lower = title.lowercased()
        return titleRules.first { rule in rule.tokens.contains { lower.contains($0) } }?.match
    }

    static func classifyAppleModel(
        fingerprintModelRaw: String,
        fingerprintModel: String,
        modelSources: [String],
        httpSources: [String],
        accumulator: inout ClassificationAccumulator
    ) -> Bool {
        let trimmed = fingerprintModelRaw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let candidates = [trimmed, trimmed.lowercased(), trimmed.uppercased(), fingerprintModel]
        guard
            let mappedName = candidates.compactMap({ AppleModelDatabase.shared.name(for: $0) }).first,
            let formFactor = appleFormFactor(for: mappedName) else { return false }
        let normalizedRawType = mappedName.lowercased().replacingOccurrences(of: " ", with: "_")
        var sources = modelSources.isEmpty ? httpSources : modelSources
        if !sources.contains("apple:database") { sources.append("apple:database") }
        accumulator.add(
            formFactor: formFactor,
            rawType: normalizedRawType,
            confidence: .high,
            reason: "Fingerprint model maps to Apple database (\(mappedName))",
            sources: sources,
            shortCircuitAnnotation: " (authoritative)"
        )
        return true
    }

    private static func appleFormFactor(for name: String) -> DeviceFormFactor? {
        let lower = name.lowercased()
        let checks: [(tokens: [String], formFactor: DeviceFormFactor)] = [
            (["iphone", "ipod"], .phone),
            (["ipad"], .tablet),
            (["macbook"], .laptop),
            (["imac", "mac mini", "macmini", "mac studio", "mac pro", "mac"], .computer),
            (["apple tv", "appletv"], .tv),
            (["homepod"], .speaker),
            (["watch", "airpods"], .accessory)
        ]
        return checks.first { rule in rule.tokens.contains { lower.contains($0) } }?.formFactor
    }
}
