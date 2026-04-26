import Foundation

public final class KimiProvider: BaseUsageProvider {
    private let scopes: [String]

    /// 与设置中保存的钥匙串账户一致，值为完整 `Authorization` 头（如 `Bearer …`）
    public static let authorizationKeychainAccount = "kimi_authorization"

    public init(config: APIEndpointConfig) {
        self.scopes = config.kimiScopes
        super.init(provider: .kimi, url: config.kimiUsageURL, apiKeyAccount: Self.authorizationKeychainAccount)
    }

    public override func fetchUsage(using session: URLSession = .shared) async -> ProviderFetchResult {
        guard let auth = KeychainService.shared.read(account: Self.authorizationKeychainAccount)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
            !auth.isEmpty
        else {
            return ProviderFetchResult(provider: provider, snapshot: nil, error: ProviderError.missingAuthorization)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue(auth, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            let body: [String: Any] = ["scope": scopes]
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        } catch {
            return ProviderFetchResult(provider: provider, snapshot: nil, error: ProviderError.parseError("请求体编码失败"))
        }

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

    public override func parseUsage(provider: AIProviderKind, data: Data) throws -> UsageSnapshot {
        let json = try JSONSerialization.jsonObject(with: data)
        guard let object = json as? [String: Any] else {
            throw ProviderError.parseError("Kimi 顶层 JSON 不是对象")
        }

        guard let usages = object["usages"] as? [[String: Any]], !usages.isEmpty else {
            throw ProviderError.parseError("Kimi 缺少 usages")
        }

        let entry = usages.first(where: { ($0["scope"] as? String) == "FEATURE_CODING" }) ?? usages[0]
        let scopeLabel = entry["scope"] as? String

        // 周配额：顶层 detail
        let weeklyDetail = entry["detail"] as? [String: Any]
        let weeklyLimit = Self.toDouble(weeklyDetail?["limit"])
        let weeklyRemaining = Self.toDouble(weeklyDetail?["remaining"])
        let weeklyUsedFromDetail = Self.toDouble(weeklyDetail?["used"])
        let weeklyUsed: Double? = {
            if let u = weeklyUsedFromDetail { return u }
            guard let weeklyLimit, let weeklyRemaining else { return nil }
            return max(weeklyLimit - weeklyRemaining, 0)
        }()
        let weeklyTotal = weeklyLimit
        let weeklyResetsAt = Self.parseResetTime(weeklyDetail?["resetTime"])

        // 5 小时窗口：limits 中 duration 300 分钟
        let limits = entry["limits"] as? [[String: Any]] ?? []
        let intervalEntry: [String: Any]? = limits.first(where: { item in
            guard let window = item["window"] as? [String: Any] else { return false }
            let duration = Self.toDouble(window["duration"])
            let unit = window["timeUnit"] as? String
            return duration == 300 && unit == "TIME_UNIT_MINUTE"
        }) ?? limits.first

        let intervalDetail = intervalEntry?["detail"] as? [String: Any]
        let intervalLimit = Self.toDouble(intervalDetail?["limit"])
        let intervalRemaining = Self.toDouble(intervalDetail?["remaining"])
        let intervalUsedDirect = Self.toDouble(intervalDetail?["used"])
        let intervalUsed: Double = {
            if let u = intervalUsedDirect { return u }
            guard let intervalLimit, let intervalRemaining else { return 0 }
            return max(intervalLimit - intervalRemaining, 0)
        }()
        let intervalTotal = intervalLimit
        let intervalRemainRaw = intervalRemaining
        let intervalResetsAt = Self.parseResetTime(intervalDetail?["resetTime"])

        return UsageSnapshot(
            provider: provider,
            usedTokens: intervalUsed,
            totalTokens: intervalTotal,
            remainingTokensRaw: intervalRemainRaw,
            intervalUsedTokens: intervalUsed,
            intervalTotalTokens: intervalTotal,
            weeklyUsedTokens: weeklyUsed,
            weeklyTotalTokens: weeklyTotal,
            intervalResetsAt: intervalResetsAt,
            weeklyResetsAt: weeklyResetsAt,
            updatedAt: Date(),
            sourceMessage: scopeLabel
        )
    }

    private static func toDouble(_ value: Any?) -> Double? {
        if let num = value as? NSNumber { return num.doubleValue }
        if let str = value as? String, let d = Double(str) { return d }
        return nil
    }

    private static func parseResetTime(_ value: Any?) -> Date? {
        guard let str = value as? String else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: str)
    }
}
