import Foundation
#if os(iOS) || os(macOS)
    import CoreLocation
#endif
#if os(iOS)
    import NetworkExtension
    import SystemConfiguration.CaptiveNetwork
#elseif os(macOS)
    import CoreWLAN
#endif

@MainActor
protocol NetworkStatusProviding: AnyObject {
    var networkDescription: String { get }
    var ipDescription: String { get }
    var wifiDisplay: String { get }
    var interface: NetworkInterfaceDetails? { get }
    func refresh()
}

struct NetworkInterfaceDetails: Equatable, Sendable {
    let name: String
    let ipAddress: String
    let netmask: String
    let prefix: Int
    let networkAddress: String
    let broadcastAddress: String
    fileprivate let ipRaw: UInt32
    fileprivate let netmaskRaw: UInt32

    var cidrDescription: String { "\(networkAddress)/\(prefix)" }
    var networkAddressOnly: String { networkAddress }

    var isPrivateIPv4: Bool {
        let value = ipRaw
        if (value & 0xFF00_0000) == 0x0A00_0000 { return true }
        if (value & 0xFFF0_0000) == 0xAC10_0000 { return true }
        if (value & 0xFFFF_0000) == 0xC0A8_0000 { return true }
        return false
    }

    static func demo() -> NetworkInterfaceDetails {
        NetworkInterfaceDetails(
            name: "en0",
            ipAddress: "192.0.2.20",
            netmask: "255.255.255.0",
            prefix: 24,
            networkAddress: "192.0.2.0",
            broadcastAddress: "192.0.2.255",
            ipRaw: 0xC000_0214,
            netmaskRaw: 0xFFFF_FF00
        )
    }
}

enum NetworkInterfaceResolver {
    static func primaryIPv4Interface() -> NetworkInterfaceDetails? {
        let interfaces = collectInterfaces()
        guard !interfaces.isEmpty else { return nil }

        var candidateNames = preferredInterfaceNames()
        for detail in interfaces where !candidateNames.contains(detail.name) {
            candidateNames.append(detail.name)
        }

        let grouped = Dictionary(grouping: interfaces, by: \.name)
        for name in candidateNames {
            guard let matches = grouped[name] else { continue }
            if let privateMatch = matches.first(where: \.isPrivateIPv4) { return privateMatch }
            if let first = matches.first { return first }
        }
        return interfaces.first(where: \.isPrivateIPv4) ?? interfaces.first
    }

    private static func collectInterfaces() -> [NetworkInterfaceDetails] {
        var details: [NetworkInterfaceDetails] = []
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let start = ifaddr else { return details }
        defer { freeifaddrs(ifaddr) }

        var pointer: UnsafeMutablePointer<ifaddrs>? = start
        while let current = pointer?.pointee {
            defer { pointer = current.ifa_next }
            if let detail = extractInterface(from: current) {
                details.append(detail)
            }
        }
        return details
    }

    private static func extractInterface(from current: ifaddrs) -> NetworkInterfaceDetails? {
        guard let addrPtr = current.ifa_addr, let maskPtr = current.ifa_netmask else { return nil }
        let flags = Int32(current.ifa_flags)
        guard
            (flags & IFF_UP) == IFF_UP, (flags & IFF_LOOPBACK) != IFF_LOOPBACK,
            addrPtr.pointee.sa_family == sa_family_t(AF_INET) else { return nil }

        let ifName = decodeCString(current.ifa_name, context: "NetworkInterfaceResolver.ifname") ?? ""
        let disallowed = ["pdp", "ipsec", "utun", "lo", "gif", "awdl"]
        guard !disallowed.contains(where: { ifName.hasPrefix($0) }) else { return nil }

        var addrIn = addrPtr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
        var maskIn = maskPtr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }

        var addrBuffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
        var maskBuffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
        guard
            inet_ntop(AF_INET, &addrIn.sin_addr, &addrBuffer, socklen_t(INET_ADDRSTRLEN)) != nil,
            inet_ntop(AF_INET, &maskIn.sin_addr, &maskBuffer, socklen_t(INET_ADDRSTRLEN)) != nil else
        {
            return nil
        }

        let ipString = decodeBuffer(&addrBuffer, context: "NetworkInterfaceResolver.ip") ?? ""
        guard !ipString.hasPrefix("169.254.") else { return nil }
        let netmaskString = decodeBuffer(&maskBuffer, context: "NetworkInterfaceResolver.netmask") ?? ""
        guard
            let ipRaw = IPv4Parser.addressToUInt32(ipString),
            let maskRaw = IPv4Parser.addressToUInt32(netmaskString) else { return nil }

        let networkRaw = ipRaw & maskRaw
        let broadcastRaw = networkRaw | (UInt32.max ^ maskRaw)
        let prefix = maskRaw == 0 ? 0 : maskRaw.nonzeroBitCount
        return NetworkInterfaceDetails(
            name: ifName,
            ipAddress: ipString,
            netmask: netmaskString,
            prefix: prefix,
            networkAddress: IPv4Parser.uint32ToAddress(networkRaw),
            broadcastAddress: IPv4Parser.uint32ToAddress(broadcastRaw),
            ipRaw: ipRaw,
            netmaskRaw: maskRaw
        )
    }

    private static func preferredInterfaceNames() -> [String] {
        var names: [String] = []
        #if os(iOS)
            names = ["en0", "en1", "en2", "bridge0"]
        #elseif os(macOS)
            if let primary = CWWiFiClient.shared().interface()?.interfaceName {
                names.append(primary)
            }
            if let interfaces = CWWiFiClient.shared().interfaces() {
                for interface in interfaces {
                    if let name = interface.interfaceName { names.append(name) }
                }
            }
            names.append(contentsOf: ["en0", "en1", "en2", "bridge0"])
        #endif
        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }
    }
}

