import Foundation
import Testing
@testable import UnifiedScanner

@Suite("DeviceClassificationRules")
struct DeviceClassificationRuleTests {
    @Test func `Evaluates individual rule strategies deterministically`() async {
        let macBook = Device(primaryIP: "192.0.2.50", vendor: "Apple", fingerprints: ["model": "MacBookPro16,1"])
        let macResult = await ClassificationService.classify(
            device: macBook,
            pipeline: ClassificationRulePipeline(rules: [FingerprintClassificationRule()])
        )
        #expect(macResult.formFactor == .laptop)
        #expect(macResult.reason.contains("authoritative"))

        let printer = Device(
            primaryIP: "192.0.2.61",
            hostname: "office-printer",
            vendor: "HP",
            services: [ServiceDeriver.makeService(fromRaw: "_ipp._tcp.", port: 631)]
        )
        let printerResult = await ClassificationService.classify(
            device: printer,
            pipeline: ClassificationRulePipeline(rules: [VendorHostnameClassificationRule()])
        )
        #expect(printerResult.formFactor == .printer)
        #expect(printerResult.confidence == .high)

        let mac = Device(
            primaryIP: "192.0.2.62",
            vendor: "Apple",
            services: [
                ServiceDeriver.makeService(fromRaw: "_ssh._tcp.", port: 22),
                ServiceDeriver.makeService(fromRaw: "_airplay._tcp.", port: 7000)
            ]
        )
        let comboResult = await ClassificationService.classify(
            device: mac,
            pipeline: ClassificationRulePipeline(rules: [ServiceCombinationClassificationRule()])
        )
        #expect(comboResult.formFactor == .computer)
        #expect(comboResult.rawType == "mac")

        let nas = Device(
            primaryIP: "192.0.2.63",
            services: [
                ServiceDeriver.makeService(fromRaw: "_smb._tcp.", port: 445),
                ServiceDeriver.makeService(fromRaw: "_http._tcp.", port: 80)
            ],
            openPorts: [
                Port(number: 445, serviceName: "smb", description: "SMB", status: .open, lastSeenOpen: Date()),
                Port(number: 80, serviceName: "http", description: "HTTP", status: .open, lastSeenOpen: Date())
            ]
        )
        let nasResult = await ClassificationService.classify(
            device: nas,
            pipeline: ClassificationRulePipeline(rules: [PortProfileClassificationRule()])
        )
        #expect(nasResult.formFactor == .server)
        #expect(nasResult.rawType == "nas")
    }
}
