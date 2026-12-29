import Foundation

extension SnapshotService {
    func upsert(_ incoming: Device, source: MutationSource = .mdns) async {
        guard var incoming = sanitizeDevice(incoming) else { return }
        if incoming.isOnlineOverride == false { incoming.isOnlineOverride = nil }

        let matchIndex = indexForDevice(incoming)
        let before = matchIndex.map { devices[$0] }
        let now = clockNow
        if incoming.firstSeen == nil { incoming.firstSeen = now }
        incoming.lastSeen = now

        var changedFields: Set<DeviceField> = []
        if let idx = matchIndex {
            var merged = SnapshotMerge.mergeDevices(existing: devices[idx], incoming: incoming, now: now)
            if shouldReclassify(old: devices[idx], merged: merged) {
                merged.classification = await classify(merged)
            }
            guard let cleaned = sanitizeDevice(merged) else {
                removeDevice(at: idx)
                sortAndPersist()
                emitMutation(.snapshot(devices))
                return
            }
            changedFields.formUnion(DeviceField.differences(old: devices[idx], new: cleaned))
            replaceDevice(cleaned, at: idx)
        } else if var sanitized = sanitizeDevice(incoming) {
            sanitized.classification = await classify(sanitized)
            appendDevice(sanitized)
            incoming = sanitized
            changedFields = Set(DeviceField.allCases)
        } else {
            return
        }

        sortAndPersist()
        updateAutoNameIfNeeded(targetID: before?.id ?? incoming.id, changedFields: &changedFields)
        if !changedFields.isEmpty {
            let after = devices.first { $0.id == (before?.id ?? incoming.id) } ?? incoming
            emitMutation(.change(DeviceChange(before: before, after: after, changed: changedFields, source: source)))
        }
    }

    func upsertMany(_ list: [Device], source: MutationSource = .mdns) async {
        for device in list { await upsert(device, source: source) }
    }

    func renameDevice(id: String, name: String?) {
        guard let idx = devices.firstIndex(where: { $0.id == id }) else { return }
        let before = devices[idx]
        var updated = before
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.name = (trimmed?.isEmpty == false) ? trimmed : nil
        if updated.name == nil, let resolved = DeviceDisplayNameResolver.resolve(for: updated) {
            updated.autoName = resolved.value
        }
        replaceDevice(updated, at: idx)
        sortAndPersist()
        let changed = DeviceField.differences(old: before, new: updated)
        if !changed.isEmpty {
            emitMutation(.change(DeviceChange(before: before, after: updated, changed: changed, source: .manual)))
        }
    }

    func reloadFromPersistenceIfChanged() async {
        guard let latest = persistenceCoordinator.reloadIfChanged(currentIDs: devices.map(\.id)) else { return }
        var refreshed: [Device] = []
        for dev in latest {
            var copy = dev
            if copy.classification == nil { copy.classification = await classify(copy) }
            refreshed.append(copy)
        }
        setAllDevices(refreshed)
        sortList()
        emitMutation(.snapshot(devices))
    }
}
