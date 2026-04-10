import Foundation

public final class MinimaxProvider: BaseUsageProvider {
    public init(config: APIEndpointConfig) {
        // 用量请求仅依赖 URL 中的 GroupId，不使用钥匙串；此处账户名仅占位以满足基类初始化。
        super.init(provider: .minimax, url: config.minimaxUsageURL, apiKeyAccount: "_minimax_no_keychain")
    }

    /// 仅使用 GroupId 查询参数，不读取钥匙串、不设置 Authorization。
    public override func fetchUsage(using session: URLSession = .shared) async -> ProviderFetchResult {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                return ProviderFetchResult(provider: provider, snapshot: nil, error: ProviderError.invalidResponse)
            }

            switch http.statusCode {
            case 200...299:
                do {
                    let snapshot = try parseUsage(provider: provider, data: data)
                    return ProviderFetchResult(provider: provider, snapshot: snapshot, error: nil)
                } catch {
                    return ProviderFetchResult(provider: provider, snapshot: nil, error: error)
                }
            case 401, 403:
                return ProviderFetchResult(provider: provider, snapshot: nil, error: ProviderError.unauthenticated)
            case 429:
                return ProviderFetchResult(provider: provider, snapshot: nil, error: ProviderError.rateLimited)
            default:
                return ProviderFetchResult(provider: provider, snapshot: nil, error: ProviderError.serverError(http.statusCode))
            }
        } catch {
            return ProviderFetchResult(provider: provider, snapshot: nil, error: ProviderError.network(error.localizedDescription))
        }
    }

    // Minimax coding plan 接口返回 model_remains 数组，按需求取第一个元素。
    public override func parseUsage(provider: AIProviderKind, data: Data) throws -> UsageSnapshot {
        let json = try JSONSerialization.jsonObject(with: data)
        guard let object = json as? [String: Any] else {
            throw ProviderError.parseError("Minimax 顶层 JSON 不是对象")
        }

        guard let remains = object["model_remains"] as? [[String: Any]], let first = remains.first else {
            // 如果不是这个 schema，回退到通用解析，避免兼容性回归。
            return try super.parseUsage(provider: provider, data: data)
        }

        let total = Self.toDouble(first["current_interval_total_count"])
        // Minimax 的 current_interval_usage_count 实际表示“剩余量”。
        let intervalRemaining = Self.toDouble(first["current_interval_usage_count"])
        let used = if let total, total > 0, let intervalRemaining {
            max(total - intervalRemaining, 0.0)
        } else {
            0.0
        }
        let remain = intervalRemaining ?? Self.toDouble(first["remains_time"])
        let weeklyTotal = Self.toDouble(first["current_weekly_total_count"])
        let weeklyRemaining = Self.toDouble(first["current_weekly_usage_count"])
        let weeklyUsed: Double? = if let weeklyTotal, weeklyTotal > 0, let weeklyRemaining {
            max(weeklyTotal - weeklyRemaining, 0.0)
        } else {
            nil
        }
        let modelName = first["model_name"] as? String

        return UsageSnapshot(
            provider: provider,
            usedTokens: used,
            totalTokens: total,
            remainingTokensRaw: remain,
            intervalUsedTokens: used,
            intervalTotalTokens: total,
            weeklyUsedTokens: weeklyUsed,
            weeklyTotalTokens: weeklyTotal,
            updatedAt: Date(),
            sourceMessage: modelName
        )
    }

    private static func toDouble(_ value: Any?) -> Double? {
        if let num = value as? NSNumber { return num.doubleValue }
        if let str = value as? String, let d = Double(str) { return d }
        return nil
    }
}
