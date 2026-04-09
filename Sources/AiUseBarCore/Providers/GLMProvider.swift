import Foundation

public final class GLMProvider: BaseUsageProvider {
    public init(config: APIEndpointConfig) {
        super.init(provider: .glm, url: config.glmUsageURL, apiKeyAccount: "glm_api_key")
    }
}
