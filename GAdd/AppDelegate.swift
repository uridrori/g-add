import AppKit
import SwiftUI
import KeyboardShortcuts

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let calendarService = CalendarService()
    private var statusItem: NSStatusItem?
    private var popupController: PopupController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        popupController = PopupController(calendarService: calendarService)

        KeyboardShortcuts.onKeyDown(for: .showPopup) { [weak self] in
            self?.popupController?.toggle()
        }

        Task { await calendarService.requestAccess() }
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "calendar.badge.plus", accessibilityDescription: "GAdd")
        }
        let menu = NSMenu()
        menu.addItem(withTitle: "Quick Add", action: #selector(showPopup), keyEquivalent: "n").target = self
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit GAdd", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        statusItem = item
    }

    @objc private func showPopup() {
        popupController?.toggle()
    }

    @objc private func openSettings() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        if #available(macOS 14, *) {
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        } else {
            NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
        }
        installSettingsCloseObserverIfNeeded()
    }

    private var settingsCloseObserver: NSObjectProtocol?

    private func installSettingsCloseObserverIfNeeded() {
        guard settingsCloseObserver == nil else { return }
        settingsCloseObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let win = note.object as? NSWindow else { return }
            let id = win.identifier?.rawValue.lowercased() ?? ""
            let title = win.title.lowercased()
            guard id.contains("settings") || title.contains("settings")
                    || id.contains("preferences") || title.contains("preferences")
            else { return }
            NSApp.setActivationPolicy(.accessory)
            if let self, let token = self.settingsCloseObserver {
                NotificationCenter.default.removeObserver(token)
                self.settingsCloseObserver = nil
            }
        }
    }
}
