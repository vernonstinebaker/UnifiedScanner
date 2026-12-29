import Foundation

/// Metadata describing the running app build, injected by the `Inject Git Version` build phase.
public struct AppVersionInfo: Equatable, Sendable {
    public let shortVersion: String
    public let buildNumber: String
    public let gitCommit: String

    public init(shortVersion: String, buildNumber: String, gitCommit: String) {
        self.shortVersion = Self.normalized(shortVersion, fallback: "0.0.0")
        self.buildNumber = Self.normalized(buildNumber, fallback: "0")
        self.gitCommit = Self.normalized(gitCommit, fallback: "unknown")
    }

    public init(infoDictionary: [String: Any]) {
        let short = infoDictionary["CFBundleShortVersionString"] as? String
        let build = infoDictionary["CFBundleVersion"] as? String
        let commit = infoDictionary["GitCommit"] as? String
        self.init(
            shortVersion: short ?? "",
            buildNumber: build ?? "",
            gitCommit: commit ?? ""
        )
    }

    public static var current: AppVersionInfo {
        AppVersionInfo(infoDictionary: Bundle.main.infoDictionary ?? [:])
    }

    public var displayString: String {
        "\(shortVersion) (\(buildNumber), \(gitCommit))"
    }

    private static func normalized(_ value: String, fallback: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallback : trimmed
    }
}
