import Foundation

@MainActor
@Observable
final class SnapshotService {
    private(set) var devices: [Device] = []
    private(set) var lastErrorMessage: String?

    @ObservationIgnored private var mutationContinuations: [UUID: AsyncStream<DeviceMutation>.Continuation] = [:]
    @ObservationIgnored private var offlineHeartbeatTask: Task<Void, Never>?
    @ObservationIgnored private var mutationListenerTask: Task<Void, Never>?
    @ObservationIgnored private var kvsObserver: NotificationObserverToken?

    @ObservationIgnored private let offlineCheckInterval: TimeInterval
    @ObservationIgnored private let onlineGraceInterval: TimeInterval
    @ObservationIgnored let persistenceCoordinator: DevicePersistenceCoordinating
    @ObservationIgnored private let classificationCoordinator: DeviceClassificationCoordinating
    @ObservationIgnored private let mutationPublisher: DeviceMutationPublishing
    @ObservationIgnored private let ouiLookup: OUILookupProviding
    @ObservationIgnored private let clock: SnapshotClock
    @ObservationIgnored private let localIPv4Networks: [IPv4Network]
    @ObservationIgnored private let allowDocumentationRanges: Bool

    init(
        persistenceKey: String = "unifiedscanner:devices:v1",
        persistence: DevicePersistence? = nil,
        classification: ClassificationService.Type = ClassificationService.self,
        offlineCheckInterval: TimeInterval = 60,
        onlineGraceInterval: TimeInterval = DeviceConstants.onlineGraceInterval,
        mutationPublisher: DeviceMutationPublishing? = nil,
        persistenceCoordinator: DevicePersistenceCoordinating? = nil,
        classificationCoordinator: DeviceClassificationCoordinating? = nil,
        ouiLookup: OUILookupProviding = OUILookupService.shared,
        clock: SnapshotClock = SystemSnapshotClock(),
        allowDocumentationRanges: Bool = false
    ) {
        let resolvedPersistence = persistence ?? LiveDevicePersistence()
        self.persistenceCoordinator = persistenceCoordinator
            ?? DevicePersistenceCoordinator(persistence: resolvedPersistence, key: persistenceKey)
        self.classificationCoordinator = classificationCoordinator
            ?? DeviceClassificationCoordinator(service: classification)
        self.mutationPublisher = mutationPublisher ?? DeviceMutationBusPublisher()
        self.ouiLookup = ouiLookup
        self.clock = clock
        self.offlineCheckInterval = offlineCheckInterval
        self.onlineGraceInterval = onlineGraceInterval
        self.allowDocumentationRanges = allowDocumentationRanges
        localIPv4Networks = LocalSubnetEnumerator.activeIPv4Networks()

        let env = ProcessInfo.processInfo.environment
        if env["UNIFIEDSCANNER_DISABLE_PERSISTENCE"] != "1" {
            restoreInitialDevices()
        }
        if env["UNIFIEDSCANNER_CLEAR_ON_START"] == "1" {
            devices.removeAll()
            persist()
        }

        let token = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: NSUbiquitousKeyValueStore.default,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in await self?.reloadFromPersistenceIfChanged() }
        }
        kvsObserver = NotificationObserverToken(token: token)
        startOfflineHeartbeat()
        startMutationListener()
    }

    deinit {
        offlineHeartbeatTask?.cancel()
        mutationListenerTask?.cancel()
    }

    func mutationStream(includeInitialSnapshot: Bool = true, buffer: Int = 256) -> AsyncStream<DeviceMutation> {
        let id = UUID()
        return AsyncStream(bufferingPolicy: .bufferingOldest(buffer)) { continuation in
            Task { @MainActor [weak self] in
                guard let self else { continuation.finish()
                    return
                }
                mutationContinuations[id] = continuation
                if includeInitialSnapshot { continuation.yield(.snapshot(devices)) }
                continuation.onTermination = { [weak self] _ in
                    Task { @MainActor [weak self] in self?.mutationContinuations.removeValue(forKey: id) }
                }
            }
        }
    }

    func replaceDevice(_ item: Device, at index: Int) {
        devices[index] = item
    }

    func replaceDevicesForDemo(_ newDevices: [Device]) {
        devices = newDevices
        lastErrorMessage = nil
        sortDevices()
        emit(.snapshot(devices))
    }

    func removeDevice(at index: Int) {
        devices.remove(at: index)
    }

    func shouldReclassify(old: Device, merged: Device) -> Bool {
        classificationCoordinator.shouldReclassify(old: old, merged: merged)
    }

    func applyPing(_ measurement: PingMeasurement) async {
        await handlePingMeasurement(measurement)
    }

    func refreshClassifications() async {
        await recomputeAllClassifications()
    }

    func appendDevice(_ item: Device) {
        devices.append(item)
    }

    func sortAndPersist() {
        sortDevices()
        persist()
    }

    func classify(_ device: Device) async -> Device.Classification {
        await classificationCoordinator.classify(device)
    }

    func shouldKeepHost(_ ip: String) -> Bool {
        SnapshotMerge.shouldKeepIP(
            ip,
            localNetworks: localIPv4Networks,
            allowDocumentationRanges: allowDocumentationRanges
        )
    }

    func sanitizeDevice(_ device: Device) -> Device? {
        sanitize(device)
    }

    func removeAll() { devices.removeAll()
        persist()
        emit(.snapshot(devices))
    }

    func clearAllData() { devices.removeAll()
        lastErrorMessage = nil
        persistenceCoordinator.clearAllData()
        emit(.snapshot(devices))
    }

    func saveSnapshotNow() { persist() }

    private func sanitize(_ device: Device) -> Device? {
        SnapshotMerge.sanitize(
            device: device,
            localNetworks: localIPv4Networks,
            allowDocumentationRanges: allowDocumentationRanges,
            ouiLookup: ouiLookup
        )
    }

    private func restoreInitialDevices() {
        var restored = persistenceCoordinator.initialLoad().map { device -> Device in
            var copy = device
            copy.isOnlineOverride = false
            return copy
        }.compactMap { sanitize($0) }
        for index in restored.indices where restored[index].name == nil {
            if let resolved = DeviceDisplayNameResolver.resolve(for: restored[index]) {
                restored[index].autoName = resolved.value
            }
        }
        devices = restored
        sortDevices()
    }

    private func startMutationListener() {
        mutationListenerTask?.cancel()
        mutationListenerTask = Task { [weak self] in
            guard let self else { return }
            for await mutation in mutationPublisher.mutationStream(includeBuffered: true) {
                if Task.isCancelled { break }
                switch mutation {
                case let .snapshot(items):
                    devices = items
                    sortDevices()
                    persist()
                    emit(.snapshot(devices))
                case let .change(change):
                    await upsert(change.after, source: change.source)
                case let .ping(measurement):
                    await applyPing(measurement)
                }
            }
        }
    }

    private func startOfflineHeartbeat() {
        offlineHeartbeatTask?.cancel()
        guard offlineCheckInterval > 0 else { return }
        offlineHeartbeatTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                performOfflineSweep()
                await clock.sleep(seconds: offlineCheckInterval)
            }
        }
    }

    var clockNow: Date { clock.now }
    var configuredGraceInterval: TimeInterval { onlineGraceInterval }

    func emitMutation(_ mutation: DeviceMutation) { emit(mutation) }
    func sortList() { sortDevices() }
    func setLastError(_ message: String?) { lastErrorMessage = message }
    func setAllDevices(_ items: [Device]) { devices = items }

    private func emit(_ mutation: DeviceMutation) { mutationContinuations.values.forEach { $0.yield(mutation) } }
    private func persist() { persistenceCoordinator.save(devices: devices) }

    private func sortDevices() {
        devices.sort { lhs, rhs in
            DeviceQuery.compareIPs(lhs.bestDisplayIP ?? "255.255.255.255", rhs.bestDisplayIP ?? "255.255.255.255")
        }
    }
}
