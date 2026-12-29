import Foundation

// MARK: - OUI Lookup Protocol

protocol OUILookupProviding: Sendable {
    func vendorFor(mac: String) -> String?
}

private actor OUILookupManager {
    private var lookup: OUILookupProviding?
    func setLookup(_ lookup: OUILookupProviding?) { self.lookup = lookup }
    func getLookup() -> OUILookupProviding? { lookup }
}

private actor ClassificationRulePipelineRegistry {
    private var builder: @Sendable () -> ClassificationRulePipeline = { .default }
    func setBuilder(_ builder: @Sendable @escaping () -> ClassificationRulePipeline) { self.builder = builder }
    func pipeline() -> ClassificationRulePipeline { builder() }
}

private let ouiLookupManager = OUILookupManager()
private let rulePipelineRegistry = ClassificationRulePipelineRegistry()

extension ClassificationService {
    static func setOUILookupProvider(_ provider: OUILookupProviding?) {
        Task { await ouiLookupManager.setLookup(provider) }
    }

    static func setRulePipeline(_ builder: @escaping @Sendable () -> ClassificationRulePipeline) {
        Task { await rulePipelineRegistry.setBuilder(builder) }
    }

    static func resetRulePipeline() {
        Task { await rulePipelineRegistry.setBuilder { .default } }
    }
}

enum ClassificationService {
    struct MatchResult: Sendable {
        let formFactor: DeviceFormFactor?
        let rawType: String?
        let confidence: ClassificationConfidence
        let reason: String
        let sources: [String]
    }

    static func classify(
        device: Device,
        pipeline overridePipeline: ClassificationRulePipeline? = nil,
        ouiLookup overrideOUILookup: OUILookupProviding? = nil
    ) async -> Device.Classification {
        let context = await buildContext(for: device, ouiLookup: overrideOUILookup)
        var accumulator = ClassificationAccumulator()
        let pipeline: ClassificationRulePipeline = if let overridePipeline {
            overridePipeline
        } else {
            await rulePipelineRegistry.pipeline()
        }

        for rule in pipeline.rules {
            await rule.evaluate(context: context, accumulator: &accumulator)
            if let shortCircuit = accumulator.shortCircuit {
                LoggingService.debug(
                    "Authoritative fingerprint classification short-circuited: \(shortCircuit.result.reason)",
                    category: .classification
                )
                return makeClassification(shortCircuit.result, reasonSuffix: shortCircuit.annotation)
            }
        }

        if let best = accumulator.matches.max(by: isLowerPriority) {
            return makeClassification(best)
        }
        return Device.Classification(
            formFactor: nil,
            rawType: nil,
            confidence: .unknown,
            reason: "No rules matched",
            sources: []
        )
    }

    private static func buildContext(
        for device: Device,
        ouiLookup overrideOUILookup: OUILookupProviding?
    ) async -> ClassificationRuleContext {
        let lowerHost = device.hostname?.lowercased() ?? ""
        let explicitVendor = device.vendor?.lowercased() ?? ""
        let extracted = VendorModelExtractorService.extract(from: device.fingerprints ?? [:], hostname: device.hostname)
        let fingerprintVendor = extracted.vendor?.lowercased() ?? ""
        let fingerprintModelRaw = extracted.model ?? ""
        let modelHint = device.modelHint?.lowercased() ?? ""
        let fingerprintValues = device.fingerprints?.values.map { $0.lowercased() } ?? []
        let corpus = (fingerprintValues + (modelHint.isEmpty ? [] : [modelHint])).joined(separator: " ")
        let inferredVendor = await (inferVendorFromOUI(
            mac: device.macAddress,
            overrideLookup: overrideOUILookup
        ))?.lowercased() ?? ""
        let vendor = [explicitVendor, fingerprintVendor, inferredVendor].first { !$0.isEmpty } ?? ""

        return ClassificationRuleContext(
            device: device,
            vendor: vendor,
            host: lowerHost,
            services: device.services,
            serviceTypes: Set(device.services.map(\.type)),
            ports: Set(device.openPorts.map(\.number)),
            fingerprintModel: fingerprintModelRaw.lowercased(),
            fingerprintModelRaw: fingerprintModelRaw,
            fingerprintCorpus: corpus,
            fingerprintValues: fingerprintValues,
            fingerprints: device.fingerprints
        )
    }

    private static func makeClassification(_ match: MatchResult, reasonSuffix: String = "") -> Device.Classification {
        Device.Classification(
            formFactor: match.formFactor,
            rawType: match.rawType,
            confidence: match.confidence,
            reason: match.reason + reasonSuffix,
            sources: match.sources
        )
    }

    private static func isLowerPriority(_ lhs: MatchResult, _ rhs: MatchResult) -> Bool {
        if lhs.confidence == rhs.confidence {
            if lhs.formFactor == nil, rhs.formFactor != nil { return true }
            if lhs.formFactor != nil, rhs.formFactor == nil { return false }
            return lhs.sources.count < rhs.sources.count
        }
        return lhs.confidencePriority < rhs.confidencePriority
    }

    private static func inferVendorFromOUI(
        mac: String?,
        overrideLookup: OUILookupProviding?
    ) async -> String? {
        guard let mac = mac?.replacingOccurrences(of: "-", with: ":").uppercased(), mac.count >= 8 else { return nil }
        if let overrideLookup { return overrideLookup.vendorFor(mac: mac) }
        return await ouiLookupManager.getLookup()?.vendorFor(mac: mac)
    }
}

private extension ClassificationService.MatchResult {
    var confidencePriority: Int {
        switch confidence {
        case .high: 3
        case .medium: 2
        case .low: 1
        case .unknown: 0
        }
    }
}
