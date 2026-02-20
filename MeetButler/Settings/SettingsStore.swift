import Foundation
import Combine
import SwiftUI
import ServiceManagement

// UserDefaults キーの一元管理
extension UserDefaults {
    enum Key: String {
        case preMeetingMinutes, snoozeMinutes, launchAtLogin
    }
    func bool(forKey key: Key) -> Bool   { bool(forKey: key.rawValue) }
    func integer(forKey key: Key) -> Int { integer(forKey: key.rawValue) }
    func set(_ value: some Any, forKey key: Key) { set(value, forKey: key.rawValue) }
}

// MARK: - SettingsStore

final class SettingsStore: ObservableObject {

    static let shared = SettingsStore()

    private init() {
        UserDefaults.standard.register(defaults: [
            UserDefaults.Key.preMeetingMinutes.rawValue: 5,
            UserDefaults.Key.snoozeMinutes.rawValue:     2,
            UserDefaults.Key.launchAtLogin.rawValue:     false,
        ])
    }

    @AppStorage(UserDefaults.Key.preMeetingMinutes.rawValue)
    var preMeetingMinutes: Int = 5

    @AppStorage(UserDefaults.Key.snoozeMinutes.rawValue)
    var snoozeMinutes: Int = 2

    // launchAtLogin は副作用（SMAppService）があるため手動プロパティ
    var launchAtLogin: Bool {
        get { UserDefaults.standard.bool(forKey: .launchAtLogin) }
        set {
            UserDefaults.standard.set(newValue, forKey: .launchAtLogin)
            do {
                try newValue
                    ? SMAppService.mainApp.register()
                    : SMAppService.mainApp.unregister()
            } catch {
                print("LaunchAtLogin error: \(error)")
            }
            objectWillChange.send()
        }
    }
}
