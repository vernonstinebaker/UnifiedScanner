import Foundation

enum SnapshotMerge {
    static func mergeDevices(existing: Device, incoming: Device, now: Date) -> Device {
        var result = existing
        if result.primaryIP == nil, let incomingPrimary = incoming.primaryIP {
            result.primaryIP = incomingPrimary
        }
        result.ips.formUnion(incoming.ips)
        result.discoverySources.formUnion(incoming.discoverySources)
        applyScalarFields(from: incoming, to: &result)

        if !incoming.services.isEmpty || !incoming.openPorts.isEmpty {
            result.services = mergeServices(existing: result.services, incoming: incoming.services)
            result.openPorts = mergePorts(existing: result.openPorts, incoming: incoming.openPorts)
        }

        if let incomingFP = incoming.fingerprints {
            mergeFingerprints(incomingFP, into: &result)
        }

        result.lastSeen = incoming.lastSeen ?? now
        if result.firstSeen == nil { result.firstSeen = incoming.firstSeen ?? now }
        result.isOnlineOverride = incoming.isOnlineOverride
        return result
    }

    static func sanitize(
        device: Device,
        localNetworks: [IPv4Network],
        allowDocumentationRanges: Bool,
        ouiLookup: OUILookupProviding
    ) -> Device? {
        let filteredIPs = Set(device.ips.compactMap { ip -> String? in
            shouldKeepIP(ip, localNetworks: localNetworks, allowDocumentationRanges: allowDocumentationRanges)
                ? ip.trimmingCharacters(in: .whitespacesAndNewlines)
                : nil
        })

        var sanitized = device
        if
            let primary = device.primaryIP,
            shouldKeepIP(primary, localNetworks: localNetworks, allowDocumentationRanges: allowDocumentationRanges)
        {
            sanitized.primaryIP = primary.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            sanitized.primaryIP = filteredIPs.min()
        }
        sanitized.ips = filteredIPs

        enrichVendorIfMissing(&sanitized, ouiLookup: ouiLookup)
        if sanitized.primaryIP == nil, sanitized.ips.isEmpty {
            LoggingService.debug(
                "snapshot: sanitize drop device id=\(device.id) no valid IPs left",
                category: .snapshot
            )
            return nil
        }
        return sanitized
    }

    static func shouldKeepIP(
        _ ip: String,
        localNetworks: [IPv4Network],
        allowDocumentationRanges: Bool
    ) -> Bool {
        let trimmed = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("127."), trimmed != "::1" else { return false }
        if trimmed.contains(":") { return true }
        if trimmed.hasSuffix(".255") { return false }
        if let value = IPv4Parser.addressToUInt32(trimmed) {
            for net in localNetworks {
                let broadcast = (net.networkAddress & net.netmask) | (~net.netmask)
                if value == broadcast { return false }
            }
        }
        return isLocalIPv4(trimmed, localNetworks: localNetworks, allowDocumentationRanges: allowDocumentationRanges)
    }

    private static func isLocalIPv4(
        _ ip: String,
        localNetworks: [IPv4Network],
        allowDocumentationRanges: Bool
    ) -> Bool {
        guard !ip.hasPrefix("169.254."), !ip.hasSuffix(".255") else { return false }
        if ip.hasPrefix("192.168.") || ip.hasPrefix("10.") || ip.hasPrefix("172.") { return true }
        if
            allowDocumentationRanges,
            ip.hasPrefix("192.0.2.") || ip.hasPrefix("198.51.100.") || ip.hasPrefix("203.0.113.")
        {
            return true
        }
        guard let value = IPv4Parser.addressToUInt32(ip) else { return false }
        if localNetworks.isEmpty { return true }
        return localNetworks.contains { (value & $0.netmask) == $0.networkAddress }
    }

    private static func applyScalarFields(from incoming: Device, to result: inout Device) {
        if let host = incoming.hostname, !host.isEmpty { result.hostname = host }
        if let mac = incoming.macAddress, !mac.isEmpty { result.macAddress = mac }
        if let vendor = incoming.vendor, !vendor.isEmpty { result.vendor = vendor }
        if let model = incoming.modelHint, !model.isEmpty { result.modelHint = model }
        if let rtt = incoming.rttMillis { result.rttMillis = rtt }
        if let userName = incoming.name, !userName.isEmpty { result.name = userName }
    }

    private static func mergeFingerprints(_ incomingFP: [String: String], into result: inout Device) {
        var mergedFP = result.fingerprints ?? [:]
        for (key, value) in incomingFP where !value.isEmpty {
            mergedFP[key] = value
        }
        result.fingerprints = mergedFP
        let extracted = VendorModelExtractorService.extract(from: mergedFP)
        if (result.vendor ?? "").isEmpty, let derivedVendor = extracted.vendor, !derivedVendor.isEmpty {
            result.vendor = derivedVendor
        }
        if (result.modelHint ?? "").isEmpty, let derivedModel = extracted.model, !derivedModel.isEmpty {
            result.modelHint = derivedModel
        }
    }

    private static func enrichVendorIfMissing(_ sanitized: inout Device, ouiLookup: OUILookupProviding) {
        guard (sanitized.vendor ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if let fingerprints = sanitized.fingerprints {
            let extracted = VendorModelExtractorService.extract(from: fingerprints)
            if let vendor = extracted.vendor, !vendor.isEmpty { sanitized.vendor = vendor }
            if (sanitized.modelHint ?? "").isEmpty, let model = extracted.model, !model.isEmpty {
                sanitized.modelHint = model
            }
        }
        if
            (sanitized.vendor ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            let mac = sanitized.macAddress,
            let vendor = ouiLookup.vendorFor(mac: mac)
        {
            sanitized.vendor = vendor
        }
    }

    private static func mergeServices(existing: [NetworkService], incoming: [NetworkService]) -> [NetworkService] {
        var serviceMap: [String: NetworkService] = [:]
        for service in existing + incoming {
            let key = "\(service.type.rawValue)|\(service.port ?? -1)"
            if let current = serviceMap[key] {
                if service.name.count > current.name.count { serviceMap[key] = service }
            } else {
                serviceMap[key] = service
            }
        }
        return serviceMap.values.sorted { lhs, rhs in
            if lhs.type == rhs.type { return (lhs.port ?? 0) < (rhs.port ?? 0) }
            return lhs.type.rawValue < rhs.type.rawValue
        }
    }

    private static func mergePorts(existing: [Port], incoming: [Port]) -> [Port] {
        func priority(_ status: Port.Status) -> Int {
            switch status {
            case .open: 0
            case .filtered: 1
            case .closed: 2
            }
        }
        var portMap: [String: Port] = [:]
        for port in existing + incoming {
            let key = "\(port.number)/\(port.transport)"
            if let current = portMap[key] {
                if priority(port.status) < priority(current.status) { portMap[key] = port }
            } else {
                portMap[key] = port
            }
        }
        return portMap.values.sorted { $0.number < $1.number }
    }
}
