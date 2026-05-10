import Foundation

struct ParsedEvent: Equatable {
    var title: String
    var start: Date
    var end: Date
    var allDay: Bool
    var rrule: String?

    var durationMinutes: Int {
        max(0, Int(end.timeIntervalSince(start) / 60))
    }
}

enum ParseSource: String {
    case local
    case llm
}

struct ParseResult {
    var event: ParsedEvent
    var source: ParseSource
}
