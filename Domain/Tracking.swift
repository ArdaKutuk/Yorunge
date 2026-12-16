import Foundation

enum FocusClock {
  static func seconds(_ e: Entry, _ now: Date) -> Int {
    let elapsed = e.ticks.reduce(0.0) { $0 + max(0, $1.to.timeIntervalSince($1.from)) }
    return Int(elapsed + max(0, now.timeIntervalSince(e.running ?? now)))
  }
  static func pause(_ e: inout Entry, _ date: Date) {
    if let from = e.running {
      e.ticks.append(Tick(from: from, to: max(from, date)))
      e.running = nil
    }
  }
  static func total(_ items: [Entry], _ a: Date, _ b: Date, _ now: Date) -> Int {
    var intervals = [Tick]()
    var manual = 0
    for e in items where e.deleted == nil && e.status != .cancelled {
      if e.kind == .focus && e["manual"] != "1" {
        intervals += e.ticks
        if let d = e.running { intervals.append(Tick(from: d, to: now)) }
      } else if let d = e.start, d >= a, d < b {
        manual += e.actual
      }
    }
    var cursor = a
    var seconds = 0.0
    for t in intervals.sorted(by: { $0.from < $1.from }) {
      let s = max(cursor, t.from)
      let end = min(t.to, b)
      if s < end {
        seconds += end.timeIntervalSince(s)
        cursor = end
      }
    }
    return manual + Int(seconds / 60)
  }
}
struct Metrics {
  let tasks: [Entry]
  let planned: Int, actual: Int
  let now: Date
  init(_ rows: [Entry], _ a: Date, _ b: Date, now: Date = Date()) {
    self.now = now
    let excluded = Set(rows.filter { $0.kind == .category && $0.excluded }.map(\.title))
    let agenda = Schedule.expand(rows.filter { $0.kind.scheduled }, a, b).filter {
      $0.status != .cancelled && !$0.excluded && !excluded.contains($0.category)
    }
    let manual = rows.filter { e in
      guard e.deleted == nil, e.kind.scored, e.date == nil, e.done, !excluded.contains(e.category),
        !e.excluded
      else { return false }
      let date = Double(e["finished"]).map { Date(timeIntervalSince1970: $0) } ?? e.updated
      return date >= a && date < b && date <= now
    }
    tasks = agenda.filter { $0.kind.scored && ($0.date ?? .distantFuture) <= now } + manual
    planned = agenda.filter(\.study).reduce(0) { $0 + $1.duration }
    actual = FocusClock.total(
      rows.filter { $0.study || $0.kind == .focus && $0["study"] == "1" }, a, b, now)
  }
  func score(_ duty: Bool, _ category: String? = nil) -> Int? {
    var total = 0
    var earned = 0
    for e in tasks where (e.kind == .duty) == duty && (category == nil || e.category == category) {
      let weight = e.duration * e.priority
      total += weight
      earned += weight * (e.done ? 100 : e.progress)
    }
    return total > 0 ? earned / total : nil
  }
  static func streak(_ rows: [Entry], today: Date, target: Int, rest: Set<Int>) -> Int {
    let c = Calendar.book
    let dates = Set(rows.filter { $0.study && $0.done }.compactMap { $0.date.map { c.day($0) } })
    let vacations = rows.filter { $0.kind == .vacation }
    var n = 0
    for i in 0...3660 {
      let d = c.day(today, -i)
      if rest.contains(c.component(.weekday, from: d))
        || vacations.contains(where: {
          ($0.start ?? .distantFuture) <= d && ($0.end ?? .distantPast) > d
        })
      {
        continue
      }
      if target == 0
        ? dates.contains(d)
        : FocusClock.total(rows.filter { $0.study || $0["study"] == "1" }, d, c.day(d, 1), today)
          >= target
      {
        n += 1
      } else if i > 0 {
        break
      }
    }
    return n
  }
}
extension Study {
  static func review(_ e: Entry, correct: Bool, intervals: [Int], now: Date) -> Entry {
    var word = e
    let index = min(intervals.count, max(0, Int(e["step"]) ?? 0))
    let next = correct ? min(intervals.count, index + 1) : max(0, index - 1)
    let key = correct ? "hits" : "misses"
    word[key] = String((Int(e[key]) ?? 0) + 1)
    word["history"] += "\n" + now.short + (correct ? " ✓" : " ×")
    word["step"] = String(next)
    word["level"] = correct ? next == intervals.count ? "Usta" : "Öğreniliyor" : "Tekrar gerekli"
    word.deadline = Calendar.book.day(now, intervals.isEmpty ? 1 : intervals[max(0, next - 1)])
    return word
  }
  static func progress(_ entries: [Entry]) -> Int? {
    let eligible = entries.filter { $0.status != .cancelled }
    return eligible.isEmpty ? nil : eligible.filter(\.done).count * 100 / eligible.count
  }
  static func accuracy(_ e: Entry) -> Double? {
    let counts = ["correct", "wrong", "blank", "total"].compactMap { Int(e[$0]) }
    guard counts.count == 4, counts.allSatisfy({ (0...10_000).contains($0) }),
      counts[3] > 0, counts.prefix(3).reduce(0, +) == counts[3]
    else { return nil }
    return Double(counts[0]) * 100 / Double(counts[3])
  }

  static func weightedGrade(_ entries: [Entry]) -> Double? {
    var total = 0.0
    var weights = 0.0
    for e in entries where e.status != .cancelled {
      guard let grade = percentage(e["grade"]), let weight = percentage(e["weight"]), weight > 0
      else { continue }
      total += grade * weight
      weights += weight
    }
    return weights > 0 ? total / weights : nil
  }
}
