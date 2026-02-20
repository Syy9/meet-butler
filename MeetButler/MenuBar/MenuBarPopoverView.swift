import SwiftUI
import AppKit
import Combine

// MARK: - Root View

struct MenuBarPopoverView: View {

    @ObservedObject private var auth       = AuthService.shared
    @ObservedObject private var eventStore = EventStore.shared

    // 30秒ごとに現在時刻を更新して進行中判定を反映する
    @State private var now = Date()
    @State private var showRefreshed = false
    @State private var isManualRefreshing = false
    private let ticker = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
            Divider()
            footer
            if showRefreshed {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text("カレンダーを更新しました")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(Color.green.opacity(0.08))
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(width: 320)
        .animation(.easeInOut(duration: 0.25), value: showRefreshed)
        .onReceive(ticker) { now = $0 }
    }

    // MARK: - Sections

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("今日の予定").font(.headline)
                Text(todayLabel).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if auth.isAuthenticated {
                Button {
                    isManualRefreshing = true
                    EventStore.shared.fetchEvents()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .foregroundStyle(eventStore.isLoading ? Color.secondary.opacity(0.3) : Color.secondary)
                }
                .buttonStyle(.plain)
                .disabled(eventStore.isLoading)
                .help("カレンダーを更新")
                .onChange(of: eventStore.isLoading) { isLoading in
                    // 手動更新のロード完了時だけトーストを表示
                    guard !isLoading, isManualRefreshing else { return }
                    isManualRefreshing = false
                    showRefreshed = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        showRefreshed = false
                    }
                }
            }
            Button {
                // ポップオーバーを閉じてから設定を開く
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    NotificationCenter.default.post(name: .openSettings, object: nil)
                }
            } label: {
                Image(systemName: "gear").foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("設定")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    @ViewBuilder
    private var content: some View {
        if !auth.isAuthenticated {
            signInView
        } else if eventStore.isLoading && eventStore.events.isEmpty {
            ProgressView().padding(.vertical, 40).frame(maxWidth: .infinity)
        } else if let error = eventStore.fetchError, eventStore.events.isEmpty {
            errorView(message: error.localizedDescription)
        } else if eventStore.events.isEmpty {
            emptyView
        } else {
            eventList
        }
    }

    private var signInView: some View {
        VStack(spacing: 12) {
            Image(systemName: "person.crop.circle.badge.exclamationmark")
                .font(.system(size: 36)).foregroundStyle(.secondary)
            Text("Googleアカウントでサインインして\nカレンダーを連携してください")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Googleでサインイン") { AuthService.shared.startAuthFlow() }
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32).padding(.horizontal, 16)
    }

    private var emptyView: some View {
        VStack(spacing: 8) {
            Image(systemName: "calendar.badge.checkmark")
                .font(.system(size: 32)).foregroundStyle(.secondary)
            Text("今日の予定はありません")
                .font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    private func errorView(message: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 32)).foregroundStyle(.orange)
            Text("カレンダーの取得に失敗しました")
                .font(.subheadline).foregroundStyle(.primary)
            Text(message)
                .font(.caption).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("再試行") { EventStore.shared.fetchEvents() }
                .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .padding(.horizontal, 16)
    }

    private var eventList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(eventStore.events) { event in
                    EventRowView(event: event, now: now)
                    if event.id != eventStore.events.last?.id {
                        Divider().padding(.leading, 52)
                    }
                }
            }
        }
        .frame(maxHeight: 380)
    }

    private var footer: some View {
        HStack {
            Text("MeetButler").font(.caption2).foregroundStyle(.tertiary)
            Spacer()
            Button("終了") { NSApplication.shared.terminate(nil) }
                .font(.caption).buttonStyle(.plain).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
    }

    private static let todayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ja_JP")
        f.dateFormat = "M月d日(E)"
        return f
    }()

    private var todayLabel: String {
        Self.todayFormatter.string(from: Date())
    }
}

// MARK: - Event Row

struct EventRowView: View {

    let event: CalendarEvent
    let now: Date

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; return f
    }()

    private var status: CalendarEvent.Status { event.status(at: now) }

    var body: some View {
        HStack(spacing: 0) {
            // 進行中インジケーター
            Rectangle()
                .fill(status == .inProgress ? Color.accentColor : Color.clear)
                .frame(width: 3)

            HStack(spacing: 10) {
                // 時刻列
                VStack(alignment: .trailing, spacing: 2) {
                    Text(Self.timeFormatter.string(from: event.startTime))
                        .font(.caption).fontWeight(.medium).monospacedDigit()
                        .foregroundStyle(status == .completed ? .tertiary : .secondary)
                    Text(Self.timeFormatter.string(from: event.endTime))
                        .font(.caption2).monospacedDigit().foregroundStyle(.tertiary)
                }
                .frame(width: 38, alignment: .trailing)

                // タイトル・バッジ列
                VStack(alignment: .leading, spacing: 3) {
                    Text(event.title)
                        .font(.system(size: 13, weight: status == .inProgress ? .semibold : .regular))
                        .foregroundStyle(status == .completed ? .tertiary : .primary)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        if event.attendeesCount > 1 {
                            Label("\(event.attendeesCount)", systemImage: "person.2")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        if let link = event.meetLink { MeetBadgeView(link: link) }
                    }
                }

                Spacer()

                if status == .inProgress {
                    Text("進行中")
                        .font(.caption2).fontWeight(.medium)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.15))
                        .foregroundStyle(Color.accentColor)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
        }
        .background(status == .inProgress ? Color.accentColor.opacity(0.05) : Color.clear)
        .if(event.meetLink != nil) { view in
            view
                .contentShape(Rectangle())
                .onTapGesture {
                    guard let link = event.meetLink, let url = URL(string: link) else { return }
                    NSWorkspace.shared.open(url)
                }
        }
    }
}

// MARK: - Meet Badge

private struct MeetBadgeView: View {
    let link: String

    private var isMeet: Bool { link.contains("meet.google") }
    private var isZoom: Bool { link.contains("zoom.us") }

    var body: some View {
        if isMeet || isZoom {
            Text(isMeet ? "Meet" : "Zoom")
                .font(.caption2).fontWeight(.medium)
                .padding(.horizontal, 5).padding(.vertical, 1)
                .background(isMeet ? Color.blue.opacity(0.12) : Color.blue.opacity(0.12))
                .foregroundStyle(isMeet ? Color.blue : Color.blue)
                .clipShape(RoundedRectangle(cornerRadius: 3))
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(Color.blue.opacity(0.25), lineWidth: 0.5)
                )
        }
    }
}

// MARK: - View+if

private extension View {
    /// 条件が true のときだけ transform を適用する conditional modifier。
    @ViewBuilder
    func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition { transform(self) } else { self }
    }
}
