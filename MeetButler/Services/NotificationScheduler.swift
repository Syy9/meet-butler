import Foundation

// MARK: - NotificationScheduler
// イベントリストをもとに「N分前アラート」のタイマーをスケジュールする。

final class NotificationScheduler {

    static let shared = NotificationScheduler()
    private init() {}

    private var timers: [Timer] = []

    // MARK: - Public

    func reschedule(events: [CalendarEvent]) {
        cancelAll()
        let now              = Date()
        let minutesBefore    = SettingsStore.shared.preMeetingMinutes
        let preAlertGap      = Double(minutesBefore) * 60

        for event in events {
            guard event.endTime > now else { continue }

            schedule(at: event.startTime.addingTimeInterval(-preAlertGap), after: now) {
                PreMeetingAlertWindow.show(
                    event: event,
                    minutesBefore: minutesBefore
                )
            }
        }
    }

    func cancelAll() {
        timers.forEach { $0.invalidate() }
        timers.removeAll()
    }

    // MARK: - Private

    private func schedule(at date: Date, after now: Date, block: @escaping () -> Void) {
        let interval = date.timeIntervalSince(now)
        guard interval > 0 else { return }
        let t = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { _ in
            DispatchQueue.main.async { block() }
        }
        timers.append(t)
    }
}
