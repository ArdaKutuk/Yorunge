import Foundation
import Testing

@testable import Book

@Test func boardCapture() throws {
  let day = Calendar.book.day(.now, 1)
  let rows = try Board.capture("09:30 Toplantı\n\n Kitap oku  \n23:59 Günlük", on: day)
  #expect(rows.map(\.title) == ["Toplantı", "Kitap oku", "Günlük"])
  #expect(rows[0].start == Calendar.book.at(day, 570))
  #expect(rows[1].allDay && rows[1].start == day)
  #expect(rows[2].start == Calendar.book.at(day, 1439))
  #expect(throws: Problem.self) { try Board.capture("İlk\n24:15 Hata", on: day) }
  #expect(throws: Problem.self) { try Board.capture("12:30", on: day) }
  #expect(throws: Problem.self) { try Board.capture(" ", on: day) }
}
@Test func boardStreak() throws {
  let c = Calendar.book
  let d = c.day(.now)
  let id = Board.profile.checks[0].id
  var logs = [String: Entry]()
  for n in [-4, -2, -1] {
    let date = c.day(d, n)
    var e = Board.day(date)
    e[id.uuidString] = "1"
    logs[Board.key(date)] = e
  }
  #expect(Board.streak(id, through: d, records: logs, now: d) == 2)
  #expect(Board.streak(id, through: c.day(d, -3), records: logs, now: d) == 0)
  #expect(Board.streak(UUID(), through: d, records: logs, now: d) == 0)
  #expect(Board.week(d).contains(d))
  #expect(Set(Board.week(d).map { Board.day($0).id }).count == 7)
}
@Test func boardRanking() {
  let rows = [60, 15, 30, 20].map { Entry(kind: .task, title: "T", estimate: $0) }
  let first = Entry(kind: .task, title: "Öncelik", priority: 5, estimate: 40)
  let all = rows + [first, Entry(kind: .task, title: "İptal", priority: 5, status: .cancelled)]
  #expect(Board.priorities(all, energy: 1).map(\.duration) == [40, 15, 20])
  #expect(Board.priorities(all, energy: 5).map(\.duration) == [40, 60, 30])
}
@Test func boardPersistence() async throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  let url = dir.appendingPathComponent("board.sqlite")
  let db = try Store(url: url)
  let day = Calendar.book.day(.now)
  var e = Board.day(day)
  Board.change(&e, "water", by: -1, maximum: 80)
  #expect(e.count("water") == 0)
  Board.change(&e, "water", by: 2, maximum: 80)
  e[Board.profile.checks[1].id.uuidString] = "1"
  var year = Board.annual(day)
  year["goal0"] = "Koşu"
  try await db.write([e, Board.profile, year])
  let other = try Store(url: url)
  let stored = try await other.read()
  #expect(stored.rows[e.id]?.count("water") == 2)
  #expect(stored.rows[e.id]?[Board.profile.checks[1].id.uuidString] == "1")
  #expect(stored.rows[year.id]?["goal0"] == "Koşu")
  #expect(stored.rows.values.allSatisfy { $0.isBoardRecord && !$0.kind.scheduled })
  #expect(Board.day(day).id != Board.day(Calendar.book.day(day, 1)).id)
}

@Test func annualHabitProgress() throws {
  let c = Calendar.book
  let span = try #require(c.dateInterval(of: .year, for: Date()))
  var year = Board.annual(span.start)
  let habit = Board.profile.checks[0].id.uuidString
  year["goal0"] = "Yürüyüş"
  year["habit0"] = habit
  year["days0"] = "4"
  var journal = [String: Entry]()
  for date in [c.day(span.start, -1), span.start, c.day(span.start, 1), span.end] {
    var entry = Board.day(date)
    entry[habit] = "1"
    journal[Board.key(date)] = entry
  }
  #expect(Board.progress(year, area: 0, records: journal) == 50)
  #expect(Board.activity(span.start, records: journal).map(\.count).reduce(0, +) == 2)
  year["days0"] = "1"
  #expect(Board.progress(year, area: 0, records: journal) == 100)
  year["habit0"] = ""
  year["progress0"] = "35"
  #expect(Board.progress(year, area: 0, records: journal) == 35)
}
