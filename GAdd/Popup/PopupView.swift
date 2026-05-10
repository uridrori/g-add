import SwiftUI
import EventKit

struct PopupView: View {
    @ObservedObject var model: PopupViewModel
    let onDismiss: () -> Void
    @FocusState private var inputFocused: Bool

    var body: some View {
        ZStack {
            VisualEffectBackground()
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "calendar.badge.plus")
                        .foregroundStyle(.secondary)
                    TextField("e.g. lunch with sam tomorrow 1pm for 90min", text: $model.input)
                        .textFieldStyle(.plain)
                        .font(.system(size: 16))
                        .focused($inputFocused)
                        .onSubmit { model.submit() }
                        .onChange(of: model.input) { _, _ in model.onInputChanged() }
                    if model.isWorking {
                        ProgressView().controlSize(.small)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 12)

                Divider().padding(.horizontal, 8)

                HStack(spacing: 8) {
                    previewLabel
                    Spacer()
                    calendarPicker
                }
                .padding(.horizontal, 12)

                if !model.status.isEmpty {
                    Text(model.status)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .padding(.horizontal, 12)
                }

                HStack {
                    Text("⏎ save  ·  esc cancel")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let src = model.preview?.source {
                        Text(src == .local ? "local" : "AI")
                            .font(.caption2)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 4))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
            }
        }
        .frame(width: 560, height: 160)
        .onAppear {
            DispatchQueue.main.async { inputFocused = true }
        }
        .onExitCommand { onDismiss() }
    }

    @ViewBuilder
    private var previewLabel: some View {
        if let p = model.preview {
            VStack(alignment: .leading, spacing: 2) {
                Text(p.event.title.isEmpty ? "(untitled)" : p.event.title)
                    .font(.system(size: 14, weight: .medium))
                Text(formatTimeRange(p.event))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } else if model.input.trimmingCharacters(in: .whitespaces).isEmpty {
            Text("Type an event…")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            Text(model.status.isEmpty ? "Parsing…" : "")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var calendarPicker: some View {
        Menu {
            ForEach(model.calendarOptions, id: \.calendarIdentifier) { cal in
                Button {
                    model.selectedCalendarID = cal.calendarIdentifier
                } label: {
                    HStack {
                        Circle().fill(Color(cgColor: cal.cgColor))
                            .frame(width: 8, height: 8)
                        Text(cal.title)
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                if let cal = model.currentCalendar {
                    Circle().fill(Color(cgColor: cal.cgColor))
                        .frame(width: 8, height: 8)
                    Text(cal.title)
                        .lineLimit(1)
                } else {
                    Text("Pick calendar")
                }
                Image(systemName: "chevron.down").font(.caption2)
            }
            .font(.caption)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }

    private func formatTimeRange(_ e: ParsedEvent) -> String {
        let f = DateFormatter()
        f.locale = .current
        if e.allDay {
            f.dateStyle = .medium
            f.timeStyle = .none
            let same = Calendar.current.isDate(e.start, inSameDayAs: e.end.addingTimeInterval(-1))
            if same { return "All day · \(f.string(from: e.start))" }
            return "All day · \(f.string(from: e.start)) – \(f.string(from: e.end))"
        }
        f.dateStyle = .medium
        f.timeStyle = .short
        let startStr = f.string(from: e.start)
        let timeOnly = DateFormatter()
        timeOnly.timeStyle = .short
        let endStr: String
        if Calendar.current.isDate(e.start, inSameDayAs: e.end) {
            endStr = timeOnly.string(from: e.end)
        } else {
            endStr = f.string(from: e.end)
        }
        var s = "\(startStr) – \(endStr)"
        if let rule = e.rrule { s += " · \(rule)" }
        return s
    }
}

extension PopupViewModel {
    var calendarOptions: [EKCalendar] { calendarService.calendars }
    var currentCalendar: EKCalendar? {
        calendarService.calendar(forIdentifier: selectedCalendarID)
    }
}

struct VisualEffectBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .hudWindow
        v.blendingMode = .behindWindow
        v.state = .active
        return v
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
