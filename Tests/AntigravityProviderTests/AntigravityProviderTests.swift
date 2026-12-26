@testable import AntigravityProvider
import Core
import Foundation
import XCTest

final class AntigravityProviderTests: XCTestCase {
    override func setUp() {
        DisplayLanguage.selectedLanguageCode = "en"
        DisplayLanguage.setCurrentLocale { Locale(identifier: "en_US") }
    }

    override func tearDown() {
        DisplayLanguage.selectedLanguageCode = nil
        DisplayLanguage.setCurrentLocale { Locale.current }
    }

    func testSetupFindsCLIWithoutRunningItOrRequiringAKey() async {
        XCTAssertEqual(AntigravityProvider.authShape, .apiKeyFree)
        XCTAssertEqual(AntigravityProvider.providerId, "antigravity")
        XCTAssertEqual(AntigravityProvider.setupHelp?.url.host, "antigravity.google")
        for directory in ["/home/test/.local/bin", "/opt/homebrew/bin", "/usr/local/bin", "/custom/bin"] {
            let executable = "\(directory)/agy"
            let result = AntigravityProvider.locate(
                home: "/home/test", path: "::relative:/custom/bin",
                isExecutable: { $0 == executable || $0 == "relative/agy" }
            )
            XCTAssertEqual(result, executable)
        }
        let missing = AntigravityProvider(locate: { nil })
        XCTAssertFalse(missing.isConfigured())
        guard case .setup = await missing.currentSetupState() else {
            return XCTFail("Expected CLI installation guidance")
        }
        let installed = AntigravityProvider(locate: { "/custom/bin/agy" })
        XCTAssertTrue(installed.isConfigured())
        let setup = await installed.currentSetupState()
        XCTAssertNil(setup)
    }

