import Foundation

enum Importer {
  private struct Source: Decodable {
    let key: String
    let kind: String
    let title: String
    let date: String?
    let minutes: Int?
    let zone: String?
    let category: String?
    let notes: String?
    let link: String?
    let parent: String?
    let fields: [String: String]?
  }

  // Imported keys must never collide with internal IDs such as the quick note.
  private static func id(_ key: String) -> UUID {
    .stable(
      "plan/"
        + key.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping)
  }

  static func read(_ url: URL) throws -> [Entry] {
    let file = try FileHandle(forReadingFrom: url)
    defer { try? file.close() }
    let limit = 8 * 1024 * 1024
    let data = try file.read(upToCount: limit + 1) ?? Data()
    guard data.count <= limit else { throw Problem("JSON dosyası en fazla 8 MB olabilir.") }
    return try decode(data)
  }

  static func decode(_ data: Data) throws -> [Entry] {
    let source: [Source]
    do {
      source = try JSONDecoder().decode([Source].self, from: data)
    } catch {
      throw Problem("JSON biçimini kontrol edin. Her kayıtta key, kind ve title metinleri gerekli.")
    }
    guard !source.isEmpty else { throw Problem("Dosyada kayıt yok.") }
    guard source.count <= 2000 else {
      throw Problem("Planı her biri en fazla 2.000 kayıt içerecek dosyalara ayırın.")
    }

    let stamp = DateFormatter()
    stamp.locale = Locale(identifier: "en_US_POSIX")
    stamp.dateFormat = "yyyy-MM-dd'T'HH:mm:ssXXXXX"
    stamp.isLenient = false
    var keys = Set<UUID>()
    let rows = try source.enumerated().map { index, record -> Entry in
      let prefix = "\(index + 1). kayıt • "
      let key = record.key.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !key.isEmpty, key.utf8.count <= 256 else {
        throw Problem(prefix + "Kısa, boş olmayan bir key girin.")
      }
      let uid = id(key)
      guard keys.insert(uid).inserted else { throw Problem(prefix + "Bu key dosyada yineleniyor.") }
      guard let kind = Kind(rawValue: record.kind), !kind.finance, kind != .focus else {
        throw Problem(prefix + "Bu kayıt türü plan içe aktarımında desteklenmiyor.")
      }
      var date: Date?
      if let raw = record.date {
        guard
          raw.range(
            of:
              #"\A[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(Z|[+-][0-9]{2}:[0-9]{2})\z"#,
            options: .regularExpression) != nil, let parsed = stamp.date(from: raw)
        else { throw Problem(prefix + "Tarih, saat veya UTC farkı geçersiz.") }
        date = parsed
      }
      let minutes = record.minutes ?? 0
      let deadlineOnly = kind == .program || kind == .project
      guard (0...5_256_000).contains(minutes), minutes == 0 || (date != nil && !deadlineOnly) else {
        throw Problem(prefix + "Süre için geçerli bir başlangıç tarihi ve dakika sayısı gerekli.")
      }
      let link = record.link ?? ""
      if !link.isEmpty {
        guard let url = URL(string: link), ["http", "https"].contains(url.scheme?.lowercased()),
          url.host?.isEmpty == false, url.user == nil, url.password == nil
        else { throw Problem(prefix + "Bağlantı geçerli bir HTTP veya HTTPS adresi olmalı.") }
      }
      // Keep internal fields such as recurrence, sync and revision state private to the app.
      let fields = record.fields ?? [:]
      let allowed: Set<String> = [
        "meaning", "example", "question", "wordGoal", "timeGoal", "score", "correct", "wrong",
        "blank", "total", "objective", "place",
      ]
      guard Set(fields.keys).isSubset(of: allowed) else {
        throw Problem(prefix + "Desteklenmeyen ek alan var.")
      }
      var e = Entry(
        id: uid, kind: kind, title: record.title, source: "JSON",
        parent: record.parent.map(id), category: record.category ?? "", notes: record.notes ?? "",
        link: link, start: deadlineOnly ? nil : date, deadline: deadlineOnly ? date : nil,
        zone: record.zone ?? "", allDay: kind == .vacation, fields: fields)
      if let date, minutes > 0 { e.end = date.addingTimeInterval(Double(minutes) * 60) }
      return e
    }
    try Integrity.check(Snapshot(), rows, [])
    return rows
  }

  static func new(_ rows: [Entry], _ s: Snapshot) -> [Entry] {
    // Skip entire branches whose parent was trashed or permanently erased.
    var available = Set<UUID>()
    var children = [UUID: [UUID]]()
    var pending = [UUID]()
    for e in rows {
      guard !s.erased.contains(e.id), s.rows[e.id] == nil else { continue }
      if let parent = e.parent {
        if let saved = s.rows[parent] {
          if saved.deleted == nil { pending.append(e.id) }
        } else {
          children[parent, default: []].append(e.id)
        }
      } else {
        pending.append(e.id)
      }
    }
    while let uid = pending.popLast() {
      if available.insert(uid).inserted { pending.append(contentsOf: children[uid] ?? []) }
    }
    return rows.filter { available.contains($0.id) }
  }

  static func warnings(for rows: [Entry], schedule: [Entry], planner: Planner) -> [UUID: String] {
    let scheduled = rows.filter { $0.kind.scheduled }
    var days = [Date: [Entry]]()
    for entry in scheduled {
      if let start = entry.start { days[planner.c.day(start), default: []].append(entry) }
    }
    var result = [UUID: String]()
    for (day, entries) in days {
      let candidates = Schedule.expand(schedule + scheduled, day, planner.c.day(day, 1))
      for entry in entries {
        let issues = planner.conflicts(entry, candidates)
        if !issues.isEmpty { result[entry.id] = issues.prefix(3).joined(separator: ", ") }
      }
    }
    return result
  }
}
