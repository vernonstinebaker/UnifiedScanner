import Foundation

enum VendorModelExtractorService {
    struct Result { let vendor: String?
        let model: String?
    }

    static func extract(from fingerprints: [String: String], hostname: String? = nil) -> Result {
        var allData = fingerprints
        if let hostname, !hostname.isEmpty {
            allData["hostname"] = hostname.lowercased()
        }
        var lower: [String: String] = [:]
        for (k, v) in allData { lower[k.lowercased()] = v }
        let vendorKeys = ["vendor", "manufacturer", "brand", "manu", "mf", "company"]
        let modelKeys = ["model", "devicemodel", "md", "mdl", "modelname", "product", "ty", "am"]
        var vendor: String?
        var model: String?
        for k in vendorKeys { if let v = lower[k], !v.isEmpty { vendor = v
            break
        } }
        for k in modelKeys { if let v = lower[k], !v.isEmpty { model = v
            break
        } }
        if model == nil, let ty = lower["ty"], !ty.isEmpty { model = ty }
        if vendor == nil {
            let appleIndicators: [String] = ["am", "acl", "act", "at"]
            if appleIndicators.contains(where: { lower[$0] != nil }) {
                vendor = "Apple"
            }
        }
        return Result(vendor: vendor, model: model)
    }
}
