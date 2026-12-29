import Foundation

enum DeviceDetailAction: Equatable {
    case openURL(URL)
    case copy(String)
}

@MainActor
@Observable
final class DeviceDetailViewModel {
    struct PortInteraction: Equatable {
        let accessibilityLabel: String
        let action: DeviceDetailAction
    }

    private(set) var device: Device

    init(device: Device) {
        self.device = device
    }

    func update(device: Device) {
        self.device = device
    }

    func interaction(for port: Port) -> PortInteraction? {
        guard port.status == .open, let host = hostForPortAction() else { return nil }

        if
            let type = inferredServiceType(for: port),
            let interaction = typedInteraction(for: type, host: host, port: port.number)
        {
            return interaction
        }

        let fallback = "\(host):\(port.number)"
        return PortInteraction(accessibilityLabel: "Copy \(fallback)", action: .copy(fallback))
    }

    private func typedInteraction(
        for type: NetworkService.ServiceType,
        host: String,
        port: Int
    ) -> PortInteraction? {
        switch type {
        case .http:
            return urlFor(scheme: "http", host: host, port: port).map {
                PortInteraction(accessibilityLabel: "Open HTTP port \(port) on \(host)", action: .openURL($0))
            }
        case .https:
            return urlFor(scheme: "https", host: host, port: port).map {
                PortInteraction(accessibilityLabel: "Open HTTPS port \(port) on \(host)", action: .openURL($0))
            }
        case .ftp:
            return urlFor(scheme: "ftp", host: host, port: port).map {
                PortInteraction(accessibilityLabel: "Open FTP port \(port) on \(host)", action: .openURL($0))
            }
        case .ssh:
            let command = port == 22 ? "ssh \(host)" : "ssh -p \(port) \(host)"
            return PortInteraction(accessibilityLabel: "Copy SSH command for \(host)", action: .copy(command))
        case .smb:
            return urlFor(scheme: "smb", host: host, port: port).map {
                PortInteraction(accessibilityLabel: "Open SMB share on \(host)", action: .openURL($0))
            }
        case .vnc:
            return urlFor(scheme: "vnc", host: host, port: port).map {
                PortInteraction(accessibilityLabel: "Open VNC session to \(host)", action: .openURL($0))
            }
        case .telnet:
            let command = "telnet \(host) \(port)"
            return PortInteraction(accessibilityLabel: "Copy telnet command for \(host)", action: .copy(command))
        default:
            return nil
        }
    }

    private func hostForPortAction() -> String? {
        if let hostname = device.hostname, !hostname.isEmpty { return hostname }
        return device.bestDisplayIP ?? device.primaryIP
    }

    private func urlFor(scheme: String, host: String, port: Int) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        if shouldSpecifyPort(for: scheme, port: port) {
            components.port = port
        }
        return components.url
    }

    private func shouldSpecifyPort(for scheme: String, port: Int) -> Bool {
        switch scheme {
        case "http": port != 80
        case "https": port != 443
        case "ftp": port != 21
        case "smb": port != 445
        case "vnc": port != 5900
        default: true
        }
    }

    private func inferredServiceType(for port: Port) -> NetworkService.ServiceType? {
        if let mapped = ServiceDeriver.wellKnownPorts[port.number]?.0 {
            return mapped
        }
        let name = port.serviceName.lowercased()
        if name.contains("https") { return .https }
        if name.contains("http") { return .http }
        if name.contains("ssh") { return .ssh }
        if name.contains("ftp") { return .ftp }
        if name.contains("smb") || name.contains("cifs") { return .smb }
        if name.contains("vnc") || name.contains("rfb") { return .vnc }
        if name.contains("telnet") { return .telnet }
        if name.contains("ipp") { return .ipp }
        if name.contains("printer") { return .printer }
        return nil
    }
}
