import Foundation
import SwiftUI
import AiUseBarCore

@MainActor
public final class UsageStore: ObservableObject {
    private static let selectedProviderDefaultsKey = "menu_bar_selected_provider"

    @Published public private(set) var snapshots: [AIProviderKind: UsageSnapshot] = [:]
    @Published public private(set) var errors: [AIProviderKind: String] = [:]
    @Published public private(set) var lastSyncAt: Date?
    @Published public var selectedProvider: AIProviderKind {
        didSet {
            UserDefaults.standard.set(selectedProvider.rawValue, forKey: Self.selectedProviderDefaultsKey)
        }
    }

    public init() {
        if
            let rawValue = UserDefaults.standard.string(forKey: Self.selectedProviderDefaultsKey),
            let provider = AIProviderKind(rawValue: rawValue)
        {
            selectedProvider = provider
        } else {
            selectedProvider = .minimax
        }
    }

    public func apply(results: [ProviderFetchResult], fallback: [UsageSnapshot]) {
        let fallbackMap = Dictionary(uniqueKeysWithValues: fallback.map { ($0.provider, $0) })

        for result in results {
            if let snapshot = result.snapshot {
                snapshots[result.provider] = snapshot
                errors[result.provider] = nil
            } else {
                errors[result.provider] = result.error?.localizedDescription ?? "未知错误"
                if let cached = fallbackMap[result.provider], snapshots[result.provider] == nil {
                    snapshots[result.provider] = cached
                }
            }
        }
        lastSyncAt = Date()
    }

    public var totalSummaryText: String {
        let valid = snapshots.values.compactMap { $0.usageRatio }
        guard !valid.isEmpty else { return "AI --" }
        let average = valid.reduce(0, +) / Double(valid.count)
        return String(format: "AI %.0f%%", average * 100)
    }

    public var menuBarSummaryText: String {
        let titleText = "AI"
        if let snapshot = snapshots[selectedProvider] {
            if let ratio = snapshot.usageRatio {
                return String(format: "\(titleText) %.1f%%", ratio * 100)
            }
            return "\(titleText) \(snapshot.statusText)"
        }
        if let error = errors[selectedProvider], !error.isEmpty {
            return "\(titleText) Err"
        }
        return "\(titleText) --"
    }
}
