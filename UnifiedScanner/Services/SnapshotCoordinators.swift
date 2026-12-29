import Foundation

@MainActor
protocol DevicePersistenceCoordinating {
    func initialLoad() -> [Device]
    func save(devices: [Device])
    func clearAllData()
    func reloadIfChanged(currentIDs: [String]) -> [Device]?
}

@MainActor
final class DevicePersistenceCoordinator: DevicePersistenceCoordinating {
    private let persistence: DevicePersistence
    private let persistenceKey: String

    init(persistence: DevicePersistence, key: String) {
        self.persistence = persistence
        persistenceKey = key
    }

    func initialLoad() -> [Device] {
        persistence.load(key: persistenceKey)
    }

    func save(devices: [Device]) {
        persistence.save(devices, key: persistenceKey)
    }

    func clearAllData() {
        persistence.save([], key: persistenceKey)
        UserDefaults.standard.removeObject(forKey: persistenceKey)
        let ubi = NSUbiquitousKeyValueStore.default
        ubi.removeObject(forKey: persistenceKey)
        ubi.synchronize()
    }

    func reloadIfChanged(currentIDs: [String]) -> [Device]? {
        let latest = persistence.load(key: persistenceKey)
        let latestIDs = latest.map(\.id)
        guard latestIDs != currentIDs else {
            return nil
        }
        return latest
    }
}

@MainActor
protocol DeviceClassificationCoordinating {
    func classify(_ device: Device) async -> Device.Classification
    func shouldReclassify(old: Device, merged: Device) -> Bool
}

@MainActor
final class DeviceClassificationCoordinator: DeviceClassificationCoordinating {
    private let classificationService: ClassificationService.Type

    init(service: ClassificationService.Type = ClassificationService.self) {
        classificationService = service
    }

    func classify(_ device: Device) async -> Device.Classification {
        await classificationService.classify(device: device)
    }

    func shouldReclassify(old: Device, merged: Device) -> Bool {
        fingerprint(of: old) != fingerprint(of: merged)
    }

    private func fingerprint(of device: Device) -> String {
        let serviceKey = device.services
            .map { $0.type.rawValue + "|\($0.port ?? -1)" }
            .sorted()
            .joined(separator: ",")
        let portKey = device.openPorts
            .map { "\($0.number)/\($0.transport)" }
            .sorted()
            .joined(separator: ",")
        let fingerprintKey = (device.fingerprints ?? [:])
            .map { "\($0.key)=\($0.value)" }
            .sorted()
            .joined(separator: ",")
        let host = device.hostname ?? ""
        let vendor = device.vendor ?? ""
        let model = device.modelHint ?? ""
        return "host=\(host)|vendor=\(vendor)|model=\(model)|svc=\(serviceKey)|ports=\(portKey)|fp=\(fingerprintKey)"
    }
}

@MainActor
protocol DeviceMutationPublishing {
    func emit(_ mutation: DeviceMutation)
    func mutationStream(includeBuffered: Bool) -> AsyncStream<DeviceMutation>
    func clearBuffer()
}

@MainActor
struct DeviceMutationBusPublisher: DeviceMutationPublishing {
    private let bus: DeviceMutationBus

    init(bus: DeviceMutationBus = .shared) {
        self.bus = bus
    }

    func emit(_ mutation: DeviceMutation) {
        bus.emit(mutation)
    }

    func mutationStream(includeBuffered: Bool) -> AsyncStream<DeviceMutation> {
        bus.mutationStream(includeBuffered: includeBuffered)
    }

    func clearBuffer() {
        bus.clearBuffer()
    }
}

protocol SnapshotClock: Sendable {
    var now: Date { get }
    func sleep(seconds: TimeInterval) async
}

struct SystemSnapshotClock: SnapshotClock {
    var now: Date { Date() }

    func sleep(seconds: TimeInterval) async {
        guard seconds > 0 else { return }
        let nanoseconds = UInt64((seconds * 1_000_000_000).rounded())
        try? await Task.sleep(nanoseconds: nanoseconds)
    }
}

protocol DevicePersistence {
    func load(key: String) -> [Device]
    func save(_ devices: [Device], key: String)
}

extension DevicePersistence {
    static var live: DevicePersistence { LiveDevicePersistence() }
}

struct LiveDevicePersistence: DevicePersistence {
    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    nonisolated func load(key: String) -> [Device] {
        let ubi = NSUbiquitousKeyValueStore.default
        if
            let data = ubi.data(forKey: key) ?? (ubi.object(forKey: key) as? Data),
            let devices = try? decoder.decode([Device].self, from: data)
        {
            return devices
        }
        if
            let data = UserDefaults.standard.data(forKey: key),
            let devices = try? decoder.decode([Device].self, from: data)
        {
            return devices
        }
        return []
    }

    nonisolated func save(_ devices: [Device], key: String) {
        guard let data = try? encoder.encode(devices) else { return }
        UserDefaults.standard.set(data, forKey: key)
        let ubi = NSUbiquitousKeyValueStore.default
        ubi.set(data, forKey: key)
        ubi.synchronize()
    }
}
