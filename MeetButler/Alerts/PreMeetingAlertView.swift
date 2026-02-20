import SwiftUI
import AppKit

// MARK: - PreMeetingAlertWindow

final class PreMeetingAlertWindow: NSPanel {

    static func show(event: CalendarEvent, minutesBefore: Int) {
        let w = PreMeetingAlertWindow(event: event, minutesBefore: minutesBefore)
        w.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private init(event: CalendarEvent, minutesBefore: Int) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 1),
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isMovableByWindowBackground = true
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true

        let hostingController = NSHostingController(
            rootView: PreMeetingAlertView(
                event: event,
                minutesBefore: minutesBefore,
                onDismiss: { [weak self] in self?.close() }
            )
        )
        hostingController.sizingOptions = .preferredContentSize
        contentViewController = hostingController

        if let screen = NSScreen.main {
            let x = screen.visibleFrame.maxX - 340
            let y = screen.visibleFrame.maxY - 220
            setFrameOrigin(NSPoint(x: x, y: y))
        }
    }
}

// MARK: - PreMeetingAlertView

struct PreMeetingAlertView: View {

    let event: CalendarEvent
    let minutesBefore: Int
    let onDismiss: () -> Void

    @State private var remainingSeconds: Int
    @State private var showDescription = false
    @State private var countdownTimer: Timer?

    init(event: CalendarEvent, minutesBefore: Int, onDismiss: @escaping () -> Void) {
        self.event = event
        self.minutesBefore = minutesBefore
        self.onDismiss = onDismiss
        self._remainingSeconds = State(initialValue: max(0, Int(event.startTime.timeIntervalSinceNow)))
    }

    var body: some View {
        VStack(spacing: 0) {
            headerSection
            bodySection
        }
        .frame(width: 320)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 8)
        .padding(2)
        .onAppear {
            countdownTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
                let secs = Int(event.startTime.timeIntervalSinceNow)
                if secs <= 0 { t.invalidate(); return }
                remainingSeconds = secs
            }
        }
        .onDisappear {
            countdownTimer?.invalidate()
            countdownTimer = nil
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "alarm.fill")
                    .font(.system(size: 15))
                Text("もうすぐMTGです")
                    .font(.system(size: 14, weight: .bold))
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(.white.opacity(0.75))
                }
                .buttonStyle(.plain)
            }
            .foregroundStyle(.white)

            Text(countdownText)
                .font(.system(size: 36, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 16)
        .background(Color.orange)
    }

    // MARK: - Body

    private var bodySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            // イベント情報
            VStack(alignment: .leading, spacing: 4) {
                Text(event.title)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Label(timeRangeText, systemImage: "clock")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            // 説明文（展開表示）
            if let desc = event.eventDescription, !desc.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Button {
                        showDescription.toggle()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: showDescription ? "chevron.down" : "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                            Text("説明")
                                .font(.system(size: 12))
                        }
                        .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)

                    if showDescription {
                        Text(desc)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.secondary.opacity(0.07))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            }

            // アクションボタン
            HStack(spacing: 8) {
                if let link = event.meetLink, let url = URL(string: link) {
                    Button {
                        NSWorkspace.shared.open(url)
                        onDismiss()
                    } label: {
                        Label(meetLabel(link), systemImage: "video.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color.orange)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }

                Button(action: snooze) {
                    Text("スヌーズ")
                        .font(.system(size: 13))
                        .frame(maxWidth: event.meetLink != nil ? nil : .infinity)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 16)
                        .background(Color(NSColor.controlBackgroundColor))
                        .foregroundStyle(.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.25)))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(Color(NSColor.windowBackgroundColor))
    }

    // MARK: - Helpers

    private var countdownText: String {
        let m = remainingSeconds / 60
        let s = remainingSeconds % 60
        return String(format: "%d:%02d", m, s)
    }

    private var timeRangeText: String {
        let f = DateFormatter(); f.dateFormat = "HH:mm"
        return "\(f.string(from: event.startTime)) 〜 \(f.string(from: event.endTime))"
    }

    private func meetLabel(_ link: String) -> String {
        link.contains("zoom") ? "Zoom を開く" : "Meet を開く"
    }

    private func snooze() {
        let mins = SettingsStore.shared.snoozeMinutes
        onDismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + Double(mins * 60)) {
            PreMeetingAlertWindow.show(
                event: event,
                minutesBefore: max(1, remainingSeconds / 60)
            )
        }
    }
}
