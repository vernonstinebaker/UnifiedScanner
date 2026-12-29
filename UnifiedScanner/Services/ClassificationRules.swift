import Foundation

struct ClassificationRuleContext: Sendable {
    let device: Device
    let vendor: String
    let host: String
    let services: [NetworkService]
    let serviceTypes: Set<NetworkService.ServiceType>
    let ports: Set<Int>
    let fingerprintModel: String
    let fingerprintModelRaw: String
    let fingerprintCorpus: String
    let fingerprintValues: [String]
    let fingerprints: [String: String]?
}

struct ClassificationAccumulator: Sendable {
    struct ShortCircuitMatch: Sendable {
        let result: ClassificationService.MatchResult
        let annotation: String
    }

    private(set) var matches: [ClassificationService.MatchResult] = []
    private(set) var shortCircuit: ShortCircuitMatch?

    mutating func add(
        formFactor: DeviceFormFactor?,
        rawType: String?,
        confidence: ClassificationConfidence,
        reason: String,
        sources: [String],
        shortCircuitAnnotation: String? = nil
    ) {
        let result = ClassificationService.MatchResult(
            formFactor: formFactor,
            rawType: rawType,
            confidence: confidence,
            reason: reason,
            sources: sources
        )
        matches.append(result)
        if let annotation = shortCircuitAnnotation, shortCircuit == nil {
            shortCircuit = ShortCircuitMatch(result: result, annotation: annotation)
        }
    }
}

protocol ClassificationRule: Sendable {
    func evaluate(context: ClassificationRuleContext, accumulator: inout ClassificationAccumulator) async
}

struct ClassificationRulePipeline: Sendable {
    let rules: [any ClassificationRule]

    static var `default`: ClassificationRulePipeline {
        ClassificationRulePipeline(rules: [
            FingerprintClassificationRule(),
            HostnamePatternClassificationRule(),
            VendorHostnameClassificationRule(),
            ServiceCombinationClassificationRule(),
            PortProfileClassificationRule(),
            FallbackClassificationRule()
        ])
    }
}

struct HostnamePatternClassificationRule: ClassificationRule {
    private struct Pattern {
        let token: String
        let formFactor: DeviceFormFactor
        let rawType: String
        let confidence: ClassificationConfidence
    }

    private static let patterns: [Pattern] = [
        .init(token: "iphone", formFactor: .phone, rawType: "iphone", confidence: .high),
        .init(token: "ipad", formFactor: .tablet, rawType: "ipad", confidence: .high),
        .init(token: "macbook", formFactor: .laptop, rawType: "mac", confidence: .medium),
        .init(token: "mac-mini", formFactor: .computer, rawType: "mac_mini", confidence: .medium),
        .init(token: "macmini", formFactor: .computer, rawType: "mac_mini", confidence: .medium),
        .init(token: "imac", formFactor: .computer, rawType: "imac", confidence: .medium),
        .init(token: "airport", formFactor: .router, rawType: "airport_base_station", confidence: .medium),
        .init(token: "apple-tv", formFactor: .tv, rawType: "apple_tv", confidence: .medium),
        .init(token: "appletv", formFactor: .tv, rawType: "apple_tv", confidence: .medium),
        .init(token: "homepod", formFactor: .speaker, rawType: "homepod", confidence: .medium)
    ]

    func evaluate(context: ClassificationRuleContext, accumulator: inout ClassificationAccumulator) async {
        guard !context.host.isEmpty, !context.services.isEmpty else { return }
        let hasAppleVendor = context.vendor.contains("apple")
            || context.vendor.contains("ios")
            || context.vendor.contains("mac")
        let appleTypes: Set<NetworkService.ServiceType> = [.airplay, .airplayAudio, .homekit]
        let appleTokens = [
            "_asquic.", "_companion-link.", "_device-info.", "_touch-able.",
            "_mediaremotetv.", "_sleep-proxy.", "_remotepairing.", "_apple-mobdev2."
        ]
        let hasAppleService = context.services.contains { svc in
            if appleTypes.contains(svc.type) { return true }
            guard let raw = svc.rawType?.lowercased() else { return false }
            return appleTokens.contains { raw.contains($0) }
        }
        guard hasAppleVendor || hasAppleService else { return }

        if let pattern = Self.patterns.first(where: { context.host.contains($0.token) }) {
            accumulator.add(
                formFactor: pattern.formFactor,
                rawType: pattern.rawType,
                confidence: pattern.confidence,
                reason: "Hostname contains '\(pattern.token)'",
                sources: ["host:\(pattern.token)"]
            )
        }
    }
}

