import Foundation

public struct APIEndpointConfig {
    public static let minimaxGroupIdKey = "api_param_minimax_group_id"
    /// Kimi Billing GetUsages 请求的 scope 列表，逗号分隔，默认 FEATURE_CODING
    public static let kimiScopesKey = "api_param_kimi_scopes"
    public static let glmParamsKey = "api_param_glm_query"

    public static let minimaxBaseURL = URL(string: "https://www.minimaxi.com/v1/api/openplatform/coding_plan/remains")!
    public static let kimiBaseURL = URL(string: "https://www.kimi.com/apiv2/kimi.gateway.billing.v1.BillingService/GetUsages")!
    public static let glmBaseURL = URL(string: "https://bigmodel.cn/api/monitor/usage/quota/limit")!

    public static let defaultMinimaxGroupId = "2027574604226109914"

    public let minimaxUsageURL: URL
    public let kimiUsageURL: URL
    public let glmUsageURL: URL
    public let minimaxGroupId: String
    /// GetUsages 请求体中的 scope 数组，非空；未配置时使用 FEATURE_CODING
    public let kimiScopes: [String]
    public let glmQuery: String

    public init() {
        let defaults = UserDefaults.standard
        let rawGroupId = defaults.string(forKey: Self.minimaxGroupIdKey) ?? Self.defaultMinimaxGroupId
        self.minimaxGroupId = rawGroupId.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawScopes = (defaults.string(forKey: Self.kimiScopesKey) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let parsed = rawScopes.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        self.kimiScopes = parsed.isEmpty ? ["FEATURE_CODING"] : parsed
        self.glmQuery = (defaults.string(forKey: Self.glmParamsKey) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        self.minimaxUsageURL = Self.buildMinimaxURL(groupId: minimaxGroupId)
        self.kimiUsageURL = Self.kimiBaseURL
        self.glmUsageURL = Self.buildURL(baseURL: Self.glmBaseURL, rawQuery: glmQuery)
    }

    private static func buildMinimaxURL(groupId: String) -> URL {
        let effectiveGroupId = groupId.isEmpty ? Self.defaultMinimaxGroupId : groupId
        guard var components = URLComponents(url: Self.minimaxBaseURL, resolvingAgainstBaseURL: false) else {
            return Self.minimaxBaseURL
        }
        components.queryItems = [URLQueryItem(name: "GroupId", value: effectiveGroupId)]
        return components.url ?? Self.minimaxBaseURL
    }

    private static func buildURL(baseURL: URL, rawQuery: String) -> URL {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return baseURL }
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            return baseURL
        }
        components.percentEncodedQuery = trimmed
        return components.url ?? baseURL
    }
}