    func testDisplaysEachSharedLimitOnceAndLeadsWithTheTightestLimit() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "usage", withExtension: "json"))
        let quota = try AntigravityReport.quota(from: Data(contentsOf: url))
        XCTAssertEqual(quota.lines.map(\.id), ["gemini-5h", "gemini-weekly", "3p-5h"])
        XCTAssertEqual(quota.lines.map(\.label.resolved), [
            "Gemini Models · 5-hour window", "Gemini Models · Weekly", "Claude and GPT models · 5-hour window",
        ])
        let first = quota.lines[0]
        XCTAssertEqual(first.percentage, 100)
        XCTAssertEqual(first.windowDuration, UsageWindowDuration.fiveHours)
        XCTAssertEqual(first.limitGroup, quota.lines[1].limitGroup)
        XCTAssertNotEqual(first.limitGroup, quota.lines[2].limitGroup)
        XCTAssertEqual(try XCTUnwrap(quota.lines[1].percentage), 56.7211, accuracy: 0.0001)
        XCTAssertEqual(quota.lines[1].windowDuration, UsageWindowDuration.week)
        XCTAssertEqual(quota.lines[2].percentage, 0)
        XCTAssertNil(quota.lines[2].resetDate)
        let reset = try Date("2026-12-02T20:37:12Z", strategy: .iso8601)
        XCTAssertEqual(first.resetDate, reset)
        let countdown = QuotaFormatting.countdown(to: reset)
        XCTAssertEqual(quota.headline.resolved, "\(first.label.resolved) · 100% used · \(countdown)")
        XCTAssertEqual(quota.activityObservation?.metrics.map(\.id), quota.lines.compactMap(\.id))
        XCTAssertEqual(quota.activityObservation?.metrics.first?.value, .number(100))
    }

    func testCountsAreLabeledRemainingAndNeverRankedAsPercentages() throws {
        let quota = try report(buckets: """
        {"window":"5h","remaining_amount":42},
        {"id":"weekly","window":"weekly","remaining_amount":0,"reset_time":null}
        """)
        XCTAssertEqual(quota.lines.count, 2)
        XCTAssertTrue(quota.lines.allSatisfy { $0.percentage == nil && $0.total == nil && $0.used == nil })
        XCTAssertEqual(quota.lines.compactMap { $0.details?.first?.value.resolved }.sorted(), ["0", "42"])
        XCTAssertEqual(quota.lines.first?.details?.first?.label.resolved, "Remaining")
        XCTAssertTrue(quota.headline.resolved.contains("Remaining"))
        XCTAssertFalse(quota.headline.resolved.contains("%"))
    }

    func testTiesAndMissingIDsStayStableAcrossReordering() throws {
        let first = #"{"window":"5h","remaining_fraction":0.5}"#
        let second = #"{"window":"weekly","remaining_fraction":0.5,"reset_time":"2030-01-02T12:00:00.123Z"}"#
        let original = try report(buckets: "\(first),\(second),\(first)")
        let reordered = try report(buckets: "\(second),\(first)")
        XCTAssertEqual(original.lines.count, 2)
        XCTAssertEqual(original.lines.map(\.id), reordered.lines.map(\.id))
        XCTAssertEqual(original.activityObservation, reordered.activityObservation)
        XCTAssertEqual(original.headline.resolved, reordered.headline.resolved)
        XCTAssertEqual(original.lines.compactMap(\.resetDate).count, 1)
    }

    func testDistinguishesUnavailableLimitsFromBrokenOutput() throws {
        for buckets in ["", #"{"disabled":true,"remaining_fraction":1}"#] {
            let quota = try report(buckets: buckets)
            XCTAssertEqual(quota.headline.resolved, "No usage limits reported")
            XCTAssertTrue(quota.lines.isEmpty)
        }
        let broken = """
        null, {"window":"5h"}, {"window":"5h","remaining_fraction":"0.5"},
        {"window":"weekly","remaining_amount":-1}, {"window":"weekly","remaining_fraction":1.1}
        """
        XCTAssertThrowsError(try report(buckets: broken))
        let partial = try report(buckets: """
        \(broken), {"window":"weekly","remaining_fraction":0.25,"extra":true},
        {"window":"5h","remaining_fraction":1,"disabled":true}
        """)
        XCTAssertEqual(partial.lines.map(\.percentage), [75])
        for raw in [
            "not json", #"{"status":"SUCCESS","command":{"name":"usage","data":{}}}"#,
            #"{"status":"SUCCESS","command":{"name":"models","data":{"groups":[]}}}"#,
            #"{"status":"ERROR","command":{"name":"usage","data":{"groups":[]}}}"#,
        ] {
            XCTAssertThrowsError(try AntigravityReport.quota(from: Data(raw.utf8)))
        }
    }

    func testExplicitThrottlingBacksOffUntilASuccessfulCheck() async throws {
        let gate = ProviderRetryGate(now: { 0 })
        let script = ScriptedUsage()
        let provider = AntigravityProvider(locate: { "/fake/agy" }, usage: { _ in await script.next() }, gate: gate)
        let url = AntigravityProvider.baseURL
        for delay: TimeInterval in [300, 600, 1200, 2400, 3600, 3600] {
            gate.clear()
            for _ in 0 ..< 2 {
                do {
                    _ = try await provider.fetchQuota(auth: .apiKeyFree, baseURL: url)
                    XCTFail("Expected throttling")
                } catch {
                    XCTAssertEqual(error as? AntigravityError, .rateLimited)
                }
                XCTAssertEqual(provider.retryGate?.remaining, delay)
            }
        }
        gate.clear()
        let quota = try await provider.fetchQuota(auth: .apiKeyFree, baseURL: url)
        XCTAssertTrue(quota.lines.isEmpty)
        do {
            _ = try await provider.fetchQuota(auth: .apiKeyFree, baseURL: url)
            XCTFail("Expected throttling")
        } catch {
            XCTAssertEqual(error as? AntigravityError, .rateLimited)
            XCTAssertEqual(gate.remaining, 300)
        }
    }

    private func report(buckets: String) throws -> ProviderQuota {
        let raw = """
        {"status":"SUCCESS","command":{"name":"usage","data":{"groups":[
            {"name":"Gemini Models","buckets":[\(buckets)]}
        ]}}}
        """
        return try AntigravityReport.quota(from: Data(raw.utf8))
    }
}

private actor ScriptedUsage {
    private var calls = 0

    func next() -> Data {
        calls += 1
        if calls == 7 {
            return Data(#"{"status":"SUCCESS","command":{"name":"usage","data":{"groups":[]}}}"#.utf8)
        }
        return Data(#"{"status":"ERROR","error":"HTTP 429: Too many requests"}"#.utf8)
    }
}
