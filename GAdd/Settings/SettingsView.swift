import SwiftUI
import EventKit
import KeyboardShortcuts

struct SettingsView: View {
    @EnvironmentObject var calendarService: CalendarService
    @State private var apiKey: String = KeychainHelper.getAPIKey() ?? ""
    @State private var useLLM: Bool = AppPrefs.useLLMFallback
    @State private var calendarID: String = AppPrefs.preferredCalendarID ?? ""

    var body: some View {
        Form {
            Section("Hotkey") {
                KeyboardShortcuts.Recorder("Quick add shortcut:", name: .showPopup)
            }

            Section("Calendar") {
                Picker("Default calendar", selection: $calendarID) {
                    Text("— pick a calendar —").tag("")
                    ForEach(calendarService.calendars, id: \.calendarIdentifier) { cal in
                        Text(cal.title).tag(cal.calendarIdentifier)
                    }
                }
                .onChange(of: calendarID) { _, new in
                    AppPrefs.preferredCalendarID = new.isEmpty ? nil : new
                }
                if !calendarService.authorized {
                    Text("Calendar access not granted. Open System Settings → Privacy & Security → Calendars.")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                Button("Refresh calendar list") { calendarService.refreshCalendars() }
            }

            Section("Natural language fallback") {
                Toggle("Use Claude (Haiku) when local parser is unsure", isOn: $useLLM)
                    .onChange(of: useLLM) { _, new in AppPrefs.useLLMFallback = new }
                SecureField("Anthropic API key (sk-ant-…)", text: $apiKey)
                    .onSubmit { KeychainHelper.setAPIKey(apiKey) }
                HStack {
                    Button("Save key") { KeychainHelper.setAPIKey(apiKey) }
                    Button("Clear") {
                        apiKey = ""
                        KeychainHelper.setAPIKey("")
                    }
                }
                Text("Stored in Keychain. Used only when the local parser fails.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 520, height: 460)
        .onAppear {
            calendarService.refreshCalendars()
            if calendarID.isEmpty,
               let def = calendarService.defaultPreferredCalendar()?.calendarIdentifier {
                calendarID = def
            }
        }
    }
}
