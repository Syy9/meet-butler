import SwiftUI

struct SettingsView: View {

    @ObservedObject private var settings = SettingsStore.shared
    @ObservedObject private var auth     = AuthService.shared

    var body: some View {
        TabView {
            generalTab.tabItem { Label("一般",       systemImage: "gearshape") }
            accountTab.tabItem { Label("アカウント", systemImage: "person.circle") }
        }
        .frame(width: 400, height: 260)
        .padding()
    }

    // MARK: - General

    private var generalTab: some View {
        Form {
            Section("アラート") {
                Stepper("MTG開始 \(settings.preMeetingMinutes) 分前に通知",
                        value: $settings.preMeetingMinutes, in: 1...30)
                Stepper("スヌーズ間隔: \(settings.snoozeMinutes) 分",
                        value: $settings.snoozeMinutes, in: 1...10)
            }
            Section("起動") {
                Toggle("ログイン時に自動起動", isOn: Binding(
                    get: { settings.launchAtLogin },
                    set: { settings.launchAtLogin = $0 }
                ))
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Account

    private var accountTab: some View {
        VStack(spacing: 20) {
            if auth.isAuthenticated {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 48)).foregroundStyle(.green)
                Text("Googleアカウントに接続済み").font(.headline)
                Button("サインアウト") {
                    auth.signOut()  // signOut() が authStateDidChange を通知 → AppDelegate が stopPolling() を担う
                }
                .buttonStyle(.bordered).tint(.red)
            } else {
                Image(systemName: "person.crop.circle.badge.exclamationmark")
                    .font(.system(size: 48)).foregroundStyle(.secondary)
                Text("Googleアカウントが未接続です").font(.headline)
                Text("カレンダーの読み取り権限のみ使用します")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Googleでサインイン") { auth.startAuthFlow() }
                    .buttonStyle(.borderedProminent)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
