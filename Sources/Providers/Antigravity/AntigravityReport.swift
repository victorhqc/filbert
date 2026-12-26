import Core
import Foundation

struct AntigravityReport: Decodable {
    private let status: String
    private let command: Command

    private struct Command: Decodable {
        let name: String
        let data: Summary
    }

    private struct Summary: Decodable {
        let groups: [Group]
    }

    private struct Group: Decodable {
        let name: String
        let buckets: [Entry]
    }

    private struct Entry: Decodable {
        let bucket: Bucket?

        init(from decoder: Decoder) throws {
            bucket = try? Bucket(from: decoder)
        }
    }

    private struct Bucket: Decodable {
        let id: String?
        let window: String?
        let remainingFraction: Double?
        let remainingAmount: Int?
        let resetTime: String?
        let disabled: Bool?
    }

    static func quota(from data: Data) throws -> ProviderQuota {
        let notice = "A new version of agy is available."
        let json: Data = if data.starts(with: notice.utf8), let newline = data.firstIndex(of: 10) {
            data.suffix(from: newline + 1)
        } else {
            data
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard let report = try? decoder.decode(Self.self, from: json),
              report.status == "SUCCESS", report.command.name == "usage"
        else { throw AntigravityError.reported(in: json) ?? .invalidReport }
        return try report.quota()
    }

    private func quota() throws -> ProviderQuota {
        var limits: [Limit] = []
        var hasActiveBucket = false
        for group in command.data.groups {
            for entry in group.buckets where entry.bucket?.disabled != true {
                hasActiveBucket = true
                guard let bucket = entry.bucket,
                      let limit = Limit(group: group.name, bucket: bucket) else { continue }
                limits.append(limit)
            }
        }
        guard !limits.isEmpty || !hasActiveBucket else { throw AntigravityError.invalidReport }

        // The menu bar uses the first percentage line, independently of the text headline.
        var seen = Set<String>()
        let ordered = limits.sorted(by: Limit.precedes).filter { seen.insert($0.id).inserted }
        let headline = ordered.first?.headline ?? DisplayText {
            String(displayLocalized: "No usage limits reported", bundle: .module)
        }
        return ProviderQuota(
            providerId: AntigravityProvider.providerId,
            providerName: AntigravityProvider.providerName,
            headline: headline,
            lines: ordered.map(\.line),
            lastUpdated: Date(),
            activityObservation: ProviderActivityObservation(metrics: ordered.map(\.metric), freshness: .fresh)
        )
    }

    private enum Value: Sendable {
        case used(Double)
        case remaining(Int)
    }

    private struct Limit: Sendable {
        let id: String
        let group: String
        let window: String
        let value: Value
        let reset: Date?

        init?(group: String, bucket: Bucket) {
            self.group = group.trimmingCharacters(in: .whitespacesAndNewlines)
            window = bucket.window?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !self.group.isEmpty, !window.isEmpty else { return nil }
            id = bucket.id.flatMap { $0.isEmpty ? nil : $0 } ?? "\(self.group):\(window)"
            if let fraction = bucket.remainingFraction {
                guard (0 ... 1).contains(fraction) else { return nil }
                value = .used((1 - fraction) * 100)
            } else if let amount = bucket.remainingAmount, amount >= 0 {
                value = .remaining(amount)
            } else {
                return nil
            }
            reset = bucket.resetTime.flatMap { raw in
                let date = (try? Date(raw, strategy: .iso8601))
                    ?? (try? Date(raw, strategy: .iso8601.time(includingFractionalSeconds: true)))
                guard let date, date.timeIntervalSince1970 > 0 else { return nil }
                return date
            }
        }

        static func precedes(_ lhs: Self, _ rhs: Self) -> Bool {
            switch (lhs.value, rhs.value) {
            case let (.used(left), .used(right)) where left != right: left > right
            case (.used, .remaining): true
            case (.remaining, .used): false
            default: lhs.id < rhs.id
            }
        }

        var fractionLength: Int {
            guard case let .used(percentage) = value, percentage > 0, percentage < 100 else { return 0 }
            return 2
        }

        var label: DisplayText {
            DisplayText {
                let period = switch window {
                case "5h": String(displayLocalized: "5-hour window", bundle: .module)
                case "weekly": String(displayLocalized: "Weekly", bundle: .module)
                default: window
                }
                return "\(group) · \(period)"
            }
        }

        var headline: DisplayText {
            DisplayText {
                let summary: String
                switch value {
                case let .used(percentage):
                    let formatted = QuotaFormatting.percentage(percentage, fractionLength: fractionLength)
                    summary = String(displayLocalized: "\(formatted) used", bundle: .module)
                case let .remaining(count):
                    let remaining = String(displayLocalized: "Remaining", bundle: .module)
                    summary = "\(remaining): \(count.formatted(.number.locale(DisplayLanguage.locale)))"
                }
                let countdown = reset.map { QuotaFormatting.countdown(to: $0) }
                return [label.resolved, summary, countdown].compactMap { $0 }.joined(separator: " · ")
            }
        }

        var line: UsageLine {
            switch value {
            case let .used(percentage):
                let duration: TimeInterval? = switch window {
                case "5h": UsageWindowDuration.fiveHours
                case "weekly": UsageWindowDuration.week
                default: nil
                }
                return UsageLine(
                    label: label, percentage: percentage, percentageFractionLength: fractionLength,
                    resetDate: reset, windowDuration: duration, id: id, limitGroup: group
                )
            case let .remaining(count):
                let detail = UsageDetail(
                    label: DisplayText { String(displayLocalized: "Remaining", bundle: .module) },
                    value: DisplayText { count.formatted(.number.locale(DisplayLanguage.locale)) }
                )
                return UsageLine(label: label, resetDate: reset, details: [detail], id: id, limitGroup: group)
            }
        }

        var metric: ProviderActivityMetric {
            switch value {
            case let .used(percentage):
                ProviderActivityMetric(id: id, kind: .usage, value: .number(Decimal(percentage)))
            case let .remaining(count):
                ProviderActivityMetric(id: id, kind: .usage, value: .number(Decimal(count)))
            }
        }
    }
}
