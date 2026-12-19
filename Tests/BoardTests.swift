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

@Test func richerCapture() throws {
  let c = Calendar.book
  let day = c.day(.now, 4)
  let entries = try Board.capture(
    "yarın 09:30 30dk ! #İş Sunum hazırla\nnot: Bir fikir\ngelen: E-postayı yanıtla\netkinlik: 14:00 Ders",
    on: day)
  let tomorrow = c.day(.now, 1)
  #expect(
    entries[0].priority == 5 && entries[0].title == "Sunum hazırla" && entries[0].category == "İş")
  #expect(entries[0].start == c.at(tomorrow, 570) && entries[0].end == c.at(tomorrow, 600))
  #expect(entries[1].kind == .note && entries[1].start == day)
  #expect(entries[2].date == nil && entries[2].kind == .task)
  #expect(entries[3].kind == .event && entries[3].start == c.at(day, 840))
  #expect(Board.samePlan(entries[3], entries[3]))
  #expect(throws: Problem.self) { try Board.capture("gelen: 14:00 olmaz", on: day) }
  #expect(throws: Problem.self) { try Board.capture("0dk olmaz", on: day) }
  var late = Entry(
    kind: .assignment, title: "Teslim", start: c.day(day, -2), deadline: c.day(day, 1))
  let exam = Entry(kind: .exam, title: "Sınav", start: day)
  #expect(Board.keyDates([late, exam], from: day).map(\.id) == [exam.id, late.id])
  late.status = .done
  #expect(Board.keyDates([late], from: day).isEmpty)
}

@Test func mailToInbox() throws {
  let mail = try #require(MailSelection(key: "<a+b@example.org>", subject: "Test", sender: "A"))
  let same = try #require(MailSelection(key: "a+b@example.org", subject: "Test", sender: "A"))
  #expect(MailSelection.fresh([mail, same], in: []).count == 1)
  #expect(MailSelection.fresh([same], in: [mail.task]).isEmpty)
  #expect(mail.task.date == nil && mail.task.kind == .task)
  #expect(mail.task.link.hasPrefix("message://%3C") && mail.task.link.hasSuffix("%3E"))
  #expect(MailSelection(key: "", subject: "Yok", sender: "") == nil)
}

@Test func travelAndGoals() async throws {
  let c = Calendar.book
  let date = c.day(.now, 3)
  #expect(Destination.match("İSTANBUL")?.id == 1)
  #expect(Destination.match("Göreme")?.id == 4)
  var plan = TripPlan(city: "Doha", country: "Katar", picture: 0)
  plan.stops = [
    TripStop(day: 1, name: "Müze", cost: 55.25),
    TripStop(day: 0, name: "Uçuş", cost: 300, paid: true),
  ]
  #expect(plan.ordered.first?.name == "Uçuş")
  #expect(plan.paid == 300 && plan.total == 355.25)
  #expect(throws: Problem.self) { try plan.record(nil, first: date, last: date) }
  let travel = try plan.record(nil, first: date, last: c.day(date, 2))
  #expect(travel.end == c.day(date, 3))
  var goals = Board.record("module.test", "Test")
  goals.checks = [Check(title: "Hedef", done: true)]
  var journal = Board.day(date)
  journal["emotion"] = "Sakin"
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  let db = try Store(url: dir.appendingPathComponent("travel.sqlite"))
  try await db.write([travel, goals, journal])
  let snapshot = try await db.read()
  #expect(snapshot.rows[travel.id]?.trip?.stops == plan.stops)
  #expect(snapshot.rows[goals.id]?.checks.first?.done == true)
  #expect(snapshot.rows[journal.id]?["emotion"] == "Sakin")
}

@Test func offlineTravel() throws {
  let cities = Destination.catalog
  #expect(cities.count == 52)
  #expect(Set(cities.map(\.id)).count == 52)
  for city in cities {
    #expect(city.picture < 9 && city.sights.count >= 3)
    #expect(Destination.match(city.city)?.id == city.id)
  }
  #expect(Destination.match("Barcelona")?.currency == "EUR")
  let first = Calendar.book.day(.now)
  var p = TripPlan(city: "Prag")
  p.stops = [
    TripStop(name: "Tren", type: "Tren", paid: true),
    TripStop(name: "Müze", booked: true, needsTicket: true),
    TripStop(name: "Otel", type: "Konaklama", bookingCode: "DEMO", checkOutDay: 2),
  ]
  #expect(throws: Problem.self) { try p.record(nil, first: first, last: first) }
  let saved = try p.record(nil, first: first, last: Calendar.book.day(first, 2))
  #expect(saved.trip?.stops == p.stops)
  #expect(saved.trip?.tickets.count == 2)
  #expect(saved.trip?.tickets.filter { $0.booked == true }.count == 1)
  #expect(saved.trip?.summary(first: first).contains("DEMO") == false)
}
