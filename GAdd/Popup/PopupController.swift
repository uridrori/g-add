import AppKit
import SwiftUI

@MainActor
final class PopupController {
    private let panel: PopupPanel
    private let calendarService: CalendarService
    private let viewModel: PopupViewModel

    init(calendarService: CalendarService) {
        self.calendarService = calendarService
        let vm = PopupViewModel(calendarService: calendarService)
        self.viewModel = vm
        let size = NSSize(width: 560, height: 160)
        let rect = NSRect(origin: .zero, size: size)
        let panel = PopupPanel(contentRect: rect)
        let host = NSHostingView(rootView: PopupView(model: vm, onDismiss: { [weak panel] in
            panel?.orderOut(nil)
        }))
        host.frame = rect
        panel.contentView = host
        self.panel = panel
        vm.onSaved = { [weak panel] in panel?.orderOut(nil) }
    }

    func toggle() {
        if panel.isVisible {
            panel.orderOut(nil)
            return
        }
        viewModel.reset()
        positionPanel()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    private func positionPanel() {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let panelSize = panel.frame.size
        let x = screenFrame.midX - panelSize.width / 2
        let y = screenFrame.midY + screenFrame.height * 0.18 - panelSize.height / 2
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}
