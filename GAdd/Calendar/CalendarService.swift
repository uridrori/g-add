import EventKit
import SwiftUI

@MainActor
final class CalendarService: ObservableObject {
    @Published var calendars: [EKCalendar] = []
    @Published var authorized: Bool = false
    @Published var lastError: String?

    let store = EKEventStore()

    func requestAccess() async {
        do {
            let granted: Bool
            if #available(macOS 14, *) {
                granted = try await store.requestFullAccessToEvents()
            } else {
                granted = try await withCheckedThrowingContinuation { cont in
                    store.requestAccess(to: .event) { ok, err in
                        if let err = err { cont.resume(throwing: err) } else { cont.resume(returning: ok) }
                    }
                }
            }
            await MainActor.run {
                self.authorized = granted
                self.refreshCalendars()
            }
        } catch {
            await MainActor.run {
                self.authorized = false
                self.lastError = error.localizedDescription
            }
        }
    }

    func refreshCalendars() {
        let all = store.calendars(for: .event).filter { $0.allowsContentModifications }
        calendars = all.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    func calendar(forIdentifier id: String?) -> EKCalendar? {
        guard let id else { return nil }
        return store.calendar(withIdentifier: id)
    }

    func defaultPreferredCalendar() -> EKCalendar? {
        store.defaultCalendarForNewEvents
    }

    func save(_ parsed: ParsedEvent, to calendar: EKCalendar) throws {
        let event = EKEvent(eventStore: store)
        event.title = parsed.title
        event.calendar = calendar
        event.startDate = parsed.start
        event.endDate = parsed.end
        event.isAllDay = parsed.allDay
        if let rrule = parsed.rrule, let rule = RRuleMapper.toEKRecurrenceRule(rrule) {
            event.recurrenceRules = [rule]
        }
        try store.save(event, span: .thisEvent, commit: true)
    }
}
