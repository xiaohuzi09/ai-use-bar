import Foundation
@testable import AiUseBarCore

#if canImport(XCTest)
import XCTest

final class UsageSnapshotDisplayTests: XCTestCase {
    func testStatusTextUsesUsedTokensWhenRatioAvailable() {
        let snapshot = UsageSnapshot(
            provider: .minimax,
            usedTokens: 300,
            totalTokens: 1000,
            remainingTokensRaw: 700,
            updatedAt: Date()
        )

        XCTAssertEqual(snapshot.statusText, "已用 300")
    }

    func testStatusTextUsesUsedTokensWhenOnlyRemainingRawExists() {
        let snapshot = UsageSnapshot(
            provider: .kimi,
            usedTokens: 180,
            totalTokens: nil,
            remainingTokensRaw: 820,
            updatedAt: Date()
        )

        XCTAssertEqual(snapshot.statusText, "已用 180")
    }

    func testUsagePercentTextForSmallUsageRatio() {
        let snapshot = UsageSnapshot(
            provider: .minimax,
            usedTokens: 7,
            totalTokens: 4500,
            remainingTokensRaw: 4493,
            updatedAt: Date()
        )

        XCTAssertEqual(snapshot.usagePercentText, "0.2%")
    }
}
#endif
