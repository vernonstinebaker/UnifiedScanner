import Foundation

public enum LaunchMode: Equatable, Sendable {
    case live
    case demoFixtures
    case emptyState
    case offlineError
    case disabledDiscovery

    public static func from(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        arguments: [String] = ProcessInfo.processInfo.arguments
    ) -> LaunchMode {
        if environment["UNIFIEDSCANNER_OFFLINE_ERROR"] == "1" || arguments.contains("--offline-error") {
            return .offlineError
        }
        if environment["UNIFIEDSCANNER_EMPTY_STATE"] == "1" || arguments.contains("--empty-state") {
            return .emptyState
        }
        if environment["UNIFIEDSCANNER_DEMO_FIXTURES"] == "1" || arguments.contains("--demo-fixtures") {
            return .demoFixtures
        }
        if
            environment["UNIFIEDSCANNER_DISABLE_NETWORK_DISCOVERY"] == "1"
            || arguments.contains("--disable-discovery")
        {
            return .disabledDiscovery
        }
        return .live
    }

    public var disablesNetworkDiscovery: Bool {
        self != .live
    }
}

/// Synthetic RFC-5737 / locally-administered MAC fixtures for previews, tests, and screenshots.
public enum DemoFixtures {
    public static func devices(referenceDate: Date = Date()) -> [Device] {
        [
            makeGateway(now: referenceDate),
            makeWorkstation(now: referenceDate),
            makeDesktopServer(now: referenceDate),
            makeNAS(now: referenceDate),
            makeAppleTV(now: referenceDate),
            makeHomePod(now: referenceDate),
            makePrinter(now: referenceDate),
            makeSmartPlug(now: referenceDate),
            makeCamera(now: referenceDate),
            makeOfflineArchiveNode(now: referenceDate)
        ]
    }

    private static func makeGateway(now: Date) -> Device {
        Device(
            id: "02:00:00:00:00:01",
            primaryIP: "192.0.2.1",
            ips: ["192.0.2.1", "2001:db8::1"],
            hostname: "gateway.example.local",
            macAddress: "02:00:00:00:00:01",
            vendor: "Ubiquiti",
            modelHint: "Cloud Gateway Ultra",
            classification: .init(
                formFactor: .router,
                rawType: "ubiquiti_unifi",
                confidence: .high,
                reason: "HTTP title indicates Ubiquiti UniFi controller (authoritative)",
                sources: ["http.title", "vendor:network"]
            ),
            name: "Core Gateway",
            discoverySources: [.arp, .ping, .httpProbe],
            rttMillis: 1.2,
            services: [
                ServiceDeriver.makeService(fromRaw: "_https._tcp.", port: 443),
                ServiceDeriver.makeService(fromRaw: "_ssh._tcp.", port: 22)
            ],
            openPorts: [
                Port(number: 22, serviceName: "ssh", description: "SSH", status: .open, lastSeenOpen: now),
                Port(number: 443, serviceName: "https", description: "HTTPS", status: .open, lastSeenOpen: now)
            ],
            fingerprints: [
                "http.server": "UniFi OS",
                "http.title": "UniFi Network Console",
                "https.cert.cn": "gateway.example.local"
            ],
            firstSeen: now.addingTimeInterval(-86400 * 14),
            lastSeen: now.addingTimeInterval(-12),
            isOnlineOverride: true
        )
    }

    private static func makeWorkstation(now: Date) -> Device {
        Device(
            id: "02:00:00:00:00:14",
            primaryIP: "192.0.2.20",
            ips: ["192.0.2.20", "2001:db8::20"],
            hostname: "studio-macbook.example.local",
            macAddress: "02:00:00:00:00:14",
            vendor: "Apple",
            modelHint: "MacBookPro18,3",
            classification: .init(
                formFactor: .laptop,
                rawType: "macbook_pro",
                confidence: .high,
                reason: "Fingerprint model maps to Apple database (MacBook Pro) (authoritative)",
                sources: ["fingerprint:model", "apple:database"]
            ),
            name: "Studio MacBook Pro",
            discoverySources: [.mdns, .arp, .ping],
            rttMillis: 3.4,
            services: [
                ServiceDeriver.makeService(fromRaw: "_ssh._tcp.", port: 22),
                ServiceDeriver.makeService(fromRaw: "_airplay._tcp.", port: 7000),
                ServiceDeriver.makeService(fromRaw: "_smb._tcp.", port: 445)
            ],
            openPorts: [
                Port(number: 22, serviceName: "ssh", description: "Remote Login", status: .open, lastSeenOpen: now),
                Port(number: 445, serviceName: "smb", description: "File Sharing", status: .open, lastSeenOpen: now)
            ],
            fingerprints: [
                "model": "MacBookPro18,3",
                "ssh.hostkey.ed25519.sha256": "demoEd25519FingerprintPlaceholder=="
            ],
            firstSeen: now.addingTimeInterval(-86400 * 5),
            lastSeen: now.addingTimeInterval(-8),
            isOnlineOverride: true
        )
    }

