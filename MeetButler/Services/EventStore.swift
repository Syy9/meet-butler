import Foundation
import Combine

// MARK: - EventStore
// カレンダーイベントのキャッシュと定期更新を管理するシングルトン。
// 5分ごとにポーリングしてGoogleカレンダーの変更を検知する。
// アラートのタイミング管理は NotificationScheduler の Timer が担う。

final class EventStore: ObservableObject {

    static let shared = EventStore()
    private init() {}

    @Published var events:    [CalendarEvent] = []
    @Published var isLoading: Bool = false
    @Published var fetchError: Error?

    private var pollingTimer: Timer?

    // MARK: - Polling

    func startPolling() {
        scheduleNextPoll()
        fetchEvents()
    }

    func stopPolling() {
        pollingTimer?.invalidate()
        pollingTimer = nil
    }

    // MARK: - Fetch

    func fetchEvents() {
        guard AuthService.shared.isAuthenticated else { return }
        Task {
            await MainActor.run { isLoading = true }
            do {
                let fetched = try await GoogleCalendarService.shared.fetchTodayEvents()
                await MainActor.run {
                    events     = fetched
                    isLoading  = false
                    fetchError = nil
                    NotificationScheduler.shared.reschedule(events: fetched)
                    scheduleNextPoll()
                }
            } catch {
                await MainActor.run {
                    fetchError = error
                    isLoading  = false
                }
            }
        }
    }

    // MARK: - Private

    private func scheduleNextPoll() {
        pollingTimer?.invalidate()
        pollingTimer = Timer.scheduledTimer(withTimeInterval: 5 * 60, repeats: false) { [weak self] _ in
            self?.fetchEvents()
        }
    }
}
