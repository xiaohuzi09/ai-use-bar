import Foundation
@testable import AiUseBarCore

#if canImport(XCTest)
import XCTest

final class ProviderParsingTests: XCTestCase {
    override func tearDown() {
        super.tearDown()
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: APIEndpointConfig.minimaxGroupIdKey)
        defaults.removeObject(forKey: APIEndpointConfig.kimiScopesKey)
        defaults.removeObject(forKey: APIEndpointConfig.glmParamsKey)
    }

    func testParseCommonUsageFields() throws {
        let provider = BaseUsageProvider(
            provider: .minimax,
            url: URL(string: "https://example.com")!,
            apiKeyAccount: "unused"
        )

        let data = "{\"used_tokens\":1200,\"total_tokens\":4000}".data(using: .utf8)!
        let snapshot = try provider.parseUsage(provider: .minimax, data: data)

        XCTAssertEqual(snapshot.usedTokens, 1200)
        XCTAssertEqual(snapshot.totalTokens, 4000)
        XCTAssertEqual(snapshot.usagePercentText, "30.0%")
    }

    func testParseNestedDataFields() throws {
        let provider = BaseUsageProvider(
            provider: .glm,
            url: URL(string: "https://example.com")!,
            apiKeyAccount: "unused"
        )

        let data = "{\"data\":{\"consumed_tokens\":250,\"quota\":1000}}".data(using: .utf8)!
        let snapshot = try provider.parseUsage(provider: .glm, data: data)

        XCTAssertEqual(snapshot.usedTokens, 250)
        XCTAssertEqual(snapshot.totalTokens, 1000)
    }

    func testEndpointConfigBuildsFixedBaseURLWithPlatformParams() throws {
        let defaults = UserDefaults.standard
        defaults.set("group-42", forKey: APIEndpointConfig.minimaxGroupIdKey)
        defaults.set("FEATURE_CODING,OTHER", forKey: APIEndpointConfig.kimiScopesKey)
        defaults.set("plan=pro", forKey: APIEndpointConfig.glmParamsKey)

        let config = APIEndpointConfig()

        XCTAssertEqual(config.minimaxUsageURL.absoluteString, "https://www.minimaxi.com/v1/api/openplatform/coding_plan/remains?GroupId=group-42")
        XCTAssertEqual(
            config.kimiUsageURL.absoluteString,
            "https://www.kimi.com/apiv2/kimi.gateway.billing.v1.BillingService/GetUsages"
        )
        XCTAssertEqual(config.kimiScopes, ["FEATURE_CODING", "OTHER"])
        XCTAssertEqual(config.glmUsageURL.absoluteString, "https://bigmodel.cn/api/monitor/usage/quota/limit?plan=pro")
    }

    func testMinimaxParsesIntervalUsageCountAsRemaining() throws {
        let provider = MinimaxProvider(config: APIEndpointConfig())
        let data = """
        {
          "model_remains": [
            {
              "current_interval_total_count": 4500,
              "current_interval_usage_count": 4493,
              "current_weekly_total_count": 45000,
              "current_weekly_usage_count": 43937,
              "model_name": "MiniMax-M*"
            }
          ]
        }
        """.data(using: .utf8)!

        let snapshot = try provider.parseUsage(provider: .minimax, data: data)

        XCTAssertEqual(snapshot.totalTokens, 4500)
        XCTAssertEqual(snapshot.remainingTokensRaw, 4493)
        XCTAssertEqual(snapshot.usedTokens, 7)
        XCTAssertEqual(snapshot.intervalUsedTokens, 7)
        XCTAssertEqual(snapshot.intervalTotalTokens, 4500)
        XCTAssertEqual(snapshot.weeklyUsedTokens, 1063)
        XCTAssertEqual(snapshot.weeklyTotalTokens, 45000)
        XCTAssertEqual(snapshot.usagePercentText, "0.2%")
    }

    func testGLMParsesQuotaLimitResponse() throws {
        let provider = GLMProvider(config: APIEndpointConfig())
        let data = """
        {
          "code": 200,
          "msg": "操作成功",
          "data": {
            "limits": [
              {
                "type": "TOKENS_LIMIT",
                "unit": 3,
                "number": 5,
                "percentage": 22,
                "nextResetTime": 1777480064392
              },
              {
                "type": "TOKENS_LIMIT",
                "unit": 6,
                "number": 1,
                "percentage": 39,
                "nextResetTime": 1777946408992
              },
              {
                "type": "TIME_LIMIT",
                "unit": 5,
                "number": 1,
                "usage": 1000,
                "currentValue": 0,
                "remaining": 1000,
                "percentage": 0,
                "nextResetTime": 1779935670993
              }
            ],
            "level": "pro"
          },
          "success": true
        }
        """.data(using: .utf8)!

        let snapshot = try provider.parseUsage(provider: .glm, data: data)

        // Daily (unit=3): number=5, percentage=22
        XCTAssertEqual(snapshot.totalTokens, 5)
        XCTAssertEqual(snapshot.usedTokens, 1.1, accuracy: 0.001)
        XCTAssertEqual(snapshot.intervalTotalTokens, 5)
        XCTAssertEqual(snapshot.intervalUsedTokens, 1.1, accuracy: 0.001)
        XCTAssertEqual(snapshot.usagePercentText, "22.0%")
        XCTAssertEqual(snapshot.sourceMessage, "TOKENS_LIMIT")

        let expectedReset = Date(timeIntervalSince1970: 1777480064.392)
        XCTAssertEqual(snapshot.intervalResetsAt, expectedReset)

        // Weekly (unit=6): number=1, percentage=39
        XCTAssertEqual(snapshot.weeklyTotalTokens, 1)
        XCTAssertEqual(snapshot.weeklyUsedTokens, 0.39, accuracy: 0.001)
        let weeklyExpectedReset = Date(timeIntervalSince1970: 1777946408.992)
        XCTAssertEqual(snapshot.weeklyResetsAt, weeklyExpectedReset)
    }

    func testGLMParsesQuotaLimitWithRemaining() throws {
        let provider = GLMProvider(config: APIEndpointConfig())
        let data = """
        {
          "data": {
            "limits": [
              {
                "type": "TIME_LIMIT",
                "unit": 5,
                "number": 1,
                "usage": 1000,
                "currentValue": 0,
                "remaining": 750,
                "percentage": 25,
                "nextResetTime": 1779935670993
              }
            ]
          }
        }
        """.data(using: .utf8)!

        let snapshot = try provider.parseUsage(provider: .glm, data: data)

        // Falls back to TIME_LIMIT when no TOKENS_LIMIT present
        // remaining=750, usage=1000 => used=250
        XCTAssertEqual(snapshot.totalTokens, 1000)
        XCTAssertEqual(snapshot.usedTokens, 250)
        XCTAssertEqual(snapshot.intervalTotalTokens, 1000)
        XCTAssertEqual(snapshot.intervalUsedTokens, 250)
        XCTAssertEqual(snapshot.usagePercentText, "25.0%")
    }

    func testKimiParsesBillingGetUsagesResponse() throws {
        let provider = KimiProvider(config: APIEndpointConfig())
        let data = """
        {
          "usages": [
            {
              "scope": "FEATURE_CODING",
              "detail": {
                "limit": "100",
                "remaining": "100",
                "resetTime": "2026-04-16T13:17:06.168845Z"
              },
              "limits": [
                {
                  "window": {
                    "duration": 300,
                    "timeUnit": "TIME_UNIT_MINUTE"
                  },
                  "detail": {
                    "limit": "100",
                    "used": "1",
                    "remaining": "99",
                    "resetTime": "2026-04-09T18:17:06.168845Z"
                  }
                }
              ]
            }
          ]
        }
        """.data(using: .utf8)!

        let snapshot = try provider.parseUsage(provider: .kimi, data: data)

        XCTAssertEqual(snapshot.usedTokens, 1)
        XCTAssertEqual(snapshot.totalTokens, 100)
        XCTAssertEqual(snapshot.remainingTokensRaw, 99)
        XCTAssertEqual(snapshot.intervalUsedTokens, 1)
        XCTAssertEqual(snapshot.intervalTotalTokens, 100)
        XCTAssertEqual(snapshot.weeklyUsedTokens, 0)
        XCTAssertEqual(snapshot.weeklyTotalTokens, 100)
        XCTAssertEqual(snapshot.usagePercentText, "1.0%")
        XCTAssertEqual(snapshot.sourceMessage, "FEATURE_CODING")

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        XCTAssertEqual(snapshot.intervalResetsAt, formatter.date(from: "2026-04-09T18:17:06.168845Z"))
        XCTAssertEqual(snapshot.weeklyResetsAt, formatter.date(from: "2026-04-16T13:17:06.168845Z"))
    }
}
#endif
