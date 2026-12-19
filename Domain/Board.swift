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
    let locale = Locale(identifier: "tr_TR")
    let lines = input.split(whereSeparator: \.isNewline).map {
      $0.trimmingCharacters(in: .whitespaces)
    }.filter { !$0.isEmpty }
    guard (1...40).contains(lines.count) else { throw Problem("1–40 satır yaz.") }
    return try lines.enumerated().map { index, line in
      var words = line.split(whereSeparator: \.isWhitespace).map(String.init)
      var date = c.day(day)
      var time: Int?
      var duration = 0
      var priority = 3
      var category = ""
      var kind = Kind.task
      var inbox = false
      var dated = false
      func error(_ text: String) -> Problem { Problem("Satır " + String(index + 1) + " · " + text) }
      while let first = words.first {
        let token = first.lowercased(with: locale)
        if token == "!" {
          priority = 5
        } else if token == "bugün" || token == "yarın" || token == "öbürgün" {
          date = c.day(.now, token == "bugün" ? 0 : token == "yarın" ? 1 : 2)
          dated = true
        } else if token == "not:" {
          kind = .note
        } else if token == "etkinlik:" {
          kind = .event
        } else if token == "gelen:" {
          inbox = true
        } else if token.hasPrefix("#") && token.count > 1 {
          category = String(first.dropFirst())
        } else if token.hasSuffix("dk"), let minutes = Int(token.dropLast(2)) {
          guard (1...1440).contains(minutes) else { throw error("Süre 1–1440 dk olmalı.") }
          duration = minutes
        } else if token.first?.isNumber == true && token.contains(":") {
          let clock = token.split(separator: ":", omittingEmptySubsequences: false)
          guard time == nil, clock.count == 2, let h = Int(clock[0]), let m = Int(clock[1]),
            (0...23).contains(h), (0...59).contains(m)
          else { throw error("Saati 09:30 biçiminde yaz.") }
          time = h * 60 + m
        } else {
          break
        }
        words.removeFirst()
      }
      guard !words.isEmpty else { throw error("Başlık eksik.") }
      if inbox && (dated || time != nil || kind != .task) {
        throw error("Gelen kutusuna tarihsiz görev ekleyebilirsin.")
      }
      if let time {
        date = c.at(date, time)
        guard c.component(.hour, from: date) == time / 60,
          c.component(.minute, from: date) == time % 60
        else { throw error("Bu saat seçilen tarihte kullanılamıyor.") }
      }
      var row = Entry(
        kind: kind, title: words.joined(separator: " "), category: category,
        start: inbox ? nil : date, allDay: !inbox && time == nil, priority: priority,
        estimate: duration)
      if time != nil && duration > 0 { row.end = date.addingTimeInterval(Double(duration) * 60) }
      return row
    }
  }
  static func samePlan(_ a: Entry, _ b: Entry) -> Bool {
    a.kind == b.kind && a.title.localizedCaseInsensitiveCompare(b.title) == .orderedSame
      && a.allDay == b.allDay && a.start == b.start && a.category == b.category && b.deleted == nil
      && b.status != .cancelled
  }
  static func keyDates(_ rows: [Entry], from start: Date) -> [Entry] {
    let c = Calendar.book
    let anchor = c.day(start)
    let source = rows.filter {
      $0.open && $0.deleted == nil && !$0.kind.finance && !$0.isBoardRecord
        && ([.important, .exam, .program, .vacation, .assignment, .project, .milestone, .event]
          .contains($0.kind) || $0.deadline != nil)
    }
    let recurring = Schedule.expand(source.filter { $0.rule != nil }, anchor, c.day(anchor, 366))
    return (source.filter { $0.rule == nil } + recurring).filter {
      ($0.keyDate ?? .distantPast) >= anchor
    }
    .sorted { ($0.keyDate ?? .distantFuture, $0.title) < ($1.keyDate ?? .distantFuture, $1.title) }
  }
}
extension Entry {
  var keyDate: Date? { deadline ?? date }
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

struct MailSelection: Identifiable {
  let key: String
  let subject: String
  let sender: String
  var id: UUID { .stable("mail." + key) }
  init?(key: String, subject: String, sender: String) {
    let value = key.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(
      in: CharacterSet(charactersIn: "<>"))
    guard !value.isEmpty, value.count <= 998,
      value.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
      value.rangeOfCharacter(from: .controlCharacters) == nil
    else { return nil }
    self.key = value
    self.subject =
      subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Konusuz ileti" : subject
    self.sender = sender
  }
  var task: Entry {
    var x = Entry(
      kind: .task, title: subject, source: "apple-mail", category: "E-posta", notes: sender)
    x["mailID"] = id.uuidString
    if let code = ("<" + key + ">").addingPercentEncoding(withAllowedCharacters: .alphanumerics) {
      x.link = "message://" + code
    }
    return x
  }
  static func fresh(_ input: [MailSelection], in rows: [Entry]) -> [MailSelection] {
    var known = Set(rows.compactMap { $0.fields["mailID"] })
    return input.filter { known.insert($0.id.uuidString).inserted }
  }
}
