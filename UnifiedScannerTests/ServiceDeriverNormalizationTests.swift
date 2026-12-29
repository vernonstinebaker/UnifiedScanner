import Foundation
import Testing
@testable import UnifiedScanner

@Suite("ServiceDeriverNormalization")
struct ServiceDeriverNormalizationTests {
    @Test(arguments: [
        ("_rfb._tcp", "VNC"),
        ("_sftp-ssh._tcp", "SFTP/SSH"),
        ("_afpovertcp._tcp", "AFP File Sharing"),
        ("_workstation._tcp", "Workstation"),
        ("_device-info._tcp", "Device Info"),
        ("_companion-link._tcp", "Companion Link"),
        ("_remotepairing._tcp", "Remote Pairing"),
        ("_touch-able._tcp", "Touch Able"),
        ("_sleep-proxy._udp", "Sleep Proxy"),
        ("_apple-mobdev2._tcp", "Apple Dev")
    ])
    func `Normalizes additional Bonjour service types`(raw: String, expected: String) {
        #expect(ServiceDeriver.makeService(fromRaw: raw, port: nil).name == expected)
    }
}
