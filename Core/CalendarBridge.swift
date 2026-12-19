import CryptoKit
import EventKit

@MainActor final class CalendarBridge: ObservableObject {
  let store = EKEventStore()
  @Published var calendars = [EKCalendar]()
  @Published var selected = Set(UserDefaults.standard.stringArray(forKey: "calendars") ?? []) {
    didSet { UserDefaults.standard.set(Array(selected), forKey: "calendars") }
  }
  @Published var target = UserDefaults.standard.string(forKey: "calendarTarget") ?? "" {
    didSet { UserDefaults.standard.set(target, forKey: "calendarTarget") }
  }
  @Published var result = ""
  var allowed: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }
  func refresh() { calendars = allowed ? store.calendars(for: .event) : [] }
  func request() async throws {
    if !allowed {
      guard try await store.requestFullAccessToEvents() else {
        throw Problem("Takvim izni kapalı.")
      }
    }
    refresh()
  }
  func create() throws {
    guard allowed, let source = store.defaultCalendarForNewEvents?.source else {
      throw Problem("Yazılabilir takvim kaynağı yok.")
    }
    let c = EKCalendar(for: .event, eventStore: store)
    c.source = source
    c.title = "Yörünge"
    try store.saveCalendar(c, commit: true)
    refresh()
    target = c.calendarIdentifier
    selected.insert(target)
  }
  func fingerprint(_ e: Entry) -> String {
    [
      e.title, String(Int(e.start?.timeIntervalSince1970 ?? 0)),
      String(Int(e.end?.timeIntervalSince1970 ?? 0)), e.zone, String(e.allDay),
    ].joined(separator: "|")
  }
  func sync(_ book: BookModel) throws {
    refresh()
    guard allowed else { throw Problem("Takvim erişimini kontrol edin.") }
    let c = Calendar.book
    let from = c.day(.now, -90)
    let to = c.day(.now, 366)
    let sources = calendars.filter {
      selected.contains($0.calendarIdentifier) || $0.calendarIdentifier == target
    }
    guard !sources.isEmpty else { throw Problem("Önce bir takvim seçin.") }
    let events = store.events(
      matching: store.predicateForEvents(withStart: from, end: to, calendars: sources))
    var existing = [String: Entry]()
    var changes = [Entry]()
    var seen = Set<String>()
    var blocked = 0
    for e in book.snapshot.rows.values where !e["ek"].isEmpty { existing[e["ek"]] = e }
    func key(_ event: EKEvent) -> String {
      let base = event.calendarItemExternalIdentifier ?? event.calendarItemIdentifier
      return base
        + (event.hasRecurrenceRules
          ? "#" + String(Int((event.occurrenceDate ?? event.startDate).timeIntervalSince1970)) : "")
    }
    func export(_ e: Entry, to event: EKEvent) throws -> Entry {
      var copy = e
      event.title = e.title
      event.startDate = e.start
      event.endDate = e.finish
      if event.eventIdentifier == nil {
        event.url = URL(string: "yorunge://event/" + e.id.uuidString)
      }
      event.isAllDay = e.allDay
      event.timeZone = TimeZone(identifier: e.zone)
      try store.save(event, span: .thisEvent, commit: true)
      copy["ek"] = key(event)
      copy["calendar"] = event.calendar.calendarIdentifier
      copy["fingerprint"] = fingerprint(copy)
      return copy
    }
    for event in events {
      let id = key(event)
      guard seen.insert(id).inserted else { continue }
      var remote = Entry(
        id: .stable("calendar." + id), kind: .event, title: event.title ?? "Etkinlik",
        source: "EventKit", start: event.startDate, end: event.endDate,
        zone: event.timeZone?.identifier ?? "", allDay: event.isAllDay)
      remote["ek"] = id
      remote["calendar"] = event.calendar.calendarIdentifier
      remote["fingerprint"] = fingerprint(remote)
      if existing[id] == nil, let url = event.url, url.scheme == "yorunge", url.host == "event",
        let linked = UUID(uuidString: url.lastPathComponent)
      {
        if var original = book.snapshot.rows[linked], original.deleted == nil,
          original["export"] == "1", original["ek"].isEmpty, original.title == remote.title,
          original.start == remote.start
        {
          original["ek"] = id
          original["calendar"] = remote["calendar"]
          original["fingerprint"] = fingerprint(original)
          changes.append(original)
        }
        continue
      }
      if var local = existing[id] {
        guard local.deleted == nil else { continue }
        let changed = local["fingerprint"] != fingerprint(local)
        if changed && fingerprint(local) != fingerprint(remote) {
          guard local["fingerprint"] == fingerprint(remote),
            event.calendar.calendarIdentifier == target, local.source != "EventKit",
            local["export"] == "1", local.start != nil
          else {
            blocked += 1
            continue
          }
          changes.append(try export(local, to: event))
        } else if local["fingerprint"] != fingerprint(remote) {
          local.title = remote.title
          local.start = remote.start
          local.end = remote.end
          local.zone = remote.zone
          local.allDay = remote.allDay
          local["fingerprint"] = fingerprint(local)
          changes.append(local)
        }
      } else if !book.snapshot.erased.contains(remote.id), book.snapshot.rows[remote.id] == nil {
        changes.append(remote)
      }
    }
    for (key, x) in existing
    where !seen.contains(key) && x.deleted == nil
      && sources.contains(where: { $0.calendarIdentifier == x["calendar"] })
    {
      guard let start = x.start, start >= from, start < to, x["fingerprint"] == fingerprint(x)
      else { continue }
      var removed = x
      if x.source == "EventKit" {
        removed.deleted = Date()
      } else {
        removed["ek"] = ""
        removed["export"] = ""
      }
      changes.append(removed)
    }
    if let out = calendars.first(where: {
      $0.calendarIdentifier == target && $0.allowsContentModifications
    }) {
      for x in book.items
      where x.kind.scheduled && x["export"] == "1" && x["ek"].isEmpty && x.start != nil
        && x.rule == nil && !changes.contains(where: { $0.id == x.id })
      {
        let event = EKEvent(eventStore: store)
        event.calendar = out
        changes.append(try export(x, to: event))
      }
    }
    book.save(
      changes,
      after: {
        self.result = "\(changes.count) değişiklik kaydedildi. \(blocked) çakışma bekliyor."
      })
  }
}

