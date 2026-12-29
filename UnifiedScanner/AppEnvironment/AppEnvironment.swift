import Foundation
import SwiftUI

@MainActor
protocol DeviceMutationBusProviding {
    func emit(_ mutation: DeviceMutation)
    func mutationStream(includeBuffered: Bool) -> AsyncStream<DeviceMutation>
    func clearBuffer()
    var bufferedCount: Int { get }
}

@MainActor
struct DeviceMutationBusAdapter: DeviceMutationBusProviding {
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

    var bufferedCount: Int {
        bus.bufferedCount
    }

    var concreteBus: DeviceMutationBus { bus }
}

protocol LoggingServiceProviding {
    func setMinimumLevel(_ level: LoggingService.Level)
    func setEnabledCategories(_ categories: Set<LoggingService.Category>)
    func debug(_ message: @autoclosure @escaping @Sendable () -> String, category: LoggingService.Category)
    func info(_ message: @autoclosure @escaping @Sendable () -> String, category: LoggingService.Category)
    func warn(_ message: @autoclosure @escaping @Sendable () -> String, category: LoggingService.Category)
    func error(_ message: @autoclosure @escaping @Sendable () -> String, category: LoggingService.Category)
}

struct LoggingServiceAdapter: LoggingServiceProviding {
    func setMinimumLevel(_ level: LoggingService.Level) {
        LoggingService.setMinimumLevel(level)
    }

    func setEnabledCategories(_ categories: Set<LoggingService.Category>) {
        LoggingService.setEnabledCategories(categories)
    }

    func debug(_ message: @autoclosure @escaping @Sendable () -> String, category: LoggingService.Category) {
        LoggingService.debug(message(), category: category)
    }

    func info(_ message: @autoclosure @escaping @Sendable () -> String, category: LoggingService.Category) {
        LoggingService.info(message(), category: category)
    }

    func warn(_ message: @autoclosure @escaping @Sendable () -> String, category: LoggingService.Category) {
        LoggingService.warn(message(), category: category)
    }

    func error(_ message: @autoclosure @escaping @Sendable () -> String, category: LoggingService.Category) {
        LoggingService.error(message(), category: category)
    }
}

protocol ClassificationServiceProviding {
    func classify(device: Device) async -> Device.Classification
    func setOUILookupProvider(_ provider: OUILookupProviding?)
    func setRulePipeline(_ builder: @escaping @Sendable () -> ClassificationRulePipeline)
    func resetRulePipeline()
}

struct ClassificationServiceAdapter: ClassificationServiceProviding {
    func classify(device: Device) async -> Device.Classification {
        await ClassificationService.classify(device: device)
    }

    func setOUILookupProvider(_ provider: OUILookupProviding?) {
        ClassificationService.setOUILookupProvider(provider)
    }

    func setRulePipeline(_ builder: @escaping @Sendable () -> ClassificationRulePipeline) {
        ClassificationService.setRulePipeline(builder)
    }

    func resetRulePipeline() {
        ClassificationService.resetRulePipeline()
    }
}

@MainActor
@Observable
final class AppEnvironment {
    @ObservationIgnored let deviceMutationBus: DeviceMutationBus
    @ObservationIgnored let deviceMutationBusProvider: DeviceMutationBusProviding
    @ObservationIgnored let loggingService: LoggingServiceProviding
    @ObservationIgnored let classificationService: ClassificationServiceProviding
    @ObservationIgnored let mutationPublisher: DeviceMutationPublishing
    @ObservationIgnored let ouiLookupProvider: OUILookupProviding

    init(
        deviceMutationBus: DeviceMutationBus = .shared,
        loggingService: LoggingServiceProviding = LoggingServiceAdapter(),
        classificationService: ClassificationServiceProviding = ClassificationServiceAdapter(),
        ouiLookupProvider: OUILookupProviding = OUILookupService.shared
    ) {
        self.deviceMutationBus = deviceMutationBus
        deviceMutationBusProvider = DeviceMutationBusAdapter(bus: deviceMutationBus)
        self.loggingService = loggingService
        self.classificationService = classificationService
        mutationPublisher = DeviceMutationBusPublisher(bus: deviceMutationBus)
        self.ouiLookupProvider = ouiLookupProvider
        self.classificationService.resetRulePipeline()
        self.classificationService.setOUILookupProvider(ouiLookupProvider)
    }

    func makePortScanService(
        ports: [UInt16] = [22, 80, 443],
        timeout: TimeInterval = 1.5
    ) -> PortScanService {
        PortScanService(mutationBus: deviceMutationBus, ports: ports, timeout: timeout)
    }

    func makeHTTPFingerprintService() -> HTTPFingerprintService {
        HTTPFingerprintService(mutationBus: deviceMutationBus)
    }

    func makeSSHHostKeyService() -> SSHHostKeyService {
        SSHHostKeyService(mutationBus: deviceMutationBus)
    }

    func makeSnapshotService(
        persistenceKey: String = "unifiedscanner:devices:v1",
        persistence: DevicePersistence? = nil,
        offlineCheckInterval: TimeInterval = 60,
        allowDocumentationRanges: Bool = false
    ) -> SnapshotService {
        SnapshotService(
            persistenceKey: persistenceKey,
            persistence: persistence,
            classification: ClassificationService.self,
            offlineCheckInterval: offlineCheckInterval,
            mutationPublisher: mutationPublisher,
            ouiLookup: ouiLookupProvider,
            allowDocumentationRanges: allowDocumentationRanges
        )
    }
}
