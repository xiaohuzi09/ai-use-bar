import SwiftUI
import AiUseBarCore

@main
struct AiUseBarApp: App {
    @StateObject private var store = UsageStore()
    @State private var refreshService = AiUseBarApp.makeRefreshService()
    @State private var autoRefreshTask: Task<Void, Never>?
    @State private var isRefreshing = false
    @State private var isMenuContentVisible = false
    @State private var frozenMenuBarSummaryText: String?
    private let autoRefreshIntervalNanoseconds: UInt64 = 30_000_000_000

    init() {
        NotificationService.shared.requestPermissionIfNeeded()
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarContentView(
                store: store,
                isRefreshing: isRefreshing
            ) {
                Task { await refreshNow() }
            }
            .onAppear {
                isMenuContentVisible = true
                // 弹窗打开时冻结摘要，避免切换平台时触发锚点重算。
                frozenMenuBarSummaryText = store.menuBarSummaryText
            }
            .onDisappear {
                isMenuContentVisible = false
                frozenMenuBarSummaryText = nil
            }
        } label: {
            Text(displayedMenuBarSummaryText)
                // 固定状态栏项宽度，避免文本长度变化导致弹窗锚点左右移动。
                .frame(width: 120, alignment: .leading)
                .lineLimit(1)
                .monospacedDigit()
                .task {
                    await startAutoRefreshIfNeeded()
                }
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
        }
    }

    @MainActor
    private func apply(_ payload: (results: [ProviderFetchResult], fallback: [UsageSnapshot])) {
        store.apply(results: payload.results, fallback: payload.fallback)
    }

    @MainActor
    private func refreshNow() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        let payload = await refreshService.refresh()
        apply(payload)
    }

    @MainActor
    private func startAutoRefreshIfNeeded() async {
        guard autoRefreshTask == nil else { return }
        autoRefreshTask = Task {
            await refreshNow()
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: autoRefreshIntervalNanoseconds)
                if Task.isCancelled { break }
                await refreshNow()
            }
        }
    }

    private static func makeRefreshService() -> RefreshService {
        let config = APIEndpointConfig()
        let providers: [UsageProviderProtocol] = [
            MinimaxProvider(config: config),
            KimiProvider(config: config),
            GLMProvider(config: config)
        ]
        return RefreshService(providers: providers)
    }

    private var displayedMenuBarSummaryText: String {
        if isMenuContentVisible, let frozenMenuBarSummaryText {
            return frozenMenuBarSummaryText
        }
        return store.menuBarSummaryText
    }
}
