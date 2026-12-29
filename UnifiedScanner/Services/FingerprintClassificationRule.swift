import Foundation

struct FingerprintClassificationRule: ClassificationRule {
    func evaluate(context: ClassificationRuleContext, accumulator: inout ClassificationAccumulator) async {
        guard !context.fingerprintModel.isEmpty || !context.fingerprintCorpus.isEmpty else { return }
        if evaluateAppleContext(context: context, accumulator: &accumulator) { return }
        evaluateHTTPAndVendorFingerprints(context: context, accumulator: &accumulator)

        if
            let httpTitle = context.fingerprints?["http.title"],
            let match = ClassificationRuleHelpers.classifyHTTPTitle(title: httpTitle)
        {
            accumulator.add(
                formFactor: match.formFactor,
                rawType: match.rawType,
                confidence: match.confidence,
                reason: match.reason,
                sources: ["http.title"],
                shortCircuitAnnotation: match.authoritative ? " (authoritative)" : nil
            )
        }
    }

    private func evaluateAppleContext(
        context: ClassificationRuleContext,
        accumulator: inout ClassificationAccumulator
    ) -> Bool {
        let appleContext = context.vendor.contains("apple")
            || context.fingerprintCorpus.contains("apple")
            || context.fingerprintModel.contains("apple")
            || context.fingerprintModel.hasPrefix("mac")
            || context.fingerprintModel.hasPrefix("appletv")
        guard appleContext else { return false }

        let modelSources = context.fingerprintModel.isEmpty ? [] : ["fingerprint:model"]
        let httpSources = context.fingerprintCorpus.isEmpty ? [] : ["fingerprint:http"]
        if ClassificationRuleHelpers.classifyAppleModel(
            fingerprintModelRaw: context.fingerprintModelRaw,
            fingerprintModel: context.fingerprintModel,
            modelSources: modelSources,
            httpSources: httpSources,
            accumulator: &accumulator
        ) {
            return true
        }

        let sources = modelSources.isEmpty ? httpSources : modelSources
        if let matched = FingerprintRuleTables.appleRules.first(where: { rule in
            rule.tokens.contains { token in
                context.fingerprintModel.contains(token)
                    || (rule.matchesCorpus && context.fingerprintCorpus.contains(token))
            }
        }) {
            accumulator.add(
                formFactor: matched.formFactor,
                rawType: matched.rawType,
                confidence: matched.confidence,
                reason: matched.reason,
                sources: sources,
                shortCircuitAnnotation: " (authoritative)"
            )
            return true
        }

        if context.fingerprintModel.hasPrefix("mac") {
            accumulator.add(
                formFactor: .computer,
                rawType: nil,
                confidence: .medium,
                reason: "Generic Mac fingerprint",
                sources: sources
            )
        }
        return false
    }

    private func evaluateHTTPAndVendorFingerprints(
        context: ClassificationRuleContext,
        accumulator: inout ClassificationAccumulator
    ) {
        let httpSources = context.fingerprintCorpus.isEmpty ? [] : ["fingerprint:http"]
        let txt = context.fingerprints?["txt"] ?? ""
        let httpRaw = context.fingerprints?["http"] ?? ""

        if ["Echo", "Amazon", "Alexa"].contains(where: { txt.contains($0) || httpRaw.contains($0) }) {
            accumulator.add(
                formFactor: .iot,
                rawType: "alexa_echo",
                confidence: .high,
                reason: "Fingerprints indicate Amazon Echo/Alexa device",
                sources: ["fingerprints:echo"]
            )
        } else if
            context.serviceTypes.contains(where: { $0.rawValue == "_miio._udp" })
            || txt.contains("miio") || txt.contains("0xE0")
        {
            accumulator.add(
                formFactor: .iot,
                rawType: "xiaomi",
                confidence: .high,
                reason: "Miio service or TXT indicates Xiaomi IoT",
                sources: ["service:miio", "fingerprints:xiaomi"]
            )
        }

        for rule in FingerprintRuleTables.httpRules where ClassificationRuleHelpers.containsAny(
            context.fingerprintCorpus,
            rule.keywords
        ) {
            accumulator.add(
                formFactor: rule.formFactor,
                rawType: rule.rawType,
                confidence: rule.confidence,
                reason: rule.reason,
                sources: httpSources
            )
        }
    }
}
