import Foundation

struct ScanProgressSnapshot: Sendable {
    let total: Int
    let completed: Int
    let success: Int
    let started: Bool
    let finished: Bool
    let phase: ScanProgress.Phase
}

@MainActor
@Observable
final class ScanProgress {
    enum Phase: String, CaseIterable, Sendable {
        case idle
        case mdnsWarmup
        case enumerating
        case arpPriming
        case pinging
        case arpRefresh
        case complete
    }

    var phase: Phase = .idle
    var totalHosts = 0
    var completedHosts = 0
    var started = false
    var finished = false {
        didSet {
            if finished, phase != .complete {
                phase = .complete
            }
        }
    }

    var successHosts = 0
    var lastErrorMessage: String?

    func reset() async {
        await setPhase(.idle)
        log("reset (prev total=\(totalHosts) completed=\(completedHosts) success=\(successHosts))")
        totalHosts = 0
        completedHosts = 0
        successHosts = 0
        started = false
        finished = false
        lastErrorMessage = nil
    }

    func begin(total: Int) async {
        await setPhase(.pinging)
        log("begin total=\(total)")
        started = true
        finished = false
        completedHosts = 0
        successHosts = 0
        totalHosts = total
        lastErrorMessage = nil
    }

    func incrementCompleted() async {
        completedHosts += 1
        if completedHosts >= totalHosts, totalHosts > 0 {
            finished = true
            log("finished (completed=\(completedHosts) total=\(totalHosts))")
        }
    }

    func incrementSuccess() async {
        successHosts += 1
    }

    func getCurrentProgress() async -> ScanProgressSnapshot {
        ScanProgressSnapshot(
            total: totalHosts,
            completed: completedHosts,
            success: successHosts,
            started: started,
            finished: finished,
            phase: phase
        )
    }

    func setPhase(_ newPhase: Phase) async {
        phase = newPhase
    }

    private func log(_ message: String) {
        LoggingService.debug(message, category: .discovery)
    }
}
