import Foundation

// MARK: - GoogleCalendarService
// Google Calendar API v3 で当日のイベントを取得する。

final class GoogleCalendarService {

    static let shared = GoogleCalendarService()
    private init() {}

    private let baseURL = "https://www.googleapis.com/calendar/v3"

    // MARK: - Fetch

    func fetchTodayEvents() async throws -> [CalendarEvent] {
        let token = try await AuthService.shared.validAccessToken()

        let now = Date()
        let cal = Calendar.current
        let start = cal.startOfDay(for: now)
        let end   = cal.date(byAdding: .day, value: 1, to: start)!

        var components = URLComponents(string: "\(baseURL)/calendars/primary/events")!
        components.queryItems = [
            .init(name: "timeMin",      value: iso8601(start)),
            .init(name: "timeMax",      value: iso8601(end)),
            .init(name: "singleEvents", value: "true"),
            .init(name: "orderBy",      value: "startTime"),
            .init(name: "maxResults",   value: "50"),
        ]

        var request = URLRequest(url: components.url!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            if http.statusCode == 401 {
                // トークンが失効している → サインアウトして再ログインを促す
                await AuthService.shared.signOut()
                throw CalendarError.unauthorized
            }
            throw CalendarError.httpError(http.statusCode)
        }
        return try parseEvents(from: data)
    }

    // MARK: - Parsing

    private func parseEvents(from data: Data) throws -> [CalendarEvent] {
        guard let json  = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let items = json["items"] as? [[String: Any]]
        else { return [] }

        return items.compactMap { item in
            guard let id    = item["id"]      as? String,
                  let title = item["summary"] as? String,
                  let start = parseDateTime(item["start"]),
                  let end   = parseDateTime(item["end"])
            else { return nil }

            return CalendarEvent(
                id:               id,
                title:            title,
                startTime:        start,
                endTime:          end,
                meetLink:         extractMeetLink(from: item),
                attendeesCount:   (item["attendees"] as? [[String: Any]])?.count ?? 1,
                eventDescription: item["description"] as? String
            )
        }
    }

    private static let iso8601Formatter: ISO8601DateFormatter = ISO8601DateFormatter()
    private static let dateOnlyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = .current
        return f
    }()

    private func parseDateTime(_ value: Any?) -> Date? {
        guard let dict = value as? [String: Any] else { return nil }

        // dateTime（時刻あり）を優先し、なければ date（終日イベント）を使う
        if let str = dict["dateTime"] as? String {
            return Self.iso8601Formatter.date(from: str)
        }
        if let str = dict["date"] as? String {
            return Self.dateOnlyFormatter.date(from: str)
        }
        return nil
    }

    private func extractMeetLink(from item: [String: Any]) -> String? {
        // 1. conferenceData から正式取得
        if let entryPoints = (item["conferenceData"] as? [String: Any])?["entryPoints"] as? [[String: Any]],
           let uri = entryPoints.first(where: { $0["entryPointType"] as? String == "video" })?["uri"] as? String {
            return uri
        }

        // 2. description / location から正規表現で抽出
        let text = [item["description"], item["location"]]
            .compactMap { $0 as? String }
            .joined(separator: " ")

        let patterns = [
            "https://meet\\.google\\.com/[a-zA-Z0-9-]+",
            "https://[a-zA-Z0-9.]+\\.zoom\\.us/j/[0-9]+",
        ]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               let range = Range(match.range, in: text) {
                return String(text[range])
            }
        }
        return nil
    }

    // MARK: - Helpers

    private func iso8601(_ date: Date) -> String {
        Self.iso8601Formatter.string(from: date)
    }
}

// MARK: - Errors

enum CalendarError: LocalizedError {
    case httpError(Int)
    case unauthorized

    var errorDescription: String? {
        switch self {
        case .httpError(let code): return "カレンダーAPIエラー (HTTP \(code))"
        case .unauthorized:        return "認証が切れました。再度サインインしてください"
        }
    }
}
