import Foundation

enum Scope: String, CaseIterable {
  case one = "Yalnız bu"
  case future = "Bu ve sonrası"
  case all = "Tüm seri"
}
enum Schedule {
  static func expand(_ rows: [Entry], _ from: Date, _ until: Date, calendar base: Calendar = .book)
    -> [Entry]
  {
    var output = [Entry]()
    for e in rows where e.deleted == nil {
      guard let start = e.date, start < until else { continue }
      let length = max(1, (e.finish ?? start).timeIntervalSince(start))
      guard let r = e.rule else {
        if start.addingTimeInterval(length) > from { output.append(e) }
        continue
      }
      var c = base
      if let tz = TimeZone(identifier: e.zone) { c.timeZone = tz }
      var n = 0
      var ordinal = 0
      let unit: Calendar.Component = [.day: .day, .week: .day, .month: .month, .year: .year][
        r.frequency]!
      let step = r.frequency == .week ? 1 : max(1, r.interval)
      let days = r.days.isEmpty ? [c.component(.weekday, from: start)] : Array(r.days)
      let firstWeek = c.dateInterval(of: .weekOfYear, for: start)!.start
      if r.count == nil {
        n = max(
          0,
          (c.dateComponents([unit], from: start, to: from.addingTimeInterval(-length)).value(
            for: unit) ?? 0) / step - 1)
      }
      while let d = c.date(byAdding: unit, value: n * step, to: start), d < until,
        d <= (r.until ?? .distantFuture), ordinal < (r.count ?? Int.max)
      {
        n += 1
        if r.frequency == .week {
          let week = (c.dateComponents([.day], from: firstWeek, to: c.day(d)).day ?? 0) / 7
          if week % max(1, r.interval) != 0 || !days.contains(c.component(.weekday, from: d)) {
            continue
          }
        }
        if [.year, .month].contains(r.frequency),
          c.component(.day, from: d) != c.component(.day, from: start)
        {
          continue
        }
        ordinal += 1
        if r.exceptions.contains(d) || d.addingTimeInterval(length) <= from { continue }
        var copy = e
        copy.id = .stable(e.id.uuidString + "@" + String(Int(d.timeIntervalSince1970)))
        copy["series"] = e.id.uuidString
        copy["occurrence"] = String(d.timeIntervalSince1970)
        copy["ordinal"] = String(ordinal)
        copy.move(d)
        output.append(copy)
      }
    }
    return output.sorted { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) }
  }
  static func change(_ draft: Entry, base: Entry, scope: Scope) -> [Entry] {
    guard let value = Double(draft["occurrence"]), let start = base.start else { return [draft] }
    let original = Date(timeIntervalSince1970: value)
    var series = base
    var item = draft
    item["series"] = ""
    item["occurrence"] = ""
    item["origin"] = base.id.uuidString
    switch scope {
    case .one:
      series.rule?.exceptions.insert(original)
      item.revision = 0
      item.rule = nil
      return [series, item]
    case .future where original > start:
      series.rule?.until = original.addingTimeInterval(-1)
      if let count = item.rule?.count {
        let index = Int(item["ordinal"]) ?? 1
        item.rule?.count = max(1, count - index + 1)
      }
      item.revision = 0
      return [series, item]
    default:
      item.id = base.id
      if let date = draft.start {
        item.move(start.addingTimeInterval(date.timeIntervalSince(original)))
      }
      return [item]
    }
  }
  static func overlap(_ a: Entry, _ b: Entry, gap: Int = 0) -> Bool {
    guard let start = a.date, let end = a.finish, let other = b.date, let finish = b.finish else {
      return false
    }
    let buffer = Double(gap) * 60
    return a.id != b.id && start < finish.addingTimeInterval(buffer)
      && end.addingTimeInterval(buffer) > other
  }
}
struct Planner {
  var c = Calendar.book
  var wake = 480, weekend = 540, bed = 1380, gap = 15
  var weekdayMax = 120, weekendMax = 120, preferred = 1080
  var afterWorkOnly = false
  func conflicts(_ e: Entry, _ rows: [Entry], catchUp: Bool = false) -> [String] {
    guard let s = e.start, let end = e.finish, !e.allDay, e.kind != .vacation else { return [] }
    let today = rows.filter {
      $0.id != e.id && $0.status != .cancelled && $0.status != .skipped
        && ($0.finish ?? .distantPast) > c.day(s) && ($0.date ?? .distantFuture) < c.day(s, 1)
    }
    var reasons = today.filter {
      Schedule.overlap(e, $0, gap: e.study && $0.study ? max(15, gap) : 0)
    }.map(\.title)
    if e.study {
      let rest = c.isDateInWeekend(s)
      if s < c.at(s, rest ? weekend : wake) || end > c.at(s, bed) {
        reasons.append("Uyku saatleri")
      }
      if afterWorkOnly && today.contains(where: { $0.category == "İş" && ($0.finish ?? s) > s }) {
        reasons.append("İş öncesi çalışma")
      }
      let limit = rest ? weekendMax : weekdayMax
      if !catchUp
        && today.filter({ $0.study && $0.category == e.category }).reduce(
          e.duration, { $0 + $1.duration }) > limit
      {
        reasons.append("Günlük çalışma sınırı")
      }
    }
    if let deadline = e.deadline, end > deadline { reasons.append("Son tarih") }
    return reasons
  }
  func options(_ e: Entry, _ rows: [Entry], from: Date, days: Int = 14, catchUp: Bool = false)
    -> [Date]
  {
    var result = [(Date, Int)]()
    for n in 0..<days {
      let day = c.day(from, n)
      let today = rows.filter {
        ($0.finish ?? .distantPast) > day && ($0.date ?? .distantFuture) < c.day(day, 1)
      }
      let load = today.reduce(0) { $0 + $1.duration }
      for m in stride(
        from: c.isDateInWeekend(day) ? weekend : wake, through: bed - e.duration, by: 15)
      {
        let d = c.at(day, m)
        if d < from { continue }
        var x = e
        x.start = d
        x.end = d.addingTimeInterval(Double(e.duration) * 60)
        if conflicts(x, today, catchUp: catchUp).isEmpty {
          result.append((d, n * e.priority * 60 + abs(preferred - m) + load))
        }
      }
    }
    return result.sorted { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 < $1.1 }.prefix(5).map(\.0)
  }
  func split(_ e: Entry, _ rows: [Entry], from: Date) -> [Entry] {
    guard e.duration >= 30, e.rule == nil else { return [] }
    var pieces = [Entry]()
    for minutes in [e.duration / 2, e.duration - e.duration / 2] {
      var part = e
      part.estimate = minutes
      if !pieces.isEmpty {
        part.id = UUID()
        part.revision = 0
        part.parent = e.id
        part.title += " (2)"
      }
      guard
        let slot = options(
          part, rows.filter { $0.id != e.id } + pieces, from: pieces.last?.finish ?? from
        ).first
      else { return [] }
      part.start = slot
      part.end = slot.addingTimeInterval(Double(minutes) * 60)
      pieces.append(part)
    }
    return pieces
  }
}
