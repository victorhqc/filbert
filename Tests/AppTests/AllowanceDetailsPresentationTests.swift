@testable import App
import Core
import XCTest

final class AllowanceDetailsPresentationTests: XCTestCase {
    private let day: TimeInterval = 24 * 60 * 60
    private let hour: TimeInterval = 60 * 60

    override func setUp() {
        super.setUp()
        DisplayLanguage.selectedLanguageCode = "en"
        DisplayLanguage.setCurrentLocale { Locale(identifier: "en_US") }
    }

    override func tearDown() {
        DisplayLanguage.selectedLanguageCode = nil
        DisplayLanguage.setCurrentLocale { Locale.current }
        super.tearDown()
    }

    func testWeeklyExampleLeadsWithTheGapAndSeparatesTheResetAverage() throws {
        let text = try text(used: 11, remaining: 6 * day + 6 * hour + 32 * 60)
        let details = text.details

        XCTAssertEqual(details.dayHeader, "Day 1 of 7 · Ends in 6h 32m")
        XCTAssertEqual(details.headline.title, "3.3%")
        XCTAssertEqual(details.headline.caption, "More to reach this day’s target")
        XCTAssertEqual(
            details.dayBoundary,
            "Days are counted in 24-hour blocks from the start of your allowance period."
        )
        XCTAssertEqual(details.comparisons.map(\.label), ["Used so far", "Even pace now", "Day-end target"])
        XCTAssertEqual(details.comparisons.map(\.value), ["11%", "10.4%", "14.3%"])
        XCTAssertEqual(details.comparisons[0].fillFraction, 0.77, accuracy: 0.0001)
        XCTAssertEqual(details.comparisons[1].fillFraction, 0.7278, accuracy: 0.0001)
        XCTAssertEqual(details.comparisons[2].fillFraction, 1)
        XCTAssertEqual(details.resetSummary?.title, "About 14.2% per day")
        XCTAssertEqual(details.resetSummary?.explanation, "89% left to spread over 6d 6h")
        XCTAssertEqual(details.resetSummary?.spokenExplanation, "89% left to spread over 6 days, 6 hours")
    }

    func testAverageMatchesFooterUsingUnroundedTime() throws {
        let text = try text(used: 9, remaining: 6 * day + 8.5 * hour)

        XCTAssertEqual(text.allowance, "About 14.3%/day available")
        XCTAssertEqual(text.details.resetSummary?.title, "About 14.3% per day")
        XCTAssertEqual(text.details.resetSummary?.explanation, "91% left to spread over 6d 8h")
    }

    func testDailyResetSummaryKeepsUsagePrecisionInVisibleAndSpokenBudget() throws {
        let text = try text(used: 99.60, precision: 2, remaining: 2 * day)

        XCTAssertEqual(text.used, "99.60% used")
        XCTAssertEqual(text.allowance, "About 0.2%/day available")
        XCTAssertEqual(text.details.resetSummary?.title, "About 0.2% per day")
        XCTAssertEqual(text.details.resetSummary?.explanation, "0.40% left to spread over 2d")
        XCTAssertEqual(text.details.resetSummary?.spokenExplanation, "0.40% left to spread over 2 days")
    }

    func testAllowanceDayDoesNotRestartAtMidnight() throws {
        let start = try date("2026-12-07T20:00:00-08:00")
        let nextMorning = try date("2026-12-08T09:00:00-08:00")
        let text = try text(used: 9, remaining: day * 7 - nextMorning.timeIntervalSince(start), now: nextMorning)

        XCTAssertEqual(text.details.dayHeader, "Day 1 of 7 · Ends in 11h")
    }

