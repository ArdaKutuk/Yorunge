import Foundation

#if os(iOS)
  import ActivityKit
  import WidgetKit
#endif
@MainActor enum WidgetFeed {
  static func publish(_ book: BookModel) {
    #if os(iOS)
      if let group = Bundle.main.object(forInfoDictionaryKey: "WidgetGroup") as? String,
        let suite = UserDefaults(suiteName: group)
      {
        let now = Date()
        let c = Calendar.book
        let day = book.day(now)
        let tasks = day.filter { $0.kind.scored }
        let m = Metrics(book.items, c.day(now), c.day(now, 1))
        let list = day.filter { ($0.finish ?? now) > now }.prefix(4).map {
          ($0.date?.clock ?? "") + " " + $0.title
        }
        let date = book.schedule.first { $0.kind == .important && ($0.date ?? .distantPast) >= now }
        let texts = [
          list.first ?? "Sırada etkinlik yok", list.joined(separator: "\n"),
          "\(tasks.filter(\.done).count)/\(tasks.count) görev",
          date.map { $0.title + " " + ($0.date?.short ?? "") } ?? "Önemli tarih yok",
          "\(m.actual) / \(m.planned) dk",
        ]
        suite.set(
          UserDefaults.standard.bool(forKey: "appLock")
            ? Array(repeating: "Yörünge", count: 5) : texts, forKey: "summary")
        suite.set(now, forKey: "refresh")
        WidgetCenter.shared.reloadAllTimelines()
      }
      Task {
        let active = Activity<FocusAttributes>.activities
        guard let s = book.session, let start = s.running, s.estimate > 0,
          ActivityAuthorizationInfo().areActivitiesEnabled
        else {
          for a in active { await a.end(nil, dismissalPolicy: .immediate) }
          return
        }
        let end = Date().addingTimeInterval(
          Double(max(0, s.estimate * 60 - FocusClock.seconds(s, Date()))))
        let state = FocusAttributes.ContentState(
          phase: s["phase"].isEmpty ? "Odak" : s["phase"], end: end)
        let content = ActivityContent(state: state, staleDate: end)
        if let a = active.first {
          await a.update(content)
        } else if start <= Date() {
          do { _ = try Activity.request(attributes: FocusAttributes(), content: content) } catch {
            book.message = error.localizedDescription
          }
        }
      }
    #endif
  }
}
