import Foundation

extension DemoFixtures {
    static func makeHomePod(now: Date) -> Device {
        Device(
            id: "02:00:00:00:00:3D",
            primaryIP: "192.0.2.61",
            ips: ["192.0.2.61"],
            hostname: "desk-homepod.example.local",
            macAddress: "02:00:00:00:00:3D",
            vendor: "Apple",
            modelHint: "AudioAccessory5,1",
            classification: .init(
                formFactor: .speaker,
                rawType: "homepod_mini",
                confidence: .high,
                reason: "Fingerprint indicates HomePod (authoritative)",
                sources: ["fingerprint:model"]
            ),
            name: "Desk HomePod mini",
            discoverySources: [.mdns, .ping],
            rttMillis: 6.3,
            services: [
                ServiceDeriver.makeService(fromRaw: "_raop._tcp.", port: 7000),
                ServiceDeriver.makeService(fromRaw: "_hap._tcp.", port: 51827)
            ],
            fingerprints: ["model": "AudioAccessory5,1"],
            firstSeen: now.addingTimeInterval(-86400 * 8),
            lastSeen: now.addingTimeInterval(-31),
            isOnlineOverride: true
        )
    }

    static func makePrinter(now: Date) -> Device {
        Device(
            id: "02:00:00:00:00:46",
            primaryIP: "192.0.2.70",
            ips: ["192.0.2.70"],
            hostname: "office-printer.example.local",
            macAddress: "02:00:00:00:00:46",
            vendor: "HP",
            modelHint: "LaserJet Pro M404dn",
            classification: .init(
                formFactor: .printer,
                rawType: "network_printer",
                confidence: .high,
                reason: "Printer service + known vendor",
                sources: ["service:printer", "vendor:printer"]
            ),
            name: "Office LaserJet",
            discoverySources: [.mdns, .arp, .httpProbe],
            rttMillis: 7.5,
            services: [
                ServiceDeriver.makeService(fromRaw: "_ipp._tcp.", port: 631),
                ServiceDeriver.makeService(fromRaw: "_http._tcp.", port: 80)
            ],
            openPorts: [
                Port(
                    number: 80,
                    serviceName: "http",
                    description: "Embedded Web Server",
                    status: .open,
                    lastSeenOpen: now
                ),
                Port(number: 631, serviceName: "ipp", description: "IPP Printing", status: .open, lastSeenOpen: now)
            ],
            fingerprints: ["http.title": "HP LaserJet Pro M404dn"],
            firstSeen: now.addingTimeInterval(-86400 * 21),
            lastSeen: now.addingTimeInterval(-45),
            isOnlineOverride: true
        )
    }

    static func makeSmartPlug(now: Date) -> Device {
        Device(
            id: "02:00:00:00:00:52",
            primaryIP: "192.0.2.82",
            ips: ["192.0.2.82"],
            hostname: "bench-plug.example.local",
            macAddress: "02:00:00:00:00:52",
            vendor: "TP-Link",
            modelHint: "Tapo P110",
            classification: .init(
                formFactor: .iot,
                rawType: "smart_plug",
                confidence: .medium,
                reason: "Smart plug hostname + vendor",
                sources: ["host:plug", "vendor:smart"]
            ),
            name: "Workbench Plug",
            discoverySources: [.arp, .ping],
            rttMillis: 19.4,
            openPorts: [
                Port(number: 80, serviceName: "http", description: "Control UI", status: .open, lastSeenOpen: now)
            ],
            firstSeen: now.addingTimeInterval(-86400 * 3),
            lastSeen: now.addingTimeInterval(-28),
            isOnlineOverride: true
        )
    }

    static func makeCamera(now: Date) -> Device {
        Device(
            id: "02:00:00:00:00:5F",
            primaryIP: "192.0.2.95",
            ips: ["192.0.2.95"],
            hostname: "entry-cam.example.local",
            macAddress: "02:00:00:00:00:5F",
            vendor: "Hikvision",
            classification: .init(
                formFactor: .camera,
                rawType: "hikvision_camera",
                confidence: .medium,
                reason: "HTTP title indicates Hikvision device",
                sources: ["http.title"]
            ),
            name: "Entry Camera",
            discoverySources: [.arp, .httpProbe],
            rttMillis: 11.8,
            openPorts: [
                Port(number: 80, serviceName: "http", description: "Web UI", status: .open, lastSeenOpen: now),
                Port(number: 443, serviceName: "https", description: "TLS Web UI", status: .filtered, lastSeenOpen: nil)
            ],
            fingerprints: ["http.title": "Hikvision IP Camera"],
            firstSeen: now.addingTimeInterval(-86400 * 12),
            lastSeen: now.addingTimeInterval(-54),
            isOnlineOverride: true
        )
    }

    static func makeOfflineArchiveNode(now: Date) -> Device {
        Device(
            id: "02:00:00:00:00:78",
            primaryIP: "192.0.2.120",
            ips: ["192.0.2.120"],
            hostname: "backup-node.example.local",
            macAddress: "02:00:00:00:00:78",
            vendor: "Raspberry Pi",
            classification: .init(
                formFactor: .server,
                rawType: "ssh_only",
                confidence: .low,
                reason: "Only SSH service discovered",
                sources: ["service:ssh"]
            ),
            name: "Offline Backup Node",
            discoverySources: [.mdns, .portScan],
            services: [
                ServiceDeriver.makeService(fromRaw: "_ssh._tcp.", port: 22)
            ],
            openPorts: [
                Port(
                    number: 22,
                    serviceName: "ssh",
                    description: "SSH",
                    status: .closed,
                    lastSeenOpen: now.addingTimeInterval(-7200)
                )
            ],
            firstSeen: now.addingTimeInterval(-86400 * 9),
            lastSeen: now.addingTimeInterval(-7200),
            isOnlineOverride: false
        )
    }
}