    func testExact24HourBoundaryStartsDayTwoWithTheCumulativeTarget() throws {
        let before = try text(used: 9, remaining: 6 * day + 1)
        let after = try text(used: 11, remaining: 6 * day)

        XCTAssertEqual(before.details.dayHeader, "Day 1 of 7 · Less than a minute left")
        XCTAssertEqual(after.details.dayHeader, "Day 2 of 7 · Ends in 24h")
        XCTAssertEqual(after.details.comparisons.map(\.value), ["11%", "14.3%", "28.6%"])
        XCTAssertEqual(after.details.headline.title, "17.6%")
    }

    func testAllowanceDayStillLasts24HoursAcrossAClockChange() throws {
        let start = try date("2026-03-07T20:00:00-08:00")
        let sameLocalTime = try date("2026-03-08T20:00:00-07:00")
        let text = try text(used: 9, remaining: day * 7 - sameLocalTime.timeIntervalSince(start), now: sameLocalTime)

        XCTAssertEqual(text.details.dayHeader, "Day 1 of 7 · Ends in 1h")
    }

    func testOverTargetIsNotANegativeAllowanceOrAWarning() throws {
        let over = try text(used: 20, remaining: 6 * day + 8 * hour)
        let green = try text(used: 15, remaining: 6 * day + 8 * hour)

        XCTAssertEqual(over.details.headline.title, "5.7% over this day’s target")
        XCTAssertEqual(green.details.headline.title, "0.7% over this day’s target")
        XCTAssertEqual(over.details.comparisons[0].fillFraction, 1)
        XCTAssertEqual(over.details.comparisons[2].fillFraction, 5.0 / 7, accuracy: 0.0001)
        XCTAssertTrue(green.accessibilitySentences.contains("Within current allowance"))
    }

    func testGapUsesUnroundedUsageAndTargetAndNeverShowsSignedZero() throws {
        let below = try text(used: 14.24, precision: 2, remaining: 6.5 * day)
        let above = try text(used: 14.32, precision: 2, remaining: 6.5 * day)
        let remaining = try text(used: 14.23, precision: 2, remaining: 6.5 * day)

        XCTAssertEqual(below.details.comparisons[0].value, "14.24%")
        XCTAssertEqual(below.details.headline.title, "At target")
        XCTAssertEqual(above.details.headline.title, "At target")
        XCTAssertEqual(remaining.details.headline.title, "0.1%")
    }

    func testGapRoundsPositiveAndNegativeQuarterPointTiesToEven() throws {
        let below = try text(used: 49.75, precision: 2, remaining: 16 * day, window: 30 * day)
        let above = try text(used: 50.25, precision: 2, remaining: 16 * day, window: 30 * day)

        XCTAssertEqual(below.details.headline.title, "0.2%")
        XCTAssertEqual(above.details.headline.title, "0.2% over this day’s target")
    }

    func testMonthlyTargetsUseAllDaysRatherThanWeeklyDividers() throws {
        let targets = [28: "7.1%", 29: "6.9%", 30: "6.7%", 31: "6.5%"]
        for (days, target) in targets {
            let text = try text(used: 2, remaining: Double(days - 1) * day, window: Double(days) * day)

            XCTAssertEqual(text.details.dayHeader, "Day 2 of \(days) · Ends in 24h")
            XCTAssertEqual(text.details.comparisons[2].value, target)
        }
    }

    func testFractionalMonthStartsOnDayOneAndAdvancesAt24Hours() throws {
        let window = 30.5 * day
        let start = try text(used: 0, remaining: window, window: window)
        let before = try text(used: 2, remaining: window - day + 1, window: window)
        let after = try text(used: 2, remaining: window - day, window: window)

        XCTAssertEqual(start.details.dayHeader, "Day 1 of 31 · Ends in 24h")
        XCTAssertEqual(start.details.comparisons.map(\.value), ["0%", "0.0%", "3.3%"])
        XCTAssertEqual(start.details.comparisons.map(\.fillFraction), [0, 0, 1])
        XCTAssertEqual(before.details.dayHeader, "Day 1 of 31 · Less than a minute left")
        XCTAssertEqual(after.details.dayHeader, "Day 2 of 31 · Ends in 24h")
        XCTAssertEqual(after.details.comparisons[2].value, "6.6%")
    }

