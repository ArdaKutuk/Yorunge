import CryptoKit
import Foundation

enum Category {
  static let learning = "Öğrenme"
  static let language = "Dil"
  static let suggested = ["İş", "Ev", "Okul", learning, language, "Spor", "Sosyal", "Rutin"]

  static func names(_ entries: [Entry]) -> [String] {
    var seen = Set<String>()
    let custom = entries.filter { $0.kind == .category && !$0.done }.map(\.title)
    return (suggested + custom).filter { seen.insert($0).inserted }
  }
}

enum Kind: String, Codable, CaseIterable {
  case task = "Görev"
  case event = "Etkinlik"
  case duty = "Sorumluluk"
  case important = "Önemli tarih"
  case vacation = "Tatil"
  case note = "Not"
  case review = "Gün sonu"
  case category = "Kategori"
  case course = "Kurs"
  case chapter = "Bölüm"
  case lesson = "Ders içeriği"
  case resource = "Kaynak"
  case certificate = "Sertifika"
  case study = "Çalışma"
  case focus = "Odak"
  case grammar = "Dil bilgisi"
  case word = "Kelime"
  case listening = "Dinleme"
  case writing = "Yazma"
  case reading = "Okuma"
  case speaking = "Konuşma"
  case mistake = "Yanlış"
  case mock = "Deneme"
  case subject = "Ders"
  case exam = "Sınav"
  case assignment = "Ödev"
  case project = "Proje"
  case milestone = "Aşama"
  case document = "Belge"
  case program = "Başvuru"
  case requirement = "Koşul"
  case workout = "Antrenman"
  case exercise = "Egzersiz"
  case set = "Set"
  case measurement = "Ölçüm"
  case routine = "Program"
  case account = "Hesap"
  case movement = "İşlem"
  case goal = "Birikim"
  case rate = "Kur"
  case statement = "Ekstre"
  var language: Bool {
    [.grammar, .word, .listening, .writing, .reading, .speaking, .mock, .mistake].contains(self)
  }
  var finance: Bool { [.account, .movement, .goal, .rate, .statement].contains(self) }
  var scheduled: Bool {
    [
      .task, .event, .duty, .important, .vacation, .study, .grammar, .mock, .assignment, .exam,
      .milestone, .workout, .program, .project, .lesson,
    ].contains(self)
  }
  var scored: Bool {
    [.task, .duty, .study, .grammar, .mock, .assignment, .milestone, .workout, .lesson].contains(
      self)
  }
}
enum Status: String, Codable, CaseIterable {
  case planned = "Planlandı"
  case started = "Sürüyor"
  case done = "Tamamlandı"
  case delayed = "Ertelendi"
  case cancelled = "İptal"
  case skipped = "Atlandı"
}
enum Frequency: String, Codable, CaseIterable {
  case day = "Gün"
  case week = "Hafta"
  case month = "Ay"
  case year = "Yıl"
}
struct RepeatRule: Codable, Equatable {
  var frequency: Frequency = .week
  var interval = 1
  var days = Set<Int>()
  var until: Date?
  var count: Int?
  var exceptions = Set<Date>()
}
struct Tick: Codable, Equatable {
  var from: Date
  var to: Date
}
struct Check: Codable, Identifiable, Equatable {
  var id = UUID()
  var title: String
  var done = false
}
struct Entry: Identifiable, Codable, Equatable {
  var id = UUID()
  var kind: Kind
  var title: String
  var created = Date()
  var updated = Date()
  var deleted: Date?
  var source = "local"
  var revision = 0
  var parent: UUID?
  var category = ""
  var notes = ""
  var link = ""
  var start: Date?
  var end: Date?
  var deadline: Date?
  var zone = ""
  var allDay = false
  var priority = 3
  var progress = 0
  var actual = 0
  var estimate = 0
  var status: Status = .planned
  var excluded = false
  var rule: RepeatRule?
  var checks = [Check]()
  var fields = [String: String]()
  var references = [UUID]()
  var attachment: UUID?
  var ticks = [Tick]()
  var running: Date?
  var money: Money?
  subscript(_ key: String) -> String {
    get { fields[key] ?? "" }
    set { fields[key] = newValue }
  }
  var done: Bool { status == .done }
  var open: Bool { ![.cancelled, .skipped, .done].contains(status) }
  var date: Date? { kind == .program || kind == .project ? deadline : start ?? deadline }
  var finish: Date? {
    if kind == .program || kind == .project { return date?.addingTimeInterval(60) }
    return end
      ?? date?.addingTimeInterval(Double(estimate > 0 ? estimate : kind.scored ? 30 : 1) * 60)
  }
  var study: Bool {
    [.study, .grammar, .mock, .lesson, .writing, .listening, .reading, .speaking].contains(kind)
      || [Category.learning, Category.language].contains(category)
  }
  var duration: Int {
    estimate > 0
      ? estimate
      : start.flatMap { s in end.map { max(1, Int($0.timeIntervalSince(s) / 60)) } } ?? 30
  }
  func late(_ now: Date) -> Bool {
    open && kind.scored && (deadline ?? finish ?? .distantFuture) < now
  }
  mutating func move(_ new: Date) {
    if let start, let end { self.end = new.addingTimeInterval(end.timeIntervalSince(start)) }
    if kind == .program || kind == .project { deadline = new } else { start = new }
  }
  func validate() throws {
    guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      (1...5).contains(priority),
      (0...100).contains(progress), (0...5_256_000).contains(estimate),
      (0...5_256_000).contains(actual),
      parent != id, zone.isEmpty || TimeZone(identifier: zone) != nil
    else { throw Problem("Başlık, saat dilimi ve sayısal alanları denetleyin.") }
    if let start, let end, end <= start { throw Problem("Bitiş başlangıçtan sonra olmalı.") }
    if let rule,
      start == nil || !(1...999).contains(rule.interval) || (rule.count ?? 1) < 1
        || (rule.until ?? .distantFuture) < (start ?? .distantPast)
    {
      throw Problem("Tekrar aralığını ve son tarihi denetleyin.")
    }
    if kind == .word && self["meaning"].isEmpty { throw Problem("Kelimenin anlamını yazın.") }
    if kind.finance { try Ledger.validate(self) }
    try Study.validate(self)
  }
}
struct Problem: LocalizedError {
  var errorDescription: String?
  init(_ message: String) { errorDescription = message }
}
extension UUID {
  static func stable(_ key: String) -> UUID {
    let b = Array(SHA256.hash(data: Data(("yorunge.v1." + key).utf8)))
    return UUID(
      uuid: (
        b[0], b[1], b[2], b[3], b[4], b[5], b[6] & 15 | 80, b[7], b[8] & 63 | 128, b[9], b[10],
        b[11], b[12], b[13], b[14], b[15]
      ))
  }
}
extension Calendar {
  static var book: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.locale = Locale(identifier: "tr_TR")
    c.firstWeekday = UserDefaults.standard.integer(forKey: "weekStart") == 1 ? 1 : 2
    c.timeZone =
      TimeZone(identifier: UserDefaults.standard.string(forKey: "zone") ?? "")
      ?? .autoupdatingCurrent
    return c
  }
  func day(_ date: Date, _ n: Int = 0) -> Date { dateByAddingDays(n, to: startOfDay(for: date)) }
  func dateByAddingDays(_ n: Int, to d: Date) -> Date { date(byAdding: .day, value: n, to: d) ?? d }
  func at(_ d: Date, _ minutes: Int) -> Date {
    date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: d) ?? d
  }
}
extension Date {
  func label(_ format: String = "d MMM yyyy") -> String {
    let key = "YorungeDate." + Calendar.book.timeZone.identifier + "." + format
    if let f = Thread.current.threadDictionary[key] as? DateFormatter {
      return f.string(from: self)
    }
    let f = DateFormatter()
    f.locale = Locale(identifier: "tr_TR")
    f.timeZone = Calendar.book.timeZone
    f.dateFormat = format
    Thread.current.threadDictionary[key] = f
    return f.string(from: self)
  }
  var clock: String { label(UserDefaults.standard.bool(forKey: "clock12") ? "h:mm a" : "HH:mm") }
  var short: String { label(UserDefaults.standard.string(forKey: "dateFormat") ?? "d MMM yyyy") }
}
