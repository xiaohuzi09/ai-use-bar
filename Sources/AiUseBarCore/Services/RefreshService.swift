import Foundation

public final class RefreshService {
    private let providers: [UsageProviderProtocol]
    private let cache: UsageCacheService
    private let alertEngine: ThresholdAlertEngine
    private let notificationService: NotificationService
    private let settings: AppSettings
    private var lastRefresh: Date?

    public init(
        providers: [UsageProviderProtocol],
        cache: UsageCacheService = UsageCacheService(),
        alertEngine: ThresholdAlertEngine = ThresholdAlertEngine(),
        notificationService: NotificationService = .shared,
        settings: AppSettings = AppSettings()
    ) {
        self.providers = providers
        self.cache = cache
        self.alertEngine = alertEngine
        self.notificationService = notificationService
        self.settings = settings
    }

    public func canRefreshNow() -> Bool {
        guard let lastRefresh else { return true }
        return Date().timeIntervalSince(lastRefresh) >= settings.minRefreshIntervalSeconds
    }

    public func refresh() async -> (results: [ProviderFetchResult], fallback: [UsageSnapshot]) {
        let fallback = cache.load()
        guard canRefreshNow() else {
            return ([], fallback)
        }

        let results = await withTaskGroup(of: ProviderFetchResult.self) { group in
            for provider in providers {
                group.addTask {
                    await provider.fetchUsage(using: .shared)
                }
            }

            var collected: [ProviderFetchResult] = []
            for await item in group {
                collected.append(item)
            }
            return collected
        }

        let snapshots = results.compactMap(\.snapshot)
        cache.save(snapshots)
        lastRefresh = Date()

        for snapshot in snapshots {
            if let alert = alertEngine.evaluate(snapshot, settings: settings) {
                notificationService.notify(title: "AI 用量提醒", body: alert.message)
            }
        }

        return (results, fallback)
    }
}
