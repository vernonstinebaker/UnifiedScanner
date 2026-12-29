import Foundation

/// RAII wrapper that automatically removes a `NotificationCenter` observer on deallocation.
final class NotificationObserverToken: @unchecked Sendable {
    private let token: NSObjectProtocol
    private let center: NotificationCenter

    init(token: NSObjectProtocol, center: NotificationCenter = .default) {
        self.token = token
        self.center = center
    }

    deinit {
        center.removeObserver(token)
    }
}

extension SnapshotService {
    func handlePingMeasurement(_ measurement: PingMeasurement) async {
        if
            let idx = devices
                .firstIndex(where: { $0.primaryIP == measurement.host || $0.ips.contains(measurement.host) })
        {
            let old = devices[idx]
            var updated = old
            if case let .success(rtt) = measurement.status {
                updated.rttMillis = rtt
                updated.lastSeen = measurement.timestamp
                updated.discoverySources.insert(.ping)
                updated.isOnlineOverride = nil
            }
            replaceDevice(updated, at: idx)
            sortAndPersist()
            let changed = DeviceField.differences(old: old, new: updated)
            if !changed.isEmpty {
                emitMutation(.change(DeviceChange(before: old, after: updated, changed: changed, source: .ping)))
            }
            return
        }

        guard case let .success(rtt) = measurement.status, shouldKeepHost(measurement.host) else { return }
        var newDevice = Device(primaryIP: measurement.host, ips: [measurement.host], discoverySources: [.ping])
        newDevice.rttMillis = rtt
        newDevice.firstSeen = measurement.timestamp
        newDevice.lastSeen = measurement.timestamp
        guard var sanitized = sanitizeDevice(newDevice) else { return }
        sanitized.classification = await classify(sanitized)
        appendDevice(sanitized)
        sortAndPersist()
        emitMutation(.change(DeviceChange(
            before: nil,
            after: sanitized,
            changed: Set(DeviceField.allCases),
            source: .ping
        )))
    }

    func recomputeAllClassifications() async {
        var mutations: [DeviceChange] = []
        var updatedDevices: [Device] = []
        for dev in devices {
            var copy = dev
            let newClass = await classify(dev)
            if dev.classification != newClass {
                copy.classification = newClass
                mutations.append(DeviceChange(
                    before: dev,
                    after: copy,
                    changed: [.classification],
                    source: .classification
                ))
            }
            updatedDevices.append(copy)
        }
        replaceDevicesForDemo(updatedDevices)
        sortAndPersist()
        for mutation in mutations { emitMutation(.change(mutation)) }
    }

    func updateAutoNameIfNeeded(targetID: String, changedFields: inout Set<DeviceField>) {
        guard
            let idx = devices.firstIndex(where: { $0.id == targetID }),
            devices[idx].name == nil,
            let resolved = DeviceDisplayNameResolver.resolve(for: devices[idx]),
            devices[idx].autoName != resolved.value else { return }
        var updated = devices[idx]
        updated.autoName = resolved.value
        replaceDevice(updated, at: idx)
        changedFields.insert(.autoName)
    }

    func performOfflineSweep() {
        let now = clockNow
        for idx in devices.indices {
            let dev = devices[idx]
            guard
                dev.isOnlineOverride != false, let last = dev.lastSeen,
                now.timeIntervalSince(last) > configuredGraceInterval else { continue }
            var updated = dev
            updated.isOnlineOverride = false
            replaceDevice(updated, at: idx)
            emitMutation(.change(DeviceChange(
                before: dev,
                after: updated,
                changed: [.isOnlineOverride],
                source: .offline
            )))
        }
    }

    func indexForDevice(_ incoming: Device) -> Int? {
        if let idx = devices.firstIndex(where: { $0.id == incoming.id }) { return idx }
        if let mac = incoming.macAddress?.trimmingCharacters(in: .whitespacesAndNewlines), !mac.isEmpty {
            let normalized = Device.normalizeMAC(mac)
            if let idx = devices.firstIndex(where: {
                guard
                    let existing = $0.macAddress?.trimmingCharacters(in: .whitespacesAndNewlines),
                    !existing.isEmpty else { return false }
                return Device.normalizeMAC(existing) == normalized
            }) { return idx }
        }
        if
            let primary = incoming.primaryIP?.trimmingCharacters(in: .whitespacesAndNewlines), !primary.isEmpty,
            let idx = devices.firstIndex(where: { $0.primaryIP == primary }) { return idx }
        if
            !incoming.ips.isEmpty,
            let idx = devices.firstIndex(where: { !$0.ips.isDisjoint(with: incoming.ips) }) { return idx }
        if
            let host = incoming.hostname?.trimmingCharacters(in: .whitespacesAndNewlines), !host.isEmpty,
            let idx = devices.firstIndex(where: { $0.hostname == host }) { return idx }
        return nil
    }
}
