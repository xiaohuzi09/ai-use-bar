import Foundation

public final class UsageCacheService {
    private let fileURL: URL

    public init(filename: String = "usage-cache.json") {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        let folder = base.appendingPathComponent("AiUseBar", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        self.fileURL = folder.appendingPathComponent(filename)
    }

    public func save(_ snapshots: [UsageSnapshot]) {
        do {
            let data = try JSONEncoder().encode(snapshots)
            try data.write(to: fileURL)
        } catch {
            AppLogger.error("缓存写入失败: \(error.localizedDescription)")
        }
    }

    public func load() -> [UsageSnapshot] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        return (try? JSONDecoder().decode([UsageSnapshot].self, from: data)) ?? []
    }
}
