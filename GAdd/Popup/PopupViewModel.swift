import Foundation
import EventKit
import SwiftUI

@MainActor
final class PopupViewModel: ObservableObject {
    @Published var input: String = ""
    @Published var preview: ParseResult?
    @Published var status: String = ""
    @Published var isWorking: Bool = false
    @Published var selectedCalendarID: String?

    var onSaved: (() -> Void)?

    let calendarService: CalendarService
    private let local = LocalParser()
    private let llm = LLMParser()
    private var previewTask: Task<Void, Never>?

    init(calendarService: CalendarService) {
        self.calendarService = calendarService
        self.selectedCalendarID = AppPrefs.preferredCalendarID
            ?? calendarService.defaultPreferredCalendar()?.calendarIdentifier
    }

    func reset() {
        input = ""
        preview = nil
        status = ""
        isWorking = false
        if selectedCalendarID == nil {
            selectedCalendarID = AppPrefs.preferredCalendarID
                ?? calendarService.defaultPreferredCalendar()?.calendarIdentifier
        }
    }

    func onInputChanged() {
        previewTask?.cancel()
        let raw = input
        guard !raw.trimmingCharacters(in: .whitespaces).isEmpty else {
            preview = nil
            status = ""
            return
        }

        if let local = try? local.parse(raw) {
            self.preview = ParseResult(event: local, source: .local)
            self.status = ""
            return
        }

        guard AppPrefs.useLLMFallback, KeychainHelper.getAPIKey()?.isEmpty == false else {
            preview = nil
            status = "Need more detail (date/time)…"
            return
        }

        previewTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard let self else { return }
            if Task.isCancelled || self.input != raw { return }
            await MainActor.run { self.isWorking = true }
            do {
                let parsed = try await self.llm.parse(raw)
                if Task.isCancelled || self.input != raw { return }
                await MainActor.run {
                    self.preview = ParseResult(event: parsed, source: .llm)
                    self.status = ""
                    self.isWorking = false
                }
            } catch {
                if Task.isCancelled || self.input != raw { return }
                await MainActor.run {
                    self.preview = nil
                    self.status = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                    self.isWorking = false
                }
            }
        }
    }

    func submit() {
        guard let preview else { return }
        guard let calID = selectedCalendarID,
              let cal = calendarService.calendar(forIdentifier: calID) ?? calendarService.defaultPreferredCalendar()
        else {
            status = "No calendar selected. Open Settings to pick one."
            return
        }
        do {
            try calendarService.save(preview.event, to: cal)
            onSaved?()
        } catch {
            status = "Save failed: \(error.localizedDescription)"
        }
    }
}
