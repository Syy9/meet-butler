import SwiftUI
import AppKit

@main
struct MeetButlerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // Settings scene は使わず AppDelegate で直接ウィンドウ管理する。
        // Scene が空だとビルドエラーになるため Settings を残すが、
        // openSettingsWindow() で自前ウィンドウを使うため実際には表示されない。
        Settings { EmptyView() }
    }
}

// MARK: - AppDelegate

final class AppDelegate: NSObject, NSApplicationDelegate {

    private var menuBarController: MenuBarController?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        menuBarController = MenuBarController()

        if AuthService.shared.isAuthenticated {
            EventStore.shared.startPolling()
        }
        NotificationCenter.default.addObserver(
            forName: .authStateDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            self?.handleAuthChange()
        }
        NotificationCenter.default.addObserver(
            forName: .openSettings, object: nil, queue: .main
        ) { [weak self] _ in
            self?.openSettingsWindow()
        }
    }

    /// カスタムURLスキーム com.googleusercontent.apps.{clientID}:/?code=... を受け取る
    /// 認証成功後の startPolling() は authStateDidChange 通知経由で handleAuthChange() が担う
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first else { return }
        Task { await AuthService.shared.handleCallback(url: url) }
    }

    func openSettingsWindow() {
        if let w = settingsWindow, w.isVisible {
            w.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 360),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "MeetButler 設定"
        window.contentViewController = NSHostingController(rootView: SettingsView())
        window.center()
        window.setFrameAutosaveName("SettingsWindow")
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow = window
    }

    private func handleAuthChange() {
        if AuthService.shared.isAuthenticated {
            EventStore.shared.startPolling()
            // 認証完了をユーザーに伝えるためポップオーバーを自動表示
            menuBarController?.openPopover()
        } else {
            EventStore.shared.stopPolling()
            EventStore.shared.events = []
        }
    }
}

// MARK: - Notification.Name

extension Notification.Name {
    static let authStateDidChange = Notification.Name("com.syy9yy.MeetButler.authStateDidChange")
    static let openSettings       = Notification.Name("com.syy9yy.MeetButler.openSettings")
}
