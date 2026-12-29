import Foundation

public actor PingOrchestrator {
    private let pingService: PingService
    private let mutationBus: DeviceMutationBus
    private let maxConcurrent: Int
    private var active: Set<String> = []
    private var progress: ScanProgress?

    init(
        pingService: PingService,
        mutationBus: DeviceMutationBus,
        maxConcurrent: Int = 32,
        progress: ScanProgress? = nil
    ) {
        self.pingService = pingService
        self.mutationBus = mutationBus
        self.maxConcurrent = max(1, maxConcurrent)
        self.progress = progress
    }

    func currentProgress() -> ScanProgress? {
        progress
    }

    #if DEBUG
        func attachProgressIfAbsent(_ newProgress: ScanProgress) {
            if progress == nil {
                progress = newProgress
            }
        }
    #endif

    public func enqueue(hosts: [String], config: PingConfig) async {
        if let progress {
            let current = await progress.getCurrentProgress()
            if !current.started {
                await progress.begin(total: hosts.count)
                LoggingService.debug("progress forcing start total=\(hosts.count)", category: .ping)
            }
            if current.total == 0 {
                LoggingService.warn("enqueue before progress total set hosts=\(hosts.count)", category: .ping)
            }
        } else {
            LoggingService.warn("enqueue without progress reference", category: .ping)
        }

        LoggingService.debug("enqueue batch size=\(hosts.count)", category: .ping)
        for host in hosts {
            if Task.isCancelled { break }
            await throttleIfNeeded()
            if Task.isCancelled { break }
            await launch(host: host, baseConfig: config)
        }
    }

    private func throttleIfNeeded() async {
        if active.count >= maxConcurrent {
            let activeCount = active.count
            let maxConc = maxConcurrent
            LoggingService.debug("throttle waiting active=\(activeCount) max=\(maxConc)", category: .ping)
        }
        while active.count >= maxConcurrent, !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
    }

    private func launch(host: String, baseConfig: PingConfig) async {
        active.insert(host)
        let mutationBusRef = mutationBus
        let progressRef = progress
        Task { [pingService] in
            let config = PingConfig(
                host: host,
                count: baseConfig.count,
                interval: baseConfig.interval,
                timeoutPerPing: baseConfig.timeoutPerPing
            )
            let stream = await pingService.pingStream(config: config)
            var sawSuccess = false
            for await measurement in stream {
                if Task.isCancelled { break }
                if case .success = measurement.status { sawSuccess = true }
                await MainActor.run {
                    mutationBusRef.emit(.ping(measurement))
                }
            }
            await didFinish(host: host, sawSuccess: sawSuccess)
            if let progressRef, sawSuccess {
                await progressRef.incrementSuccess()
            }
        }
    }

    private func didFinish(host: String, sawSuccess: Bool) async {
        active.remove(host)
        guard let progress else {
            LoggingService.warn("didFinish with no progress reference host=\(host)", category: .ping)
            return
        }
        let current = await progress.getCurrentProgress()
        await progress.incrementCompleted()
        LoggingService.debug(
            "didFinish host=\(host) completed=\(current.completed + 1)/\(current.total) success=\(sawSuccess)",
            category: .ping
        )
    }
}
