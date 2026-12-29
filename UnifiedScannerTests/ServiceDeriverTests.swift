import Foundation
import Testing
@testable import UnifiedScanner

@Suite("ServiceDeriver")
struct ServiceDeriverTests {
    @Test func `Maps well-known TCP and UDP ports`() throws {
        #expect(try #require(ServiceDeriver.wellKnownPorts[80]).0 == .http)
        #expect(try #require(ServiceDeriver.wellKnownPorts[443]).0 == .https)
        #expect(try #require(ServiceDeriver.wellKnownPorts[22]).0 == .ssh)
        #expect(try #require(ServiceDeriver.wellKnownPorts[53]).0 == .dns)
        #expect(try #require(ServiceDeriver.wellKnownPorts[139]).0 == .smb)
        #expect(try #require(ServiceDeriver.wellKnownPorts[3689]).0 == .airplayAudio)
        #expect(ServiceDeriver.wellKnownPorts[9999] == nil)
    }

    @Test(arguments: [
        ("_airplay._tcp", NetworkService.ServiceType.airplay, "AirPlay"),
        ("_raop._tcp", .airplayAudio, "AirPlay Audio"),
        ("_homekit._tcp", .homekit, "HomeKit"),
        ("_ssh._tcp", .ssh, "SSH"),
        ("_https._tcp", .https, "HTTPS"),
        ("_http._tcp", .http, "HTTP"),
        ("_ipp._tcp", .ipp, "IPP"),
        ("_printer._tcp", .printer, "Printer"),
        ("_spotify._tcp", .spotify, "Spotify"),
        ("_googlecast._tcp", .chromecast, "Chromecast"),
        ("_unknown._tcp.local", .other, "unknown")
    ])
    func `Normalizes raw mDNS service types`(
        raw: String,
        expectedType: NetworkService.ServiceType,
        expectedName: String
    ) {
        let (type, name) = ServiceDeriver.normalize(rawType: raw)
        #expect(type == expectedType)
        #expect(name == expectedName)
    }

    @Test func `Marks standard and non-standard ports accurately`() {
        let airplay = ServiceDeriver.makeService(fromRaw: "_airplay._tcp", port: 7000)
        #expect(airplay.type == .airplay)
        #expect(airplay.isStandardPort)

        let custom = ServiceDeriver.makeService(fromRaw: "_custom._tcp", port: 1234)
        #expect(custom.type == .other)
        #expect(!custom.isStandardPort)
    }

    @Test func `Deduplicates explicit services, adds open ports, ignores closed ports, and sorts`() {
        let shortHTTP = NetworkService(name: "Web", type: .http, rawType: nil, port: 80, isStandardPort: true)
        let longHTTP = NetworkService(name: "HTTP Server", type: .http, rawType: nil, port: 80, isStandardPort: true)
        let openSSH = Port(number: 22, serviceName: "ssh", description: "SSH", status: .open, lastSeenOpen: nil)
        let closedDNS = Port(number: 53, serviceName: "dns", description: "DNS", status: .closed, lastSeenOpen: nil)
        let other = NetworkService(name: "Custom", type: .other, port: 1234, isStandardPort: false)

        let display = ServiceDeriver.displayServices(
            services: [other, shortHTTP, longHTTP],
            openPorts: [openSSH, closedDNS]
        )
        #expect(display.map(\.type) == [.http, .ssh, .other])
        #expect(display.first?.name == "HTTP Server")
        #expect(NetworkService.ServiceType.http.sortIndex < NetworkService.ServiceType.other.sortIndex)
    }
}
