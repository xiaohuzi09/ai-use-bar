import Foundation
@testable import AiUseBarCore

#if canImport(XCTest)
import XCTest

final class ThresholdAlertEngineTests: XCTestCase {
    func testWarningAlert() {
        let engine = ThresholdAlertEngine()
        let settings = AppSettings(warningThreshold: 0.8, criticalThreshold: 0.95)
        let snapshot = UsageSnapshot(provider: .kimi, usedTokens: 850, totalTokens: 1000, updatedAt: Date())

        let alert = engine.evaluate(snapshot, settings: settings)
        XCTAssertNotNil(alert)
        XCTAssertTrue(alert?.message.contains("Kimi") == true)
    }

    func testNoAlertWhenUnknownTotal() {
        let engine = ThresholdAlertEngine()
        let snapshot = UsageSnapshot(provider: .kimi, usedTokens: 850, totalTokens: nil, updatedAt: Date())

        let alert = engine.evaluate(snapshot, settings: AppSettings())
        XCTAssertNil(alert)
    }
}
#endif