    func testFractionalMonthKeepsDayAndGapWhenFooterSwitchesToUntilReset() throws {
        let window = 30.5 * day
        let atSwitch = try text(used: 90, remaining: day, window: window)
        let afterSwitch = try text(used: 90, remaining: day - hour, window: window)

        XCTAssertEqual(atSwitch.allowance, "About 10.0%/day available")
        XCTAssertEqual(atSwitch.details.dayHeader, "Day 30 of 31 · Ends in 12h")
        XCTAssertEqual(atSwitch.details.resetSummary?.title, "About 10.0% per day")
        XCTAssertEqual(afterSwitch.allowance, "10% available until reset")
        XCTAssertEqual(afterSwitch.details.dayHeader, "Day 30 of 31 · Ends in 11h")
        XCTAssertEqual(afterSwitch.details.comparisons[2].value, "98.4%")
        XCTAssertEqual(afterSwitch.details.headline.title, "8.4%")
        XCTAssertEqual(afterSwitch.details.resetSummary?.title, "10% available until reset")
        XCTAssertNil(afterSwitch.details.resetSummary?.explanation)
        XCTAssertTrue(afterSwitch.accessibilitySentences.contains("Ends in 11 hours"))
    }

    func testPartialDayResetSummaryKeepsUsagePrecisionWithoutChangingFooter() throws {
        let text = try text(used: 99.60, precision: 2, remaining: day - hour, window: 30.5 * day)

        XCTAssertEqual(text.allowance, "0% available until reset")
        XCTAssertEqual(text.details.headline.title, "1.2% over this day’s target")
        XCTAssertEqual(text.details.resetSummary?.title, "0.40% available until reset")
    }

    func testFractionalMonthsLastDayStartsAt30DaysAndEndsAtReset() throws {
        let window = 30.5 * day
        let before = try text(used: 90, remaining: 12 * hour + 1, window: window)
        let lastDay = try text(used: 90, remaining: 12 * hour, window: window)

        XCTAssertEqual(before.details.dayHeader, "Day 30 of 31 · Less than a minute left")
        XCTAssertEqual(lastDay.details.dayHeader, "Day 31 of 31 · Ends in 12h")
        XCTAssertEqual(lastDay.details.comparisons[2].value, "100.0%")
        XCTAssertEqual(lastDay.details.headline.title, "10% available until reset")
        XCTAssertNil(lastDay.details.headline.caption)
        XCTAssertNil(lastDay.details.resetSummary)
        XCTAssertFalse(lastDay.accessibilitySentences.contains("Ends in 12 hours"))
    }

    func testLastHoursOfWholeDayWindowsShowRemainingBudgetOnceInsteadOfAGapAndDailyRate() throws {
        for days in [7, 28, 31] {
            let text = try text(used: 90, remaining: 12 * hour, window: Double(days) * day)

            XCTAssertEqual(text.details.dayHeader, "Day \(days) of \(days) · Ends in 12h")
            XCTAssertEqual(text.details.comparisons[2].value, "100.0%")
            XCTAssertEqual(text.details.headline.title, "10% available until reset")
            XCTAssertNil(text.details.headline.caption)
            XCTAssertNil(text.details.resetSummary)
            XCTAssertEqual(text.accessibilitySentences.filter { $0 == text.allowance }.count, 1)
        }
    }

    func testZeroRemainingLeadsWithZeroBudgetOnTheLastDay() throws {
        let text = try text(used: 100, remaining: 12 * hour)

        XCTAssertEqual(text.details.headline.title, "0% available until reset")
        XCTAssertNil(text.details.resetSummary)
        XCTAssertEqual(text.details.comparisons[0].fillFraction, 1)
        XCTAssertEqual(text.details.comparisons[2].fillFraction, 1)
    }

