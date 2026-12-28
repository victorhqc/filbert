import Core
import Foundation

enum CoarseDurationFormatting {
    private static let day: TimeInterval = 24 * 60 * 60

    static var lessThanAMinuteLeft: String {
        String(displayLocalized: "Less than a minute left", bundle: .module)
    }

    static func string(
        from interval: TimeInterval,
        unitsStyle: DateComponentsFormatter.UnitsStyle = .abbreviated
    ) -> String {
        // Weeks would render as a Latin "w" inside Japanese text ("2w3日").
        let units: NSCalendar.Unit = interval >= 7 * day
            ? [.day]
            : interval >= day ? [.day, .hour] : [.hour, .minute]
        return string(from: interval, units: units, unitsStyle: unitsStyle)
    }

    static func hoursAndMinutes(from interval: TimeInterval, unitsStyle: DateComponentsFormatter.UnitsStyle) -> String {
        string(from: interval, units: [.hour, .minute], unitsStyle: unitsStyle)
    }

    static func evidenceSpan(_ interval: TimeInterval) -> String {
        let hour: TimeInterval = 60 * 60
        let rounded = interval >= hour
            ? (interval / hour).rounded() * hour
            : max((interval / 60).rounded(), 1) * 60
        let formatter = displayFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.maximumUnitCount = 1
        formatter.unitsStyle = .full
        return formatter.string(from: rounded) ?? ""
    }

    private static func string(
        from interval: TimeInterval,
        units: NSCalendar.Unit,
        unitsStyle: DateComponentsFormatter.UnitsStyle
    ) -> String {
        let formatter = displayFormatter()
        formatter.allowedUnits = units
        formatter.maximumUnitCount = 2
        formatter.unitsStyle = unitsStyle
        formatter.zeroFormattingBehavior = .dropAll
        return formatter.string(from: interval) ?? ""
    }

    private static func displayFormatter() -> DateComponentsFormatter {
        let formatter = DateComponentsFormatter()
        var calendar = Calendar.current
        calendar.locale = DisplayLanguage.locale
        formatter.calendar = calendar
        return formatter
    }
}