    private static func makeDesktopServer(now: Date) -> Device {
        Device(
            id: "02:00:00:00:00:1E",
            primaryIP: "192.0.2.30",
            ips: ["192.0.2.30"],
            hostname: "build-mini.example.local",
            macAddress: "02:00:00:00:00:1E",
            vendor: "Apple",
            modelHint: "Mac14,12",
            classification: .init(
                formFactor: .computer,
                rawType: "mac_mini",
                confidence: .high,
                reason: "Fingerprint model maps to Apple database (Mac mini) (authoritative)",
                sources: ["fingerprint:model", "apple:database"]
            ),
            name: "Lab Mac mini",
            discoverySources: [.mdns, .arp, .portScan],
            rttMillis: 0.9,
            services: [
                ServiceDeriver.makeService(fromRaw: "_ssh._tcp.", port: 22),
                ServiceDeriver.makeService(fromRaw: "_rfb._tcp.", port: 5900),
                ServiceDeriver.makeService(fromRaw: "_http._tcp.", port: 8080)
            ],
            openPorts: [
                Port(number: 22, serviceName: "ssh", description: "Remote Login", status: .open, lastSeenOpen: now),
                Port(number: 5900, serviceName: "vnc", description: "Screen Sharing", status: .open, lastSeenOpen: now),
                Port(number: 8080, serviceName: "http", description: "Status API", status: .open, lastSeenOpen: now)
            ],
            fingerprints: ["model": "Mac14,12", "http.server": "DemoServer/1.0"],
            firstSeen: now.addingTimeInterval(-86400 * 30),
            lastSeen: now.addingTimeInterval(-4),
            isOnlineOverride: true
        )
    }

    private static func makeNAS(now: Date) -> Device {
        Device(
            id: "02:00:00:00:00:28",
            primaryIP: "192.0.2.40",
            ips: ["192.0.2.40"],
            hostname: "storage-nas.example.local",
            macAddress: "02:00:00:00:00:28",
            vendor: "Synology",
            modelHint: "DS923+",
            classification: .init(
                formFactor: .server,
                rawType: "synology_nas",
                confidence: .high,
                reason: "HTTP title indicates Synology appliance (authoritative)",
                sources: ["http.title", "service:smb_or_ports"]
            ),
            name: "Storage NAS",
            discoverySources: [.arp, .portScan, .httpProbe],
            rttMillis: 2.1,
            services: [
                ServiceDeriver.makeService(fromRaw: "_smb._tcp.", port: 445),
                ServiceDeriver.makeService(fromRaw: "_https._tcp.", port: 5001),
                ServiceDeriver.makeService(fromRaw: "_ssh._tcp.", port: 22)
            ],
            openPorts: [
                Port(number: 22, serviceName: "ssh", description: "SSH", status: .open, lastSeenOpen: now),
                Port(number: 80, serviceName: "http", description: "HTTP", status: .open, lastSeenOpen: now),
                Port(number: 443, serviceName: "https", description: "HTTPS", status: .open, lastSeenOpen: now),
                Port(number: 445, serviceName: "smb", description: "SMB", status: .open, lastSeenOpen: now)
            ],
            fingerprints: [
                "http.server": "nginx",
                "http.title": "Synology DiskStation",
                "https.cert.cn": "storage-nas.example.local"
            ],
            firstSeen: now.addingTimeInterval(-86400 * 60),
            lastSeen: now.addingTimeInterval(-19),
            isOnlineOverride: true
        )
    }

    private static func makeAppleTV(now: Date) -> Device {
        Device(
            id: "02:00:00:00:00:34",
            primaryIP: "192.0.2.52",
            ips: ["192.0.2.52"],
            hostname: "lounge-apple-tv.example.local",
            macAddress: "02:00:00:00:00:34",
            vendor: "Apple",
            modelHint: "AppleTV14,1",
            classification: .init(
                formFactor: .tv,
                rawType: "apple_tv",
                confidence: .high,
                reason: "Fingerprint model maps to Apple database (Apple TV) (authoritative)",
                sources: ["fingerprint:model", "mdns:airplay"]
            ),
            name: "Lounge Apple TV",
            discoverySources: [.mdns, .ping],
            rttMillis: 4.8,
            services: [
                ServiceDeriver.makeService(fromRaw: "_airplay._tcp.", port: 7000),
                ServiceDeriver.makeService(fromRaw: "_raop._tcp.", port: 7000),
                ServiceDeriver.makeService(fromRaw: "_hap._tcp.", port: 51827)
            ],
            openPorts: [
                Port(number: 7000, serviceName: "airplay", description: "AirPlay", status: .open, lastSeenOpen: now)
            ],
            fingerprints: ["model": "AppleTV14,1"],
            firstSeen: now.addingTimeInterval(-86400 * 10),
            lastSeen: now.addingTimeInterval(-22),
            isOnlineOverride: true
        )
    }
}