    func testLastDayHeadlineKeepsUsagePrecisionWithoutChangingFooter() throws {
        let text = try text(used: 99.60, precision: 2, remaining: 12 * hour)

        XCTAssertEqual(text.allowance, "0% available until reset")
        XCTAssertEqual(text.details.headline.title, "0.40% available until reset")
        XCTAssertNil(text.details.resetSummary)
    }

    func testVoiceOverAnnouncesDayAndTargetWithoutRepeatingUsageOrAllowance() throws {
        let text = try text(used: 9, remaining: 6 * day + 8 * hour)

        XCTAssertEqual(text.accessibilitySentences, [
            "9% used", "6 days, 8 hours left", "Within current allowance",
            "Day 1 of 7", "Ends in 8 hours", "Even pace now: 9.5%",
            "Target by day’s end: 14.3%", "Remaining to target: 5.3%", "About 14.4%/day available",
        ])
    }

    func testVoiceOverAnnouncesLessThanAMinuteOnceWithoutChangingTheFooter() throws {
        let atOneMinute = try text(used: 90, remaining: 60)
        let inFinalMinute = try text(used: 90, remaining: 59)

        XCTAssertEqual(atOneMinute.accessibilitySentences[1], "1 minute left")
        XCTAssertEqual(inFinalMinute.accessibilitySentences[1], "Less than a minute left")
        XCTAssertEqual(inFinalMinute.accessibilitySentences.filter { $0 == "Less than a minute left" }.count, 1)
        XCTAssertEqual(inFinalMinute.remainingTime, "0m left")
        XCTAssertEqual(inFinalMinute.allowance, "10% available until reset")
        XCTAssertEqual(inFinalMinute.details.dayHeader, "Day 7 of 7 · Less than a minute left")
    }

    func testGermanVoiceOverFinalMinuteDoesNotReferToTheEndOfTheDay() throws {
        DisplayLanguage.selectedLanguageCode = "de-DE"
        DisplayLanguage.setCurrentLocale { Locale(identifier: "de_DE") }
        let text = try text(used: 90, remaining: 59)

        XCTAssertEqual(text.accessibilitySentences[1], "Noch weniger als eine Minute")
        XCTAssertEqual(text.details.dayHeader, "Tag 7 von 7 · Noch weniger als eine Minute")
    }

    func testGermanDetailsUseTheDisplayLanguageAndLocalizedNumbersAndDuration() throws {
        DisplayLanguage.selectedLanguageCode = "de-DE"
        DisplayLanguage.setCurrentLocale { Locale(identifier: "de_DE") }
        let text = try text(used: 9.5, precision: 1, remaining: 6 * day + 8 * hour)

        XCTAssertEqual(text.details.dayHeader, "Tag 1 von 7 · Noch 8h bis Tagesende")
        XCTAssertEqual(text.details.comparisons[0].label, "Bisher verbraucht")
        XCTAssertEqual(text.details.comparisons[0].value, "9,5 %")
        XCTAssertEqual(text.details.resetSummary?.title, "Etwa 14,3 % pro Tag")
        XCTAssertTrue(text.accessibilitySentences.contains("Noch 8 Stunden bis Tagesende"))
    }

    private func text(
        used: Double,
        precision: Int = 0,
        remaining: TimeInterval,
        window: TimeInterval = UsageWindowDuration.week,
        now: Date = Date(timeIntervalSince1970: 1_700_000_000)
    ) throws -> PacedUsageLineText {
        let line = UsageLine(
            label: DisplayText(verbatim: "Usage"),
            percentage: used,
            percentageFractionLength: precision,
            resetDate: now.addingTimeInterval(remaining),
            windowDuration: window
        )
        return try PacedUsageLineText(pace: XCTUnwrap(BudgetPace(line: line, now: now)), forecast: nil)
    }

    private func date(_ string: String) throws -> Date {
        try XCTUnwrap(ISO8601DateFormatter().date(from: string))
    }
}