@MainActor
@Observable
final class NetworkInfoService: NSObject, NetworkStatusProviding {
    private(set) var interface: NetworkInterfaceDetails?
    private(set) var wifiDisplay: String = "—"

    @ObservationIgnored private let fixedInterface: NetworkInterfaceDetails?
    @ObservationIgnored private let fixedWiFi: String?
    @ObservationIgnored private let forcesOffline: Bool

    #if os(iOS)
        @ObservationIgnored private var locationManager: CLLocationManager?
        @ObservationIgnored private var isLocationPermissionGranted = false
    #endif

    init(
        demoInterface: NetworkInterfaceDetails? = nil,
        demoWiFi: String? = nil,
        forcesOffline: Bool = false
    ) {
        fixedInterface = demoInterface
        fixedWiFi = demoWiFi
        self.forcesOffline = forcesOffline
        super.init()

        if !forcesOffline, demoInterface == nil {
            #if os(iOS)
                let manager = CLLocationManager()
                locationManager = manager
                manager.delegate = self
                updateAuthorizationStatus(manager.authorizationStatus)
                manager.requestWhenInUseAuthorization()
            #endif
        }
        refresh()
    }

    func refresh() {
        if forcesOffline {
            interface = nil
            wifiDisplay = "Offline"
            return
        }
        if let fixedInterface {
            interface = fixedInterface
            wifiDisplay = fixedWiFi ?? "Studio Demo Wi-Fi"
            return
        }
        interface = NetworkInterfaceResolver.primaryIPv4Interface()
        updateWiFiDisplay()
    }

    var networkDescription: String {
        guard let detail = interface else { return "No active network" }
        return detail.networkAddressOnly
    }

    var ipDescription: String {
        guard let detail = interface else { return "Not available" }
        return detail.ipAddress
    }

    private func updateWiFiDisplay() {
        guard interface != nil else {
            wifiDisplay = "Not available"
            return
        }
        #if os(iOS)
            guard isLocationPermissionGranted else {
                wifiDisplay = "Location required"
                return
            }
            wifiDisplay = "Loading..."
            fetchSSIDForIOS { [weak self] ssid in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if let ssid, !ssid.isEmpty {
                        wifiDisplay = ssid
                    } else if ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] != nil {
                        wifiDisplay = "Simulator (Wi-Fi limited)"
                    } else {
                        wifiDisplay = "Wi-Fi not detected"
                    }
                }
            }
        #elseif os(macOS)
            wifiDisplay = macSSIDDisplayValue()
        #else
            wifiDisplay = "Not available"
        #endif
    }
}

#if os(iOS)
    @MainActor
    private extension NetworkInfoService {
        func fetchSSIDForIOS(completion: @escaping @Sendable (String?) -> Void) {
            if let supportedInterfaces = CNCopySupportedInterfaces() as? [String] {
                for interface in supportedInterfaces {
                    if
                        let info = CNCopyCurrentNetworkInfo(interface as CFString) as? [String: Any],
                        let ssid = info[kCNNetworkInfoKeySSID as String] as? String,
                        !ssid.isEmpty
                    {
                        completion(ssid)
                        return
                    }
                }
            }
            NEHotspotNetwork.fetchCurrent { network in
                if let ssid = network?.ssid, !ssid.isEmpty {
                    completion(ssid)
                } else if ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] != nil {
                    completion("Simulator (Wi-Fi limited)")
                } else {
                    completion(nil)
                }
            }
        }

        func updateAuthorizationStatus(_ status: CLAuthorizationStatus) {
            let wasGranted = isLocationPermissionGranted
            switch status {
            case .authorizedAlways, .authorizedWhenInUse:
                isLocationPermissionGranted = true
                if !wasGranted { refresh() } else { updateWiFiDisplay() }
            case .denied:
                isLocationPermissionGranted = false
                wifiDisplay = "Location denied"
            case .restricted:
                isLocationPermissionGranted = false
                wifiDisplay = "Location restricted"
            case .notDetermined:
                isLocationPermissionGranted = false
                wifiDisplay = "Location required"
            @unknown default:
                isLocationPermissionGranted = false
                wifiDisplay = "Not available"
            }
        }
    }

    @MainActor
    extension NetworkInfoService: CLLocationManagerDelegate {
        func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
            updateAuthorizationStatus(manager.authorizationStatus)
        }

        func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
            updateAuthorizationStatus(status)
        }
    }
#endif

#if os(macOS)
    private extension NetworkInfoService {
        func macSSIDDisplayValue() -> String {
            let client = CWWiFiClient.shared()
            if let ssid = client.interface()?.ssid(), !ssid.isEmpty { return ssid }
            if let interfaces = client.interfaces() {
                for interface in interfaces {
                    if let ssid = interface.ssid(), !ssid.isEmpty { return ssid }
                }
            }
            switch CLLocationManager().authorizationStatus {
            case .denied, .restricted:
                return "Location denied"
            case .notDetermined:
                return "Location required"
            default:
                break
            }
            if !CLLocationManager.locationServicesEnabled() { return "Location disabled" }
            if client.interface()?.ssid() == nil { return "Ethernet / No Wi-Fi" }
            return "Wi-Fi not detected"
        }
    }
#endif
