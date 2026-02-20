import Foundation
import AppKit
import Security
import Combine
import CryptoKit

// MARK: - AuthService
// Google OAuth 2.0 + PKCE (RFC 7636) 認証。
// トークンは UserDefaults に保存する（開発用ビルドではキーチェーン確認ダイアログを回避）。

class AuthService: ObservableObject {

    static let shared = AuthService()
    private init() {
        isAuthenticated = accessToken != nil
    }

    // MARK: - Configuration
    // clientID は Secrets.xcconfig の GOOGLE_CLIENT_ID から Info.plist 経由で読み込まれます。
    // Secrets.xcconfig.template をコピーして Secrets.xcconfig を作成し、値を設定してください。
    private static let googleClientID: String = {
        guard let id = Bundle.main.object(forInfoDictionaryKey: "GoogleClientID") as? String,
              !id.isEmpty, id != "YOUR_CLIENT_ID"
        else {
            fatalError("Secrets.xcconfig に GOOGLE_CLIENT_ID が設定されていません。Secrets.xcconfig.template を参照してください。")
        }
        return id
    }()

    static var clientID:    String { "\(googleClientID).apps.googleusercontent.com" }
    static var redirectURI: String { "com.googleusercontent.apps.\(googleClientID):/" }

    private static let authURL  = "https://accounts.google.com/o/oauth2/v2/auth"
    private static let tokenURL = "https://oauth2.googleapis.com/token"
    private static let scope    = "https://www.googleapis.com/auth/calendar.readonly"

    // MARK: - State
    @Published var isAuthenticated: Bool = false
    @Published var authError: String?

    // MARK: - PKCE
    private var codeVerifier = ""

    private func makeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 64)
        SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64URLEncoded
    }

    private func makeChallenge(from verifier: String) -> String {
        Data(SHA256.hash(data: Data(verifier.utf8))).base64URLEncoded
    }

    // MARK: - Auth Flow

    func startAuthFlow() {
        codeVerifier = makeVerifier()
        var components = URLComponents(string: Self.authURL)!
        components.queryItems = [
            .init(name: "client_id",             value: Self.clientID),
            .init(name: "redirect_uri",          value: Self.redirectURI),
            .init(name: "response_type",         value: "code"),
            .init(name: "scope",                 value: Self.scope),
            .init(name: "access_type",           value: "offline"),
            .init(name: "prompt",                value: "consent"),
            .init(name: "code_challenge",        value: makeChallenge(from: codeVerifier)),
            .init(name: "code_challenge_method", value: "S256"),
        ]
        guard let url = components.url else { return }
        NSWorkspace.shared.open(url)
    }

    func handleCallback(url: URL) async {
        guard let code = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "code" })?.value
        else { return }
        await exchangeCode(code)
    }

    private func exchangeCode(_ code: String) async {
        let body: [String: String] = [
            "code":          code,
            "client_id":     Self.clientID,
            "redirect_uri":  Self.redirectURI,
            "grant_type":    "authorization_code",
            "code_verifier": codeVerifier,
        ]
        do {
            try await performTokenRequest(body: body) { [weak self] in
                await MainActor.run {
                    self?.isAuthenticated = true
                    NotificationCenter.default.post(name: .authStateDidChange, object: nil)
                }
            }
        } catch {
            await MainActor.run { authError = error.localizedDescription }
            print("exchangeCode error: \(error)")
        }
        codeVerifier = ""
    }

    // MARK: - Token Refresh

    func refreshIfNeeded() async throws {
        guard isTokenExpired else { return }
        guard let refresh = refreshToken else {
            // リフレッシュトークンがない = 再ログイン必須
            signOut()
            throw AuthError.noRefreshToken
        }
        let body: [String: String] = [
            "refresh_token": refresh,
            "client_id":     Self.clientID,
            "grant_type":    "refresh_token",
        ]
        do {
            try await performTokenRequest(body: body, onSuccess: nil)
        } catch {
            // リフレッシュ失敗（トークン失効など）= サインアウトして再ログインを促す
            print("Token refresh failed: \(error)")
            signOut()
            throw AuthError.noRefreshToken
        }
    }

    func validAccessToken() async throws -> String {
        try await refreshIfNeeded()
        guard let token = accessToken else { throw AuthError.notAuthenticated }
        return token
    }

    // MARK: - Sign Out

    func signOut() {
        UserDefaults.standard.removeObject(forKey: Keys.accessToken)
        UserDefaults.standard.removeObject(forKey: Keys.refreshToken)
        UserDefaults.standard.removeObject(forKey: Keys.tokenExpiry)
        DispatchQueue.main.async {
            self.isAuthenticated = false
            NotificationCenter.default.post(name: .authStateDidChange, object: nil)
        }
    }

    // MARK: - UserDefaults storage

    private enum Keys {
        static let accessToken  = "mb.accessToken"
        static let refreshToken = "mb.refreshToken"
        static let tokenExpiry  = "mb.tokenExpiry"
    }

    var accessToken: String? {
        get { UserDefaults.standard.string(forKey: Keys.accessToken) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.accessToken) }
    }

    private var refreshToken: String? {
        get { UserDefaults.standard.string(forKey: Keys.refreshToken) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.refreshToken) }
    }

    private var tokenExpiry: Date? {
        get {
            let t = UserDefaults.standard.double(forKey: Keys.tokenExpiry)
            return t > 0 ? Date(timeIntervalSince1970: t) : nil
        }
        set {
            UserDefaults.standard.set(newValue?.timeIntervalSince1970 ?? 0, forKey: Keys.tokenExpiry)
        }
    }

    private var isTokenExpired: Bool {
        guard let expiry = tokenExpiry else { return true }
        return Date() >= expiry.addingTimeInterval(-60)
    }

    // MARK: - Private

    private func performTokenRequest(
        body: [String: String],
        onSuccess: (() async -> Void)?
    ) async throws {
        guard let url = URL(string: Self.tokenURL) else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? $0.value)" }
            .joined(separator: "&")
            .data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: request)
        try saveTokens(from: data)
        await onSuccess?()
    }

    private func saveTokens(from data: Data) throws {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { throw AuthError.invalidResponse }

        // エラーレスポンスの検出
        if let errorCode = json["error"] as? String {
            let desc = json["error_description"] as? String ?? errorCode
            throw AuthError.tokenError(desc)
        }

        guard let accessTokenValue = json["access_token"] as? String
        else { throw AuthError.invalidResponse }

        accessToken = accessTokenValue
        if let v = json["refresh_token"] as? String       { refreshToken = v }
        if let v = json["expires_in"]    as? TimeInterval { tokenExpiry  = Date().addingTimeInterval(v) }
    }
}

// MARK: - Data extension

private extension Data {
    var base64URLEncoded: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

// MARK: - Errors

enum AuthError: LocalizedError {
    case noRefreshToken, notAuthenticated, invalidResponse
    case tokenError(String)

    var errorDescription: String? {
        switch self {
        case .noRefreshToken:       return "再ログインが必要です"
        case .notAuthenticated:     return "ログインしてください"
        case .invalidResponse:      return "認証サーバーからの応答が不正です"
        case .tokenError(let desc): return "認証エラー: \(desc)"
        }
    }
}
