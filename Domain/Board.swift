import Foundation

// Use the existing review envelope so previous versions can still read the store.
// A local calendar date identifies a journal page, independent of display format.
enum Board {
  static let areas = ["Sağlık", "Öğrenme", "Kariyer", "İlişkiler", "Finans", "Keşif"]
  static func key(_ d: Date) -> String { d.label("yyyy-MM-dd") }
  static func record(_ key: String, _ title: String) -> Entry {
    var entry = Entry(id: .stable("board." + key), kind: .review, title: title)
    entry["board"] = key
    return entry
  }
  static func day(_ d: Date) -> Entry {
    record(key(d), "Günlük takip · " + d.label("d MMMM yyyy"))
  }
  static func annual(_ d: Date) -> Entry {
    record("year." + d.label("yyyy"), "Yıl planı · " + d.label("yyyy"))
  }
  static let profile: Entry = {
    var e = record("profile", "Pano tercihleri")
    e["water"] = "8"
    e["pages"] = "20"
    e["sleep"] = "16"  // half hours
    e["focus"] = "60"
    e.checks = ["Hareket et", "Kitap oku", "Ekrana ara ver", "Yarını planla"].enumerated().map {
      Check(id: .stable("board.habit.\($0.offset)"), title: $0.element)
    }
    return e
  }()
  static func week(_ d: Date) -> [Date] {
    let c = Calendar.book
    let start = c.dateInterval(of: .weekOfYear, for: d)!.start
    return (0..<7).map { c.day(start, $0) }
  }
  static func change(_ e: inout Entry, _ field: String, by delta: Int, maximum: Int) {
    e[field] = String(max(0, min(maximum, min(maximum, max(0, e.count(field))) + delta)))
  }
  static func streak(_ id: UUID, through day: Date, records: [String: Entry], now: Date = .now)
    -> Int
  {
    let c = Calendar.book
    var cursor = min(c.day(day), c.day(now))
    if c.isDate(cursor, inSameDayAs: now), records[key(cursor)]?[id.uuidString] != "1" {
      cursor = c.day(cursor, -1)
    }
    var count = 0
    while records[key(cursor)]?[id.uuidString] == "1" {
      count += 1
      cursor = c.day(cursor, -1)
    }
    return count
  }
  static func priorities(_ rows: [Entry], energy: Int) -> [Entry] {
    let eligible = rows.filter { $0.kind.scored && ($0.open || $0.done) }
    // Preserve explicit priorities. Break ties by effort when energy is recorded.
    return Array(
      eligible.sorted { a, b in
        if a.priority != b.priority { return a.priority > b.priority }
        if energy > 0 && energy != 3 && a.duration != b.duration {
          return energy < 3 ? a.duration < b.duration : a.duration > b.duration
        }
        return (a.date ?? .distantFuture) < (b.date ?? .distantFuture)
      }.prefix(3))
  }
  static func capture(_ input: String, on day: Date) throws -> [Entry] {
    let c = Calendar.book
    let lines = input.split(whereSeparator: \.isNewline).map {
      $0.trimmingCharacters(in: .whitespaces)
    }.filter { !$0.isEmpty }
    guard (1...40).contains(lines.count) else { throw Problem("1–40 satır görev yazın.") }
    return try lines.map { line in
      let parts = line.split(maxSplits: 1, whereSeparator: \.isWhitespace)
      var title = line
      var date = c.day(day)
      var allDay = true
      if let token = parts.first, token.first?.isNumber == true, token.contains(":") {
        let clock = token.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2, clock.count == 2, let h = Int(clock[0]), let m = Int(clock[1]),
          (0...23).contains(h), (0...59).contains(m)
        else {
          throw Problem("Saat ve görev başlığını denetleyin. Örnek 09:30 Kitap oku")
        }
        date = c.at(day, h * 60 + m)
        guard c.component(.hour, from: date) == h, c.component(.minute, from: date) == m else {
          throw Problem("Bu saat seçilen tarihte kullanılamıyor.")
        }
        allDay = false
        title = String(parts[1]).trimmingCharacters(in: .whitespaces)
      }
      return Entry(kind: .task, title: title, start: date, allDay: allDay)
    }
  }
}
extension Entry {
  var isBoardRecord: Bool { kind == .review && !self["board"].isEmpty }
  func count(_ field: String) -> Int { Int(self[field]) ?? 0 }
}

extension Board {
  static func activity(_ date: Date, records: [String: Entry]) -> [(start: Date, count: Int)] {
    let c = Calendar.book
    let span = c.dateInterval(of: .year, for: date)!
    var result = [(Date, Int)]()
    var cursor = span.start
    while cursor < span.end {
      let start = cursor
      let end = min(span.end, c.dateInterval(of: .weekOfYear, for: start)!.end)
      var count = 0
      while cursor < end {
        if records[key(cursor)] != nil { count += 1 }
        cursor = c.day(cursor, 1)
      }
      result.append((start, count))
    }
    return result
  }
}

extension Board {
  static func progress(_ year: Entry, area: Int, records: [String: Entry]) -> Int {
    guard !year["goal\(area)"].isEmpty else { return 0 }
    let habit = year["habit\(area)"]
    guard !habit.isEmpty else { return year.count("progress\(area)") }
    let prefix = String(year["board"].suffix(4)) + "-"
    let total = records.values.filter { $0["board"].hasPrefix(prefix) && $0[habit] == "1" }.count
    return min(100, total * 100 / max(1, year.count("days\(area)")))
  }
}
