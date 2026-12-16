import Foundation
import UserNotifications

enum Notice: String, CaseIterable {
  case morning = "Sabah"
  case task = "Görev"
  case duty = "Sorumluluk"
  case workout = "Antrenman"
  case payment = "Ödeme"
  case exam = "Sınav"
  case application = "Başvuru"
  case daily = "Gün sonu"
  case weekly = "Haftalık özet"
  var timing: String {
    switch self {
    case .morning: return "15"
    case .task: return "10"
    case .duty, .workout: return "30"
    case .payment: return "4320,1440,0"
    case .exam: return "10080,4320,1440"
    case .application: return "43200,20160,10080,1440"
    case .daily: return "22:45"
    case .weekly: return "19:00"
    }
  }
  var values: String { UserDefaults.standard.string(forKey: "offset" + rawValue) ?? timing }
  var enabled: Bool { !UserDefaults.standard.bool(forKey: "off" + rawValue) }
  var offsets: [Int] {
    values.split(separator: ",").compactMap { Int($0) }.filter { (0...525600).contains($0) }
  }
}
final class Alerts: NSObject, UNUserNotificationCenterDelegate {
  weak var book: BookModel?
  var task: Task<Void, Never>?
  @MainActor func connect(_ model: BookModel) {
    book = model
    let center = UNUserNotificationCenter.current()
    center.delegate = self
    let actions = [("snooze", "10 dk ertele"), ("done", "Tamamla"), ("edit", "Yeniden planla")].map
    { UNNotificationAction(identifier: $0.0, title: $0.1, options: [.foreground]) }
    center.setNotificationCategories([
      UNNotificationCategory(identifier: "item", actions: actions, intentIdentifiers: [])
    ])
  }
  @MainActor func refresh(_ model: BookModel) {
    task?.cancel()
    guard UserDefaults.standard.bool(forKey: "alerts") else { return }
    task = Task {
      try? await Task.sleep(for: .milliseconds(600))
      guard !Task.isCancelled else { return }
      let center = UNUserNotificationCenter.current()
      let c = Calendar.book
      let now = Date()
      let planner = model.planner
      var requests = [(Date, UNNotificationRequest)]()
      func append(_ d: Date, _ notice: Notice, _ e: Entry? = nil) {
        guard d > now, notice.enabled else { return }
        let info = UNMutableNotificationContent()
        info.title = notice.rawValue
        info.body = "Yörünge’yi açarak inceleyin."
        info.sound = .default
        if let e {
          if !e.kind.finance && UserDefaults.standard.bool(forKey: "noticeDetail") {
            info.body = e.title
          }
          info.userInfo = ["id": e.id.uuidString]
          if e.kind.scored { info.categoryIdentifier = "item" }
        }
        let id =
          "db-" + (e?.id.uuidString ?? notice.rawValue) + String(Int(d.timeIntervalSince1970))
        let trigger = UNCalendarNotificationTrigger(
          dateMatching: c.dateComponents(
            [.calendar, .timeZone, .year, .month, .day, .hour, .minute], from: d), repeats: false)
        requests.append((d, UNNotificationRequest(identifier: id, content: info, trigger: trigger)))
      }
      for i in 0..<30 {
        let d = c.day(now, i)
        append(
          c.at(d, c.isDateInWeekend(d) ? planner.weekend : planner.wake).addingTimeInterval(
            Double(Notice.morning.offsets.first ?? 15) * 60), .morning)
        for notice in [Notice.daily, .weekly]
        where notice == .daily || c.component(.weekday, from: d) == 1 {
          let t = notice.values.split(separator: ":").compactMap { Int($0) }
          if t.count == 2, (0...23).contains(t[0]), (0...59).contains(t[1]) {
            append(c.at(d, t[0] * 60 + t[1]), notice)
          }
        }
      }
      let payments = model.items.filter {
        $0.kind == .movement || $0.kind == .statement
          || $0.kind == .account && $0.deadline != nil && $0.money?.type.liability == true
      }
      let due = payments.map { payment -> Entry in
        var x = payment
        if let deadline = x.deadline, x.rule == nil {
          x.start = deadline
          x.end = nil
        }
        return x
      }
      for e in Schedule.expand(model.schedule + due, now, c.day(now, 65)) where e.open {
        let n: Notice
        switch e.kind {
        case .duty: n = .duty
        case .workout: n = .workout
        case .movement, .statement, .account: n = .payment
        case .exam: n = .exam
        case .program: n = .application
        default: n = .task
        }
        guard let d = n == .payment ? e.start : e.date else { continue }
        let offsets = Int(e["reminder"]).map { [$0] } ?? n.offsets
        for m in Set(offsets) where (0...525600).contains(m) {
          append(d.addingTimeInterval(-Double(m) * 60), n, e)
        }
      }
      let old = await center.pendingNotificationRequests()
      guard !Task.isCancelled else { return }
      center.removePendingNotificationRequests(
        withIdentifiers: old.map(\.identifier).filter { $0.hasPrefix("db-") })
      for (_, request) in requests.sorted(by: { $0.0 < $1.0 }).prefix(60) {
        if Task.isCancelled || !UserDefaults.standard.bool(forKey: "alerts") { return }
        do { try await center.add(request) } catch {
          model.message = error.localizedDescription
          break
        }
      }
    }
  }
  func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
  ) async {
    let payload = response.notification.request.content
    if response.actionIdentifier == "snooze" {
      try? await center.add(
        UNNotificationRequest(
          identifier: "later-" + response.notification.request.identifier, content: payload,
          trigger: UNTimeIntervalNotificationTrigger(timeInterval: 600, repeats: false)))
      return
    }
    await MainActor.run {
      guard let b = book, b.unlocked, let key = payload.userInfo["id"] as? String,
        let id = UUID(uuidString: key)
      else { return }
      let c = Calendar.book
      guard
        let e = b.snapshot.rows[id]
          ?? b.between(c.day(.now, -2), c.day(.now, 65)).first(where: { $0.id == id }),
        e.deleted == nil
      else { return }
      if e.kind.finance && b.protected {
        b.page = .finance
        return
      }
      if response.actionIdentifier == "done" { b.mark(e, .done) } else { b.edit = e }
    }
  }
}
