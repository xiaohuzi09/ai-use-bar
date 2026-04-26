import Foundation

public enum AIProviderKind: String, CaseIterable, Codable, Identifiable {
    case minimax = "Minimax"
    case kimi = "Kimi"
    case glm = "GLM"

    public var id: String { rawValue }
}

public enum UsageLevel: String, Codable {
    case normal
    case warning
    case critical
    case error
    case unknown
}

public struct UsageSnapshot: Codable, Equatable, Identifiable {
    public var id: String { provider.rawValue }
    public let provider: AIProviderKind
    public let usedTokens: Double
    public let totalTokens: Double?
    public let remainingTokensRaw: Double?
    public let intervalUsedTokens: Double?
    public let intervalTotalTokens: Double?
    public let weeklyUsedTokens: Double?
    public let weeklyTotalTokens: Double?
    public let intervalResetsAt: Date?
    public let weeklyResetsAt: Date?
    public let updatedAt: Date
    public let sourceMessage: String?

    public init(
        provider: AIProviderKind,
        usedTokens: Double,
        totalTokens: Double?,
        remainingTokensRaw: Double? = nil,
        intervalUsedTokens: Double? = nil,
        intervalTotalTokens: Double? = nil,
        weeklyUsedTokens: Double? = nil,
        weeklyTotalTokens: Double? = nil,
        intervalResetsAt: Date? = nil,
        weeklyResetsAt: Date? = nil,
        updatedAt: Date,
        sourceMessage: String? = nil
    ) {
        self.provider = provider
        self.usedTokens = usedTokens
        self.totalTokens = totalTokens
        self.remainingTokensRaw = remainingTokensRaw
        self.intervalUsedTokens = intervalUsedTokens
        self.intervalTotalTokens = intervalTotalTokens
        self.weeklyUsedTokens = weeklyUsedTokens
        self.weeklyTotalTokens = weeklyTotalTokens
        self.intervalResetsAt = intervalResetsAt
        self.weeklyResetsAt = weeklyResetsAt
        self.updatedAt = updatedAt
        self.sourceMessage = sourceMessage
    }

    public var usageRatio: Double? {
        guard let totalTokens, totalTokens > 0 else { return nil }
        return usedTokens / totalTokens
    }

    public var usagePercentText: String {
        guard let ratio = usageRatio else { return "unknown" }
        return String(format: "%.1f%%", ratio * 100)
    }

    public var remainingTokens: Double? {
        guard let totalTokens else { return nil }
        return max(totalTokens - usedTokens, 0)
    }

    public var statusText: String {
        if usedTokens > 0 {
            return "已用 \(Int(usedTokens))"
        }
        if let remaining = remainingTokensRaw, remaining > 0 {
            return "已用 \(Int(usedTokens))"
        }
        return "unknown"
    }
}

public struct ProviderFetchResult {
    public let provider: AIProviderKind
    public let snapshot: UsageSnapshot?
    public let error: Error?

    public init(provider: AIProviderKind, snapshot: UsageSnapshot?, error: Error?) {
        self.provider = provider
        self.snapshot = snapshot
        self.error = error
    }
}

public enum ProviderError: LocalizedError, Equatable {
    case missingAPIKey
    /// Kimi GetUsages：设置中未填写 Authorization 请求头
    case missingAuthorization
    case invalidResponse
    case unauthenticated
    case rateLimited
    case serverError(Int)
    case network(String)
    case parseError(String)

    public var errorDescription: String? {
        switch self {
        case .missingAPIKey: return "未配置 API Key"
        case .missingAuthorization: return "未配置 Kimi Authorization"
        case .invalidResponse: return "接口响应无效"
        case .unauthenticated: return "鉴权失败，请检查 API Key"
        case .rateLimited: return "请求过于频繁，已触发限流"
        case .serverError(let code): return "服务异常: \(code)"
        case .network(let message): return "网络异常: \(message)"
        case .parseError(let message): return "解析失败: \(message)"
        }
    }
}

public protocol UsageProviderProtocol {
    var provider: AIProviderKind { get }
    func fetchUsage(using session: URLSession) async -> ProviderFetchResult
}
