import SwiftUI
import AiUseBarCore

struct MenuBarContentView: View {
    @ObservedObject var store: UsageStore
    let isRefreshing: Bool
    let onRefresh: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("菜单栏展示", selection: $store.selectedProvider) {
                ForEach(AIProviderKind.allCases) { provider in
                    Text(provider.rawValue).tag(provider)
                }
            }
            .pickerStyle(.segmented)
            .transaction { transaction in
                transaction.animation = nil
            }

            Text(store.totalSummaryText)
                .font(.headline)

            let selectedProvider = store.selectedProvider
            if let snapshot = store.snapshots[selectedProvider] {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Circle()
                            .fill(color(for: snapshot))
                            .frame(width: 8, height: 8)
                        Text(selectedProvider.rawValue)
                            .font(.subheadline)
                            .fontWeight(.medium)
                        Spacer()
                        Text(usageHeadline(for: snapshot))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    ProgressView(value: progressValue(for: snapshot))
                        .tint(color(for: snapshot))
                        .progressViewStyle(.linear)

                    if
                        let intervalUsed = snapshot.intervalUsedTokens,
                        let intervalTotal = snapshot.intervalTotalTokens,
                        intervalTotal > 0
                    {
                        HStack(spacing: 4) {
                            Text(String(format: "5小时 已用 %.1f%%", intervalUsed / intervalTotal * 100))
                            Spacer()
                            if let resetText = remainingTimeText(until: snapshot.intervalResetsAt) {
                                Text(resetText)
                                    .foregroundStyle(.blue)
                            }
                        }
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    } else if let ratio = snapshot.usageRatio, snapshot.intervalResetsAt != nil {
                        HStack(spacing: 4) {
                            Text(String(format: "日 已用 %.1f%%", ratio * 100))
                            Spacer()
                            if let resetText = remainingTimeText(until: snapshot.intervalResetsAt) {
                                Text(resetText)
                                    .foregroundStyle(.blue)
                            }
                        }
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    }

                    if
                        let weeklyUsed = snapshot.weeklyUsedTokens,
                        let weeklyTotal = snapshot.weeklyTotalTokens,
                        weeklyTotal > 0
                    {
                        ProgressView(value: weeklyProgressValue(for: snapshot))
                            .tint(color(for: snapshot))
                            .progressViewStyle(.linear)

                        HStack(spacing: 4) {
                            Text(String(format: "周 已用 %.1f%%", weeklyUsed / weeklyTotal * 100))
                            Spacer()
                            if let resetText = remainingTimeText(until: snapshot.weeklyResetsAt) {
                                Text(resetText)
                                    .foregroundStyle(.blue)
                            }
                        }
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    } else if let ratio = snapshot.usageRatio {
                        Text(String(format: "已用 %.1f%%", ratio * 100))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("已用 \(Int(snapshot.usedTokens))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(10)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.18), lineWidth: 0.8)
                )
            } else if let error = store.errors[selectedProvider] {
                HStack {
                    Circle().fill(Color.red).frame(width: 8, height: 8)
                    Text(selectedProvider.rawValue)
                    Spacer()
                    Text(error)
                        .lineLimit(1)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } else {
                HStack {
                    Circle().fill(Color.gray).frame(width: 8, height: 8)
                    Text(selectedProvider.rawValue)
                    Spacer()
                    Text("未配置")
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            HStack(spacing: 8) {
                Button(isRefreshing ? "刷新中..." : "刷新") { onRefresh() }
                    .disabled(isRefreshing)

                if isRefreshing {
                    ProgressView()
                        .controlSize(.small)
                }
            }

            Button("设置") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    SettingsWindowController.shared.show()
                }
            }
            Button("退出") { NSApplication.shared.terminate(nil) }
        }
        .padding(12)
        .frame(width: 320)
        .background(.regularMaterial)
        .animation(nil, value: store.selectedProvider)
    }

    private func color(for snapshot: UsageSnapshot) -> Color {
        guard let ratio = snapshot.usageRatio else { return .gray }
        if ratio >= 0.95 { return .red }
        if ratio >= 0.80 { return .orange }
        return .green
    }

    private func progressValue(for snapshot: UsageSnapshot) -> Double {
        guard let ratio = snapshot.usageRatio else { return 0 }
        return min(max(ratio, 0), 1)
    }

    private func weeklyProgressValue(for snapshot: UsageSnapshot) -> Double {
        guard
            let weeklyUsed = snapshot.weeklyUsedTokens,
            let weeklyTotal = snapshot.weeklyTotalTokens,
            weeklyTotal > 0
        else { return 0 }
        return min(max(weeklyUsed / weeklyTotal, 0), 1)
    }

    private func usageHeadline(for snapshot: UsageSnapshot) -> String {
        if let ratio = snapshot.usageRatio {
            return String(format: "%.1f%%", ratio * 100)
        }
        return "已用 \(Int(snapshot.usedTokens))"
    }

    private func remainingTimeText(until date: Date?) -> String? {
        guard let date else { return nil }
        let remaining = date.timeIntervalSinceNow
        guard remaining > 0 else { return nil }

        let hours = Int(remaining) / 3600
        let minutes = (Int(remaining) % 3600) / 60

        if hours > 0 && minutes > 0 {
            return "还剩 \(hours)小时\(minutes)分重置"
        } else if hours > 0 {
            return "还剩 \(hours)小时重置"
        } else if minutes > 0 {
            return "还剩 \(minutes)分重置"
        } else {
            return "即将重置"
        }
    }
}
