import Core
import Foundation

struct AllowanceDetailsPresentation: Equatable {
    struct Headline: Equatable {
        let title: String
        var caption: String?
    }

    enum ComparisonKind {
        case used
        case evenPace
        case dayEnd

        var label: String {
            switch self {
            case .used:
                String(displayLocalized: "Used so far", bundle: .module)
            case .evenPace:
                String(displayLocalized: "Even pace now", bundle: .module)
            case .dayEnd:
                String(displayLocalized: "Day-end target", bundle: .module)
            }
        }
    }

    struct Comparison: Equatable {
        let kind: ComparisonKind
        let label: String
        let value: String
        let fillFraction: Double

        init(_ kind: ComparisonKind, percentage: Double, scaleEnd: Double, fractionLength: Int = 1) {
            self.kind = kind
            label = kind.label
            value = QuotaFormatting.percentage(percentage, fractionLength: fractionLength)
            fillFraction = percentage / scaleEnd
        }
    }

    struct ResetSummary: Equatable {
        let title: String
        var explanation: String?
        var spokenExplanation: String?
    }

    let dayLabel: String
    let dayEnd: String
    let spokenDayEnd: String
    let headline: Headline
    let comparisons: [Comparison]
    let resetSummary: ResetSummary?
    let rowAccessibilitySentences: [String]

    var dayHeader: String {
        "\(dayLabel) · \(dayEnd)"
    }

    var dayBoundary: String {
        String(
            displayLocalized: "Days are counted in 24-hour blocks from the start of your allowance period.",
            bundle: .module
        )
    }

    init(pace: BudgetPace) {
        let day = pace.allowanceDay
        let isLastDay = day.number == day.total
        let locale = DisplayLanguage.locale
        let number = day.number.formatted(.number.locale(locale))
        let total = day.total.formatted(.number.locale(locale))
        dayLabel = String(displayLocalized: "Day \(number) of \(total)", bundle: .module)
        dayEnd = Self.timeUntilEnd(day.timeUntilEnd, unitsStyle: .abbreviated)
        spokenDayEnd = Self.timeUntilEnd(day.timeUntilEnd, unitsStyle: .full)

        let evenPacePercentage = pace.elapsedFraction * 100
        let scaleEnd = max(pace.usedPercentage, evenPacePercentage, day.targetPercentage)
        let used = Comparison(
            .used,
            percentage: pace.usedPercentage,
            scaleEnd: scaleEnd,
            fractionLength: pace.usedPercentageFractionLength
        )
        let evenPace = Comparison(.evenPace, percentage: evenPacePercentage, scaleEnd: scaleEnd)
        let target = Comparison(.dayEnd, percentage: day.targetPercentage, scaleEnd: scaleEnd)
        comparisons = [used, evenPace, target]

        let gap = Self.gap(day.gapPercentage)
        let spokenGap: String?
        switch pace.allowance {
        case let .perDay(percentage):
            headline = gap.headline
            spokenGap = gap.sentence
            resetSummary = Self.dailyResetSummary(percentage, pace: pace)
        case let .untilReset(percentage):
            let remainingBudget = AllowanceFormatting.untilReset(
                percentage,
                fractionLength: pace.usedPercentageFractionLength
            )
            if isLastDay {
                headline = Headline(title: remainingBudget)
                spokenGap = nil
                resetSummary = nil
            } else {
                headline = gap.headline
                spokenGap = gap.sentence
                resetSummary = ResetSummary(title: remainingBudget)
            }
        }

        let dayTiming = isLastDay ? [dayLabel] : [dayLabel, spokenDayEnd]
        let evenPaceValue = evenPace.value
        let targetValue = target.value
        rowAccessibilitySentences = dayTiming + [
            String(displayLocalized: "Even pace now: \(evenPaceValue)", bundle: .module),
            String(displayLocalized: "Target by day’s end: \(targetValue)", bundle: .module),
            spokenGap,
        ].compactMap(\.self)
    }

    private static func dailyResetSummary(_ percentage: Double, pace: BudgetPace) -> ResetSummary {
        let rate = QuotaFormatting.percentage(percentage, fractionLength: 1)
        let remaining = QuotaFormatting.percentage(
            pace.remainingPercentage,
            fractionLength: pace.usedPercentageFractionLength
        )
        func explanation(unitsStyle: DateComponentsFormatter.UnitsStyle) -> String {
            let duration = CoarseDurationFormatting.string(from: pace.remainingTime, unitsStyle: unitsStyle)
            return String(displayLocalized: "\(remaining) left to spread over \(duration)", bundle: .module)
        }
        return ResetSummary(
            title: String(displayLocalized: "About \(rate) per day", bundle: .module),
            explanation: explanation(unitsStyle: .abbreviated),
            spokenExplanation: explanation(unitsStyle: .full)
        )
    }

    private static func timeUntilEnd(
        _ interval: TimeInterval,
        unitsStyle: DateComponentsFormatter.UnitsStyle
    ) -> String {
        guard interval >= 60 else {
            return CoarseDurationFormatting.lessThanAMinuteLeft
        }
        let duration = CoarseDurationFormatting.hoursAndMinutes(from: interval, unitsStyle: unitsStyle)
        return String(displayLocalized: "Ends in \(duration)", bundle: .module)
    }

    private static func gap(_ percentage: Double) -> (headline: Headline, sentence: String) {
        let amount = QuotaFormatting.percentage(abs(percentage), fractionLength: 1)
        guard amount != QuotaFormatting.percentage(0, fractionLength: 1) else {
            let atTarget = String(displayLocalized: "At target", bundle: .module)
            return (Headline(title: atTarget), atTarget)
        }
        if percentage > 0 {
            return (
                Headline(
                    title: amount,
                    caption: String(displayLocalized: "More to reach this day’s target", bundle: .module)
                ),
                String(displayLocalized: "Remaining to target: \(amount)", bundle: .module)
            )
        }
        return (
            Headline(title: String(displayLocalized: "\(amount) over this day’s target", bundle: .module)),
            String(displayLocalized: "Over target by \(amount)", bundle: .module)
        )
    }
}
