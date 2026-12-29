import Foundation

enum FingerprintRuleTables {
    struct ApplePrefixRule {
        let tokens: [String]
        let formFactor: DeviceFormFactor
        let rawType: String?
        let confidence: ClassificationConfidence
        let reason: String
        let matchesCorpus: Bool
    }

    struct HTTPKeywordRule {
        let keywords: [String]
        let formFactor: DeviceFormFactor
        let rawType: String
        let confidence: ClassificationConfidence
        let reason: String
    }

    static let appleRules: [ApplePrefixRule] = [
        .init(
            tokens: ["appletv"],
            formFactor: .tv,
            rawType: nil,
            confidence: .high,
            reason: "Fingerprint indicates Apple TV",
            matchesCorpus: true
        ),
        .init(
            tokens: ["homepod", "audioaccessory"],
            formFactor: .speaker,
            rawType: "homepod",
            confidence: .high,
            reason: "Fingerprint indicates HomePod",
            matchesCorpus: true
        ),
        .init(
            tokens: ["macbook"],
            formFactor: .laptop,
            rawType: nil,
            confidence: .high,
            reason: "Fingerprint indicates MacBook",
            matchesCorpus: false
        ),
        .init(
            tokens: ["macmini", "mac mini"],
            formFactor: .computer,
            rawType: nil,
            confidence: .high,
            reason: "Fingerprint indicates Mac mini class",
            matchesCorpus: false
        ),
        .init(
            tokens: ["imac"],
            formFactor: .computer,
            rawType: nil,
            confidence: .high,
            reason: "Fingerprint indicates iMac",
            matchesCorpus: false
        ),
        .init(
            tokens: ["macpro"],
            formFactor: .computer,
            rawType: nil,
            confidence: .high,
            reason: "Fingerprint indicates Mac Pro",
            matchesCorpus: false
        ),
        .init(
            tokens: ["macstudio"],
            formFactor: .computer,
            rawType: nil,
            confidence: .high,
            reason: "Fingerprint indicates Mac Studio",
            matchesCorpus: false
        ),
        .init(
            tokens: ["iphone", "ipod"],
            formFactor: .phone,
            rawType: nil,
            confidence: .high,
            reason: "Fingerprint indicates iPhone/iPod",
            matchesCorpus: false
        ),
        .init(
            tokens: ["ipad"],
            formFactor: .tablet,
            rawType: nil,
            confidence: .high,
            reason: "Fingerprint indicates iPad",
            matchesCorpus: false
        ),
        .init(
            tokens: ["watch"],
            formFactor: .accessory,
            rawType: nil,
            confidence: .medium,
            reason: "Fingerprint indicates Apple Watch",
            matchesCorpus: false
        )
    ]

    static let httpRules: [HTTPKeywordRule] = [
        .init(
            keywords: ["routeros"],
            formFactor: .router,
            rawType: "routeros",
            confidence: .high,
            reason: "HTTP fingerprint indicates RouterOS"
        ),
        .init(
            keywords: ["tp-link", "tplink", "archer"],
            formFactor: .router,
            rawType: "tplink_router",
            confidence: .high,
            reason: "HTTP fingerprint indicates TP-Link router"
        ),
        .init(
            keywords: ["asus"],
            formFactor: .router,
            rawType: "asus_router",
            confidence: .high,
            reason: "HTTP fingerprint indicates ASUS router"
        ),
        .init(
            keywords: ["d-link", "dlink"],
            formFactor: .router,
            rawType: "dlink_router",
            confidence: .high,
            reason: "HTTP fingerprint indicates D-Link router"
        ),
        .init(
            keywords: ["netgear"],
            formFactor: .router,
            rawType: "netgear_router",
            confidence: .high,
            reason: "HTTP fingerprint indicates Netgear router"
        ),
        .init(
            keywords: ["miwifi"],
            formFactor: .router,
            rawType: "xiaomi_router",
            confidence: .high,
            reason: "HTTP fingerprint indicates Xiaomi MIWIFI router"
        ),
        .init(
            keywords: ["synology"],
            formFactor: .server,
            rawType: "synology_nas",
            confidence: .high,
            reason: "HTTP fingerprint indicates Synology"
        ),
        .init(
            keywords: ["airport", "time capsule"],
            formFactor: .router,
            rawType: "airport",
            confidence: .medium,
            reason: "HTTP fingerprint indicates AirPort base station"
        )
    ]
}
