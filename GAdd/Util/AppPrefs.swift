import Foundation

enum AppPrefs {
    private static let defaults = UserDefaults.standard

    private enum Key {
        static let calendarID = "preferredCalendarID"
        static let useLLM = "useLLMFallback"
    }

    static var preferredCalendarID: String? {
        get { defaults.string(forKey: Key.calendarID) }
        set { defaults.set(newValue, forKey: Key.calendarID) }
    }

    static var useLLMFallback: Bool {
        get {
            if defaults.object(forKey: Key.useLLM) == nil { return true }
            return defaults.bool(forKey: Key.useLLM)
        }
        set { defaults.set(newValue, forKey: Key.useLLM) }
    }
}
