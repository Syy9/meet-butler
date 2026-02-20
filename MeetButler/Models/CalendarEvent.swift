import Foundation

struct CalendarEvent: Identifiable {
    let id: String
    let title: String
    let startTime: Date
    let endTime: Date
    let meetLink: String?
    let attendeesCount: Int
    let eventDescription: String?  // Googleカレンダーの「説明」フィールド

    enum Status { case upcoming, inProgress, completed }

    /// 呼び出しごとに Date() を生成せず now を引数で受け取ることで、
    /// 複数プロパティを参照するときのタイムズレを防ぐ
    func status(at now: Date = Date()) -> Status {
        if now >= endTime   { return .completed }
        if now >= startTime { return .inProgress }
        return .upcoming
    }
}
