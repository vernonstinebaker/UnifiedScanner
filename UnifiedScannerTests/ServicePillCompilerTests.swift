import Foundation
import Testing
@testable import UnifiedScanner

@Suite("ServicePillCompiler")
struct ServicePillCompilerTests {
    @Test func `Aggregates repeated labels and appends overflow pills`() {
        let services = [
            NetworkService(name: "AirPlay", type: .airplay, rawType: "_airplay._tcp", port: 7000, isStandardPort: true),
            NetworkService(name: "AirPlay", type: .airplay, rawType: "_airplay._tcp", port: 7000, isStandardPort: true),
            NetworkService(name: "HTTP", type: .http, rawType: "_http._tcp", port: 80, isStandardPort: true)
        ]
        let grouped = ServicePillCompiler.compile(services: services)
        #expect(grouped.pills.count == 2)
        #expect(grouped.pills.first { $0.type == .airplay }?.label == "AirPlay ×2")
        #expect(grouped.overflow == 0)

        let limited = ServicePillCompiler.compile(services: services, maxVisible: 1)
        #expect(limited.pills.count == 2)
        #expect(limited.pills.last?.isOverflow == true)
        #expect(limited.pills.last?.label == "+2")
        #expect(limited.overflow == 2)
    }

    @Test func `Handles zero limit, empty services, and non-standard port labels`() {
        #expect(ServicePillCompiler.compile(services: []).pills.isEmpty)

        let services = [
            NetworkService(name: "HTTP", type: .http, rawType: "_http._tcp", port: 8080, isStandardPort: false),
            NetworkService(name: "SSH", type: .ssh, rawType: "_ssh._tcp", port: 22, isStandardPort: true)
        ]
        let zero = ServicePillCompiler.compile(services: services, maxVisible: 0)
        #expect(zero.pills.count == 1)
        #expect(zero.pills.first?.label == "+2")

        let altPort = ServicePillCompiler.displayLabel(for: services[0])
        #expect(altPort == "HTTP :8080")
        #expect(ServicePillCompiler.displayLabel(for: NetworkService(
            name: "",
            type: .http,
            port: nil,
            isStandardPort: false
        )) == "HTTP")
        #expect(ServicePillCompiler.displayLabel(for: NetworkService(
            name: " HTTP ",
            type: .http,
            port: 80,
            isStandardPort: true
        )) == "HTTP")
        #expect(ServicePillCompiler.displayLabel(for: NetworkService(
            name: "HTTP:8080",
            type: .http,
            port: 8080,
            isStandardPort: false
        )) == "HTTP:8080")
    }

    @Test func `Matches default ports and maintains pill hashability`() {
        #expect(NetworkService.ServiceType.http.matchesDefaultPort(80))
        #expect(!NetworkService.ServiceType.http.matchesDefaultPort(8080))
        #expect(NetworkService.ServiceType.smb.matchesDefaultPort(139))
        #expect(NetworkService.ServiceType.smb.matchesDefaultPort(445))
        #expect(NetworkService.ServiceType.airplay.matchesDefaultPort(7000))
        #expect(!NetworkService.ServiceType.other.matchesDefaultPort(80))

        let pill1 = ServicePill(id: "1", label: "Test", type: .http, isOverflow: false)
        let pill2 = ServicePill(id: "1", label: "Test", type: .http, isOverflow: false)
        let pill3 = ServicePill(id: "2", label: "Other", type: .ssh, isOverflow: false)
        #expect(Set([pill1, pill2, pill3]).count == 2)
    }
}