struct VendorHostnameClassificationRule: ClassificationRule {
    func evaluate(context: ClassificationRuleContext, accumulator: inout ClassificationAccumulator) async {
        evaluatePrintersAndRouters(context: context, accumulator: &accumulator)
        evaluateOtherDevices(context: context, accumulator: &accumulator)
    }

    private func evaluatePrintersAndRouters(
        context: ClassificationRuleContext,
        accumulator: inout ClassificationAccumulator
    ) {
        let vendor = context.vendor
        let host = context.host
        let services = context.serviceTypes

        if services.contains(.printer) || services.contains(.ipp) || host.contains("printer") {
            let knownVendor = ClassificationRuleHelpers.containsAny(vendor, ["hp", "canon", "epson", "brother"])
            accumulator.add(
                formFactor: .printer,
                rawType: "network_printer",
                confidence: knownVendor ? .high : .medium,
                reason: knownVendor ? "Printer service + known vendor" : "Printer service or hostname",
                sources: knownVendor ? ["service:printer", "vendor:printer"] : ["service:printer"]
            )
        }
        if host.contains("router") || host.contains("gateway") || host.contains("fw") {
            let netVendor = ClassificationRuleHelpers.containsAny(
                vendor,
                ["ubiquiti", "netgear", "tplink", "tp-link", "asus", "synology", "mikrotik", "linksys"]
            )
            accumulator.add(
                formFactor: .router,
                rawType: "router",
                confidence: netVendor ? .high : .medium,
                reason: netVendor ? "Hostname router/gateway + network vendor" : "Hostname router/gateway",
                sources: netVendor ? ["host:router", "vendor:network"] : ["host:router"]
            )
        }
    }

    private func evaluateOtherDevices(
        context: ClassificationRuleContext,
        accumulator: inout ClassificationAccumulator
    ) {
        let vendor = context.vendor
        let host = context.host
        if vendor.contains("apple"), host.contains("apple-tv") || host.contains("appletv") {
            accumulator.add(
                formFactor: .tv,
                rawType: nil,
                confidence: .high,
                reason: "Hostname indicates Apple TV",
                sources: ["host:appletv"]
            )
        }
        if host.contains("raspberrypi") || host == "pi" || host.hasPrefix("pi-") {
            accumulator.add(
                formFactor: .computer,
                rawType: "raspberry_pi",
                confidence: .medium,
                reason: "Hostname indicates Raspberry Pi",
                sources: ["host:raspberrypi"]
            )
        }
        if context.serviceTypes.contains(.chromecast) {
            accumulator.add(
                formFactor: .tv,
                rawType: "chromecast",
                confidence: .medium,
                reason: "Chromecast service",
                sources: ["mdns:chromecast"]
            )
        }
        if
            ClassificationRuleHelpers.containsAny(vendor, ["xiaomi", "tplink", "tp-link"]),
            host.contains("plug") || host.contains("smart")
        {
            accumulator.add(
                formFactor: .iot,
                rawType: "smart_plug",
                confidence: .medium,
                reason: "Smart plug hostname + vendor",
                sources: ["host:plug", "vendor:smart"]
            )
        }
        if host.hasPrefix("zhimi-airpurifier-") {
            accumulator.add(
                formFactor: .iot,
                rawType: "xiaomi_air_purifier",
                confidence: .high,
                reason: "Hostname indicates Xiaomi Air Purifier",
                sources: ["host:zhimi-airpurifier"]
            )
        } else if host.hasPrefix("xiaomi-repeater-") {
            accumulator.add(
                formFactor: .router,
                rawType: "xiaomi_repeater",
                confidence: .high,
                reason: "Hostname indicates Xiaomi Repeater",
                sources: ["host:xiaomi-repeater"]
            )
        }
    }
}

