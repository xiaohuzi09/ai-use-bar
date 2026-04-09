import Foundation

public struct AppSettings: Codable, Equatable {
    public var warningThreshold: Double
    public var criticalThreshold: Double
    public var refreshIntervalSeconds: Double
    public var minRefreshIntervalSeconds: Double

    public init(
        warningThreshold: Double = 0.80,
        criticalThreshold: Double = 0.95,
        refreshIntervalSeconds: Double = 300,
        minRefreshIntervalSeconds: Double = 30
    ) {
        self.warningThreshold = warningThreshold
        self.criticalThreshold = criticalThreshold
        self.refreshIntervalSeconds = refreshIntervalSeconds
        self.minRefreshIntervalSeconds = minRefreshIntervalSeconds
    }
}
