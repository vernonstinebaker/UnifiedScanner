import Foundation

// Attribution: Concept blended from netscan ServiceMapper & Bonjour service name formatting.

public enum ServiceDeriver {
    static let wellKnownPorts: [Int: (NetworkService.ServiceType, String)] = [
        80: (.http, "HTTP"),
        443: (.https, "HTTPS"),
        22: (.ssh, "SSH"),
        53: (.dns, "DNS"),
        139: (.smb, "SMB"),
        445: (.smb, "SMB"),
        515: (.printer, "LPD"),
        631: (.ipp, "IPP"),
        3689: (.airplayAudio, "DAAP"),
        7000: (.airplay, "AirPlay")
    ]

    private struct NormalizationRule {
        let tokens: [String]
        let type: NetworkService.ServiceType
        let name: String
    }

    private static let normalizationRules: [NormalizationRule] = [
        .init(tokens: ["airplay"], type: .airplay, name: "AirPlay"),
        .init(tokens: ["_raop."], type: .airplayAudio, name: "AirPlay Audio"),
        .init(tokens: ["homekit", "hap"], type: .homekit, name: "HomeKit"),
        .init(tokens: ["_ssh."], type: .ssh, name: "SSH"),
        .init(tokens: ["_https."], type: .https, name: "HTTPS"),
        .init(tokens: ["_http."], type: .http, name: "HTTP"),
        .init(tokens: ["_ipp."], type: .ipp, name: "IPP"),
        .init(tokens: ["_printer."], type: .printer, name: "Printer"),
        .init(tokens: ["_spotify."], type: .spotify, name: "Spotify"),
        .init(tokens: ["_chromecast.", "_googlecast."], type: .chromecast, name: "Chromecast"),
        .init(tokens: ["_rfb."], type: .vnc, name: "VNC"),
        .init(tokens: ["_sftp-ssh."], type: .ssh, name: "SFTP/SSH"),
        .init(tokens: ["_afpovertcp."], type: .other, name: "AFP File Sharing"),
        .init(tokens: ["_workstation."], type: .other, name: "Workstation"),
        .init(tokens: ["_device-info."], type: .other, name: "Device Info"),
        .init(tokens: ["_companion-link."], type: .other, name: "Companion Link"),
        .init(tokens: ["_remotepairing."], type: .other, name: "Remote Pairing"),
        .init(tokens: ["_touch-able."], type: .other, name: "Touch Able"),
        .init(tokens: ["_sleep-proxy."], type: .other, name: "Sleep Proxy"),
        .init(tokens: ["_apple-mobdev2."], type: .other, name: "Apple Dev")
    ]

    static func normalize(rawType: String) -> (NetworkService.ServiceType, String) {
        let lower = rawType.lowercased()
        if let match = normalizationRules.first(where: { rule in rule.tokens.contains { lower.contains($0) } }) {
            return (match.type, match.name)
        }
        let fallback = rawType.components(separatedBy: ".").first?
            .trimmingCharacters(in: CharacterSet(charactersIn: "_")) ?? rawType
        return (.other, fallback)
    }

    public static func displayServices(services: [NetworkService], openPorts: [Port]) -> [NetworkService] {
        var collected: [ServiceKey: NetworkService] = [:]

        for svc in services {
            let key = ServiceKey(type: svc.type, port: svc.port)
            if let existing = collected[key] {
                if svc.name.count > existing.name.count { collected[key] = svc }
            } else {
                collected[key] = svc
            }
        }

        for port in openPorts where port.status == .open {
            if let mapped = wellKnownPorts[port.number] {
                let key = ServiceKey(type: mapped.0, port: port.number)
                if collected[key] == nil {
                    collected[key] = NetworkService(
                        name: mapped.1,
                        type: mapped.0,
                        rawType: nil,
                        port: port.number,
                        isStandardPort: true
                    )
                }
            }
        }

        return collected.values.sorted { lhs, rhs in
            if lhs.type == rhs.type {
                if lhs.port == rhs.port { return lhs.name < rhs.name }
                return (lhs.port ?? Int.max) < (rhs.port ?? Int.max)
            }
            return lhs.type.sortIndex < rhs.type.sortIndex
        }
    }

    public static func makeService(fromRaw rawType: String, port: Int?) -> NetworkService {
        let (serviceType, name) = normalize(rawType: rawType)
        let standard = port.map { wellKnownPorts[$0]?.0 == serviceType } ?? false
        return NetworkService(name: name, type: serviceType, rawType: rawType, port: port, isStandardPort: standard)
    }

    private struct ServiceKey: Hashable {
        let type: NetworkService.ServiceType
        let port: Int?
    }
}

extension NetworkService.ServiceType {
    var sortIndex: Int {
        Self.allCases.firstIndex(of: self) ?? Self.allCases.count
    }
}