#if os(macOS)
  import AppKit

  @MainActor enum MailBridge {
    static func readSelection() throws -> [MailSelection] {
      guard
        !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.mail").isEmpty
      else {
        throw Problem("Önce Apple Mail’i aç ve göreve dönüştüreceğin iletileri seç.")
      }
      let source = """
        tell application id "com.apple.mail"
            set chosenMessages to selection
            if (count of chosenMessages) > 50 then error number -2701
            set selectedInfo to {}
            repeat with anItem in chosenMessages
                set mailSubject to subject of anItem
                set mailSender to sender of anItem
                set mailKey to message id of anItem
                if mailSubject is missing value then set mailSubject to ""
                if mailSender is missing value then set mailSender to ""
                if mailKey is missing value then set mailKey to ""
                set end of selectedInfo to {mailKey, mailSubject, mailSender}
            end repeat
            return selectedInfo
        end tell
        """
      guard let script = NSAppleScript(source: source) else {
        throw Problem("Mail bağlantısı hazırlanamadı.")
      }
      var error: NSDictionary?
      let result = script.executeAndReturnError(&error)
      if let error {
        switch error[NSAppleScript.errorNumber] as? Int {
        case -1743:
          throw Problem(
            "Sistem Ayarları → Gizlilik ve Güvenlik → Otomasyon bölümünde Yörünge için Mail iznini aç."
          )
        case -2701: throw Problem("Bir kerede en fazla 50 ileti seç.")
        default:
          throw Problem("Seçili iletiler alınamadı. Mail’de iletileri tek tek seçip yeniden dene.")
        }
      }
      guard result.numberOfItems > 0 else {
        throw Problem("Mail’de en az bir ileti seç, ardından tekrar dene.")
      }
      let items = (1...result.numberOfItems).compactMap { i -> MailSelection? in
        guard let row = result.atIndex(i), let key = row.atIndex(1)?.stringValue else { return nil }
        return MailSelection(
          key: key, subject: row.atIndex(2)?.stringValue ?? "",
          sender: row.atIndex(3)?.stringValue ?? "")
      }
      guard items.count == result.numberOfItems else {
        throw Problem(
          "Seçimde kimliği okunamayan ileti var. Diğer iletileri ayrı seçip yeniden dene.")
      }
      return items
    }
  }
#endif