struct ServiceCombinationClassificationRule: ClassificationRule {
    func evaluate(context: ClassificationRuleContext, accumulator: inout ClassificationAccumulator) async {
        let vendor = context.vendor
        let services = context.serviceTypes

        if vendor.contains("apple"), services.contains(.ssh), services.contains(.airplay) {
            accumulator.add(
                formFactor: .computer,
                rawType: "mac",
                confidence: .medium,
                reason: "SSH + AirPlay + Apple vendor",
                sources: ["service:ssh", "service:airplay", "vendor:apple"]
            )
        }
        if vendor.contains("ubiquiti"), services.contains(.ssh), services.contains(.http) {
            accumulator.add(
                formFactor: .router,
                rawType: "ubiquiti_device",
                confidence: .medium,
                reason: "SSH + HTTP mgmt + ubiquiti",
                sources: ["service:ssh", "service:http", "vendor:ubiquiti"]
            )
        }
        if services == [.homekit] {
            accumulator.add(
                formFactor: .accessory,
                rawType: "homekit_accessory",
                confidence: .medium,
                reason: "Single HomeKit service",
                sources: ["service:homekit"]
            )
        }
        if
            vendor.contains("apple"), services.contains(.airplayAudio), !services.contains(.airplay),
            !services.contains(.ssh)
        {
            accumulator.add(
                formFactor: .speaker,
                rawType: "homepod",
                confidence: .medium,
                reason: "AirPlay Audio only + Apple vendor",
                sources: ["service:airplayAudio", "vendor:apple"]
            )
        } else if
            services.contains(.airplay) || services.contains(.airplayAudio),
            !services.contains(.ssh), !services.contains(.printer)
        {
            let src = services.contains(.airplayAudio) && !services.contains(.airplay)
                ? ["service:airplayAudio"] : ["service:airplay"]
            accumulator.add(
                formFactor: .tv,
                rawType: "airplay_target",
                confidence: .medium,
                reason: "AirPlay without SSH",
                sources: src
            )
        }
    }
}

struct PortProfileClassificationRule: ClassificationRule {
    func evaluate(context: ClassificationRuleContext, accumulator: inout ClassificationAccumulator) async {
        let services = context.serviceTypes
        let ports = context.ports

        if services.isEmpty, ports == [80], ClassificationRuleHelpers.containsAny(
            context.vendor,
            ["tp-link", "tplink", "xiaomi"]
        ) {
            accumulator.add(
                formFactor: .iot,
                rawType: "embedded_http",
                confidence: .medium,
                reason: "Only port 80 + consumer vendor",
                sources: ["port:80", "vendor:consumer"]
            )
        }
        if services.isEmpty, context.device.openPorts.count == 1, ports.contains(80), context.vendor.isEmpty {
            accumulator.add(
                formFactor: .iot,
                rawType: "embedded_http",
                confidence: .low,
                reason: "Single HTTP port only",
                sources: ["port:80"]
            )
        }
        let hasSMB = services.contains(.smb) || ports.contains(445) || ports.contains(139)
        let hasWeb = services.contains(.http) || services.contains(.https) || ports.contains(80) || ports.contains(443)
        if hasSMB, hasWeb {
            accumulator.add(
                formFactor: .server,
                rawType: "nas",
                confidence: .medium,
                reason: "File sharing + web mgmt",
                sources: ["service:smb_or_ports", "port:web"]
            )
        }
    }
}

struct FallbackClassificationRule: ClassificationRule {
    func evaluate(context: ClassificationRuleContext, accumulator: inout ClassificationAccumulator) async {
        if context.serviceTypes == [.ssh] || (context.services.count == 1 && context.services.first?.type == .ssh) {
            accumulator.add(
                formFactor: .server,
                rawType: "ssh_only",
                confidence: .low,
                reason: "Only SSH service discovered",
                sources: ["service:ssh"]
            )
        }
    }
}
