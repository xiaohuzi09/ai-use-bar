import Foundation

public struct ThresholdAlert {
    public let provider: AIProviderKind
    public let message: String
}

public final class ThresholdAlertEngine {
    public init() {}

    public func evaluate(_ snapshot: UsageSnapshot, settings: AppSettings) -> ThresholdAlert? {
        guard let ratio = snapshot.usageRatio else { return nil }
        if ratio >= settings.criticalThreshold {
            return ThresholdAlert(provider: snapshot.provider, message: "\(snapshot.provider.rawValue) 使用率已达 \(snapshot.usagePercentText)")
        }
        if ratio >= settings.warningThreshold {
            return ThresholdAlert(provider: snapshot.provider, message: "\(snapshot.provider.rawValue) 使用率接近阈值: \(snapshot.usagePercentText)")
        }
        return nil
    }
}
