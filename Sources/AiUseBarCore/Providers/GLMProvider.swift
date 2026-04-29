import Foundation

public final class GLMProvider: BaseUsageProvider {
    public static let apiKeyAccount = "glm_authorization"

    public init(config: APIEndpointConfig) {
        super.init(provider: .glm, url: config.glmUsageURL, apiKeyAccount: Self.apiKeyAccount)
    }

    public override func fetchUsage(using session: URLSession = .shared) async -> ProviderFetchResult {
        guard let key = KeychainService.shared.read(account: Self.apiKeyAccount),
              !key.isEmpty
        else {
            print("[GLM] 未配置 Authorization")
            return ProviderFetchResult(provider: provider, snapshot: nil, error: ProviderError.missingAPIKey)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.setValue(key, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        print("[GLM] 请求 URL: \(url.absoluteString)")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                return ProviderFetchResult(provider: provider, snapshot: nil, error: ProviderError.invalidResponse)
            }

            let body = String(data: data, encoding: .utf8) ?? "无法解码"
            print("[GLM] 状态码: \(http.statusCode)")
            print("[GLM] 响应体: \(body)")

            switch http.statusCode {
            case 200...299:
                do {
                    let snapshot = try parseUsage(provider: provider, data: data)
                    return ProviderFetchResult(provider: provider, snapshot: snapshot, error: nil)
                } catch {
                    print("[GLM] 解析失败: \(error)")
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
            print("[GLM] 网络错误: \(error.localizedDescription)")
            return ProviderFetchResult(provider: provider, snapshot: nil, error: ProviderError.network(error.localizedDescription))
        }
    }

    public override func parseUsage(provider: AIProviderKind, data: Data) throws -> UsageSnapshot {
        let json = try JSONSerialization.jsonObject(with: data)
        guard let object = json as? [String: Any] else {
            throw ProviderError.parseError("GLM 顶层 JSON 不是对象")
        }

        guard let dataObj = object["data"] as? [String: Any],
              let limits = dataObj["limits"] as? [[String: Any]], !limits.isEmpty else {
            let raw = String(data: data, encoding: .utf8) ?? "无法解码"
            throw ProviderError.parseError("GLM 缺少 data.limits，原始: \(raw.prefix(300))")
        }

        let tokenLimits = limits.filter { $0["type"] as? String == "TOKENS_LIMIT" }

        let daily = tokenLimits.first(where: { Self.toDouble($0["unit"]) == 3 })
        let weekly = tokenLimits.first(where: { Self.toDouble($0["unit"]) == 6 })
        let fallback = tokenLimits.first ?? limits[0]

        let dailySnapshot = Self.extract(from: daily ?? fallback)
        let weeklySnapshot = weekly.map(Self.extract) ?? dailySnapshot

        return UsageSnapshot(
            provider: provider,
            usedTokens: dailySnapshot.used,
            totalTokens: dailySnapshot.total,
            intervalUsedTokens: dailySnapshot.used,
            intervalTotalTokens: dailySnapshot.total,
            weeklyUsedTokens: weeklySnapshot.used,
            weeklyTotalTokens: weeklySnapshot.total,
            intervalResetsAt: dailySnapshot.resetsAt,
            weeklyResetsAt: weeklySnapshot.resetsAt,
            updatedAt: Date(),
            sourceMessage: (daily ?? fallback)["type"] as? String
        )
    }

    private static func extract(from limit: [String: Any]) -> (used: Double, total: Double?, resetsAt: Date?) {
        let percentage = toDouble(limit["percentage"]) ?? 0
        let remaining = toDouble(limit["remaining"])
        let usageTotal = toDouble(limit["usage"])

        let total: Double?
        let used: Double

        if let remaining = remaining, let usageTotal = usageTotal, usageTotal > 0 {
            total = usageTotal
            used = max(usageTotal - remaining, 0)
        } else {
            total = 100
            used = percentage
        }

        let resetTimeMs = toDouble(limit["nextResetTime"])
        let resetsAt: Date? = resetTimeMs.map { Date(timeIntervalSince1970: $0 / 1000.0) }

        return (used, total, resetsAt)
    }

    private static func toDouble(_ value: Any?) -> Double? {
        if let num = value as? NSNumber { return num.doubleValue }
        if let str = value as? String, let d = Double(str) { return d }
        return nil
    }
}
