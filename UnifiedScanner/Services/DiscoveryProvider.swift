import Foundation

// MARK: - DiscoveryProvider Protocol

public protocol DiscoveryProvider: AnyObject, Sendable {
    var name: String { get }
    func start(mutationBus: DeviceMutationBus) -> AsyncStream<DeviceMutation>
    func stop()
}

// MARK: - BonjourDiscoveryProvider

public final class BonjourDiscoveryProvider: NSObject, @unchecked Sendable, DiscoveryProvider {
    public struct SimulatedService: Sendable {
        public let type: String
        public let name: String
        public let port: Int
        public let hostname: String
        public let ip: String
        public let txt: [String: String]

        public init(
            type: String,
            name: String,
            port: Int,
            hostname: String,
            ip: String,
            txt: [String: String] = [:]
        ) {
            self.type = type
            self.name = name
            self.port = port
            self.hostname = hostname
            self.ip = ip
            self.txt = txt
        }
    }

    public let name = "bonjour-mdns"
    private let resolveCooldown: TimeInterval
    private let dynamicBrowserCap: Int
    private let simulated: [SimulatedService]?
    private var stopped = false
    private var browseService: BonjourBrowseService?
    private var resolveService: BonjourResolveService?

    private let curatedServiceTypes: [String] = [
        "_airplay._tcp.", "_raop._tcp.", "_ssh._tcp.", "_http._tcp.", "_https._tcp.",
        "_hap._tcp.", "_spotify-connect._tcp.", "_smb._tcp.", "_ipp._tcp.", "_printer._tcp.",
        "_rfb._tcp.", "_afpovertcp._tcp.", "_sftp-ssh._tcp.",
        "_miio._udp.", "_googlecast._tcp.", "_amazonecho._tcp.", "_presence-tls._tcp.",
        "_mediaremotetv._tcp.", "_asquic._udp.", "_companion-link._tcp.",
        "_touch-able._tcp.", "_sleep-proxy._udp.", "_device-info._tcp."
    ]

    #if os(iOS)
        private let additionalIOSAllowedTypes: [String] = [
            "_apple-mobdev2._tcp.", "_remotepairing._tcp."
        ]
    #else
        private let additionalIOSAllowedTypes: [String] = []
    #endif

    public init(
        resolveCooldown: TimeInterval = 12.0,
        dynamicBrowserCap: Int = 128,
        simulated: [SimulatedService]? = nil
    ) {
        self.resolveCooldown = resolveCooldown
        self.dynamicBrowserCap = dynamicBrowserCap
        self.simulated = simulated
        super.init()
    }

    deinit {
        stop()
    }

    public func start(mutationBus: DeviceMutationBus) -> AsyncStream<DeviceMutation> {
        _ = mutationBus
        stopped = false
        return AsyncStream { continuation in
            let launchMode = LaunchMode.from()
            let isRunningTests = Bundle.main.bundleURL.pathExtension == "xctest"
                || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
                || NSClassFromString("XCTest") != nil

            LoggingService.info(
                "bonjour: mode=\(launchMode) isRunningTests=\(isRunningTests)",
                category: .bonjour
            )

            if launchMode.disablesNetworkDiscovery || (isRunningTests && simulated == nil) {
                continuation.finish()
                return
            }

            if let simulated {
                Task { [weak self] in
                    guard let self else {
                        continuation.finish()
                        return
                    }
                    for sim in simulated {
                        if stopped { break }
                        let svc = ServiceDeriver.makeService(fromRaw: sim.type, port: sim.port)
                        let dev = makeSingleServiceDevice(
                            ips: [sim.ip],
                            hostname: sim.hostname,
                            service: svc,
                            serviceName: sim.name,
                            fingerprints: sim.txt
                        )
                        let change = DeviceChange(
                            before: nil,
                            after: dev,
                            changed: Set(DeviceField.allCases),
                            source: .mdns
                        )
                        continuation.yield(.change(change))
                    }
                    continuation.finish()
                }
                return
            }

            startLiveBrowsers(continuation: continuation)
        }
    }

    public func stop() {
        stopped = true
        browseService?.stop()
        browseService = nil
        resolveService?.stop()
        resolveService = nil
    }

    private func startLiveBrowsers(continuation: AsyncStream<DeviceMutation>.Continuation) {
        LoggingService.info(
            "bonjour: starting curated=\(self.curatedServiceTypes.count) dynamicCap=\(self.dynamicBrowserCap)",
            category: .bonjour
        )
        let initBrowsers = { [weak self] in
            guard let self else {
                continuation.finish()
                return
            }
            let browse = BonjourBrowseService(
                curatedServiceTypes: curatedServiceTypes,
                additionalIOSAllowedTypes: additionalIOSAllowedTypes,
                dynamicBrowserCap: dynamicBrowserCap
            )
            let resolve = BonjourResolveService(resolveCooldown: resolveCooldown)
            browseService = browse
            resolveService = resolve
            let resolvedStream = resolve.resolveStream(forTypes: browse.start())
            Task { [weak self] in
                guard let self else {
                    continuation.finish()
                    return
                }
                for await resolved in resolvedStream {
                    if stopped { break }
                    let service = ServiceDeriver.makeService(fromRaw: resolved.rawType, port: resolved.port)
                    let dev = makeSingleServiceDevice(
                        ips: resolved.ips,
                        hostname: resolved.hostname,
                        service: service,
                        serviceName: resolved.serviceName,
                        fingerprints: resolved.txt
                    )
                    let change = DeviceChange(
                        before: nil,
                        after: dev,
                        changed: Set(DeviceField.allCases),
                        source: .mdns
                    )
                    continuation.yield(.change(change))
                }
                continuation.finish()
            }
        }
        if Thread.isMainThread {
            initBrowsers()
        } else {
            DispatchQueue.main.sync(execute: initBrowsers)
        }
    }

    private func makeSingleServiceDevice(
        ips: [String],
        hostname: String?,
        service: NetworkService,
        serviceName: String,
        fingerprints: [String: String]
    ) -> Device {
        let ipv4s = ips.filter { $0.contains(".") }.sorted(by: DeviceQuery.compareIPs)
        let primary = ipv4s.first { !$0.hasPrefix("127.") && !$0.hasPrefix("169.254.") }
            ?? ipv4s.first
            ?? ips.first
        let sanitizedIPs = ips.filter { !$0.hasPrefix("127.") && !$0.hasPrefix("169.254.") }
        let ipSet = sanitizedIPs.isEmpty ? Set(ips) : Set(sanitizedIPs)
        let extracted = fingerprints.isEmpty ? nil : VendorModelExtractorService.extract(from: fingerprints)
        return Device(
            primaryIP: primary,
            ips: ipSet,
            hostname: hostname ?? serviceName,
            vendor: extracted?.vendor,
            modelHint: extracted?.model,
            discoverySources: [.mdns],
            services: [service],
            fingerprints: fingerprints,
            firstSeen: Date(),
            lastSeen: Date()
        )
    }
}
