import Foundation

public class BaseUsageProvider: UsageProviderProtocol {
    public let provider: AIProviderKind
    /// 子类重写请求时读取（如 Kimi POST）
    let url: URL
    private let apiKeyAccount: String

    public init(provider: AIProviderKind, url: URL, apiKeyAccount: String) {
        self.provider = provider
        self.url = url
        self.apiKeyAccount = apiKeyAccount
    }

    public func fetchUsage(using session: URLSession = .shared) async -> ProviderFetchResult {
        guard let key = KeychainService.shared.read(account: apiKeyAccount), !key.isEmpty else {
            return ProviderFetchResult(provider: provider, snapshot: nil, error: ProviderError.missingAPIKey)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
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

    // 兼容多平台返回结构，优先解析常见字段，不强绑单一 schema。
    public func parseUsage(provider: AIProviderKind, data: Data) throws -> UsageSnapshot {
        let json = try JSONSerialization.jsonObject(with: data)
        guard let object = json as? [String: Any] else {
            throw ProviderError.parseError("顶层 JSON 不是对象")
        }

        let directUsed = findNumber(in: object, keys: ["used_tokens", "usedToken", "total_used", "consumed_tokens", "usage", "used"])
        let total = findNumber(in: object, keys: ["total_tokens", "quota", "limit_tokens", "plan_total", "total", "plan_limit"])
        let remaining = findNumber(in: object, keys: ["remains", "remaining", "remain_tokens", "left_tokens", "balance"])
        let used = directUsed ?? {
            guard let total, let remaining else { return 0 }
            return max(total - remaining, 0)
        }()

        let message = (object["message"] as? String) ?? (object["msg"] as? String)
        return UsageSnapshot(
            provider: provider,
            usedTokens: used,
            totalTokens: total,
            remainingTokensRaw: remaining,
            updatedAt: Date(),
            sourceMessage: message
        )
    }

    private func findNumber(in object: [String: Any], keys: [String]) -> Double? {
        for key in keys {
            if let value = lookup(in: object, keyPath: key) {
                if let number = value as? NSNumber { return number.doubleValue }
                if let text = value as? String, let number = Double(text) { return number }
            }
        }

        // 兜底: 从常见嵌套 data 节点继续找
        if let nested = object["data"] as? [String: Any] {
            for key in keys {
                if let value = nested[key] {
                    if let number = value as? NSNumber { return number.doubleValue }
                    if let text = value as? String, let number = Double(text) { return number }
                }
            }
        }
        return nil
    }

    private func lookup(in object: [String: Any], keyPath: String) -> Any? {
        if let direct = object[keyPath] { return direct }
        if keyPath.contains(".") {
            let parts = keyPath.split(separator: ".").map(String.init)
            var cursor: Any = object
            for part in parts {
                guard let dict = cursor as? [String: Any], let next = dict[part] else { return nil }
                cursor = next
            }
            return cursor
        }
        return nil
    }
}
