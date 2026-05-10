import EventKit
import Foundation

enum RRuleMapper {
    static func toEKRecurrenceRule(_ rrule: String) -> EKRecurrenceRule? {
        let cleaned = rrule.replacingOccurrences(of: "RRULE:", with: "", options: .caseInsensitive)
        var parts: [String: String] = [:]
        for token in cleaned.split(separator: ";") {
            let kv = token.split(separator: "=", maxSplits: 1)
            if kv.count == 2 {
                parts[kv[0].uppercased()] = String(kv[1])
            }
        }

        guard let freqStr = parts["FREQ"]?.uppercased() else { return nil }
        let frequency: EKRecurrenceFrequency
        switch freqStr {
        case "DAILY": frequency = .daily
        case "WEEKLY": frequency = .weekly
        case "MONTHLY": frequency = .monthly
        case "YEARLY": frequency = .yearly
        default: return nil
        }

        let interval = max(1, Int(parts["INTERVAL"] ?? "1") ?? 1)

        var daysOfWeek: [EKRecurrenceDayOfWeek]?
        if let byday = parts["BYDAY"] {
            let map: [String: EKWeekday] = [
                "SU": .sunday, "MO": .monday, "TU": .tuesday, "WE": .wednesday,
                "TH": .thursday, "FR": .friday, "SA": .saturday
            ]
            let parsed = byday.split(separator: ",").compactMap { tok -> EKRecurrenceDayOfWeek? in
                let key = String(tok).suffix(2).uppercased()
                guard let day = map[String(key)] else { return nil }
                return EKRecurrenceDayOfWeek(day)
            }
            if !parsed.isEmpty { daysOfWeek = parsed }
        }

        var end: EKRecurrenceEnd?
        if let until = parts["UNTIL"], let date = parseRRuleDate(until) {
            end = EKRecurrenceEnd(end: date)
        } else if let countStr = parts["COUNT"], let count = Int(countStr), count > 0 {
            end = EKRecurrenceEnd(occurrenceCount: count)
        }

        return EKRecurrenceRule(
            recurrenceWith: frequency,
            interval: interval,
            daysOfTheWeek: daysOfWeek,
            daysOfTheMonth: nil,
            monthsOfTheYear: nil,
            weeksOfTheYear: nil,
            daysOfTheYear: nil,
            setPositions: nil,
            end: end
        )
    }

    private static func parseRRuleDate(_ s: String) -> Date? {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(identifier: "UTC")
        for pattern in ["yyyyMMdd'T'HHmmss'Z'", "yyyyMMdd'T'HHmmss", "yyyyMMdd"] {
            fmt.dateFormat = pattern
            if let d = fmt.date(from: s) { return d }
        }
        return nil
    }
}
