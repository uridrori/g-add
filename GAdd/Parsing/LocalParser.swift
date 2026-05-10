import Foundation

enum LocalParseError: Error {
    case noDateFound
    case recurrenceLikely
    case emptyTitle
}

struct LocalParser {
    func parse(_ raw: String, now: Date = Date()) throws -> ParsedEvent {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LocalParseError.emptyTitle }

        if hasRecurrenceHint(trimmed) {
            throw LocalParseError.recurrenceLikely
        }

        var working = trimmed

        let durationResult = extractDuration(in: working)
        if let r = durationResult {
            working = working.replacingCharacters(in: r.range, with: "")
        }

        let detector = try NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue)
        let nsRange = NSRange(working.startIndex..<working.endIndex, in: working)
        let matches = detector.matches(in: working, options: [], range: nsRange)
        guard let dateMatch = matches.first, let mDate = dateMatch.date else {
            throw LocalParseError.noDateFound
        }

        var start = mDate
        var end: Date
        var allDay = false

        if dateMatch.duration > 0 {
            end = start.addingTimeInterval(dateMatch.duration)
        } else if let dur = durationResult?.minutes {
            end = start.addingTimeInterval(TimeInterval(dur * 60))
        } else if startLooksAllDay(in: working, around: dateMatch.range) {
            allDay = true
            let cal = Calendar.current
            start = cal.startOfDay(for: mDate)
            end = cal.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86400)
        } else {
            end = start.addingTimeInterval(60 * 60)
        }

        if let detRange = Range(dateMatch.range, in: working) {
            working.removeSubrange(detRange)
        }

        let title = cleanTitle(working)
        guard !title.isEmpty else { throw LocalParseError.emptyTitle }

        return ParsedEvent(title: title, start: start, end: end, allDay: allDay, rrule: nil)
    }

    private func hasRecurrenceHint(_ s: String) -> Bool {
        let patterns = [
            #"\bevery\s+\w+"#,
            #"\b(daily|weekly|monthly|yearly|biweekly)\b"#,
            #"\bevery\s+other\b"#,
            #"\beach\s+(day|week|month|year|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b"#
        ]
        return patterns.contains { s.range(of: $0, options: [.regularExpression, .caseInsensitive]) != nil }
    }

    private struct DurationMatch {
        let range: Range<String.Index>
        let minutes: Int
    }

    private func extractDuration(in s: String) -> DurationMatch? {
        let pattern = #"(?i)\b(?:for|lasting)\s+(\d+(?:\.\d+)?)\s*(min(?:ute)?s?|m(?!\w)|h(?:r|rs|ours?)?|hour|hours)\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let nsRange = NSRange(s.startIndex..<s.endIndex, in: s)
        guard let m = regex.firstMatch(in: s, options: [], range: nsRange),
              m.numberOfRanges >= 3,
              let numR = Range(m.range(at: 1), in: s),
              let unitR = Range(m.range(at: 2), in: s),
              let fullR = Range(m.range, in: s),
              let n = Double(s[numR])
        else { return nil }
        let unit = s[unitR].lowercased()
        let minutes: Int
        if unit.hasPrefix("h") {
            minutes = Int(n * 60)
        } else {
            minutes = Int(n)
        }
        return DurationMatch(range: fullR, minutes: minutes)
    }

    private func startLooksAllDay(in s: String, around dateRange: NSRange) -> Bool {
        guard let r = Range(dateRange, in: s) else { return false }
        let snippet = String(s[r]).lowercased()
        if snippet.contains(":") { return false }
        let timeWords = ["am", "pm", "noon", "midnight"]
        return !timeWords.contains { snippet.contains($0) }
    }

    private func cleanTitle(_ s: String) -> String {
        var t = s
        t = t.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
        t = t.trimmingCharacters(in: .whitespacesAndNewlines)
        let leadingFillers = ["to ", "- ", "— ", ": ", "@ ", "at ", "on ", "for "]
        var changed = true
        while changed {
            changed = false
            for f in leadingFillers where t.lowercased().hasPrefix(f) {
                t = String(t.dropFirst(f.count)).trimmingCharacters(in: .whitespacesAndNewlines)
                changed = true
            }
        }
        let trailingFillers = [" at", " on", " for", " -", " —", " :"]
        changed = true
        while changed {
            changed = false
            for f in trailingFillers where t.lowercased().hasSuffix(f) {
                t = String(t.dropLast(f.count)).trimmingCharacters(in: .whitespacesAndNewlines)
                changed = true
            }
        }
        return t
    }
}
