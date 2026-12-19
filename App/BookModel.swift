import CloudKit
import CoreData
import LocalAuthentication
import SwiftUI

@MainActor final class BookModel: ObservableObject {
  @Published var page = Page.home
  @Published private(set) var hiddenPages = Set(
    (UserDefaults.standard.stringArray(forKey: "hiddenPages")
      ?? [Page.language, .academic, .graduate].map(\.rawValue))
      .compactMap(Page.init(rawValue:)).filter(Page.optional.contains))
  func isVisible(_ p: Page) -> Bool { !hiddenPages.contains(p) }
  var navigationGroups: [(String, [Page])] {
    Page.groups.compactMap { title, pages in
      let visible = pages.filter(isVisible)
      return visible.isEmpty ? nil : (title, visible)
    }
  }
  func setVisible(_ p: Page, _ visible: Bool) {
    guard Page.optional.contains(p) else { return }
    if visible { hiddenPages.remove(p) } else { hiddenPages.insert(p) }
    let defaults = UserDefaults.standard
    defaults.set(hiddenPages.map(\.rawValue).sorted(), forKey: "hiddenPages")
    if !visible {
      if page == p { page = .home }
      if defaults.string(forKey: "initial") == p.rawValue {
        defaults.set(Page.home.rawValue, forKey: "initial")
      }
    }
  }
  @Published var date = Date()
  @Published var edit: Entry?
  @Published var message = ""
  @Published var loading = true
  @Published private(set) var journal = [String: Entry]()
  private var pendingJournalEdits = [(Entry, (inout Entry) -> Void)]()
  var profile: Entry { journal["profile"] ?? Board.profile }
  func daily(_ d: Date) -> Entry { journal[Board.key(d)] ?? Board.day(d) }
  func annual(_ d: Date) -> Entry { journal["year." + d.label("yyyy")] ?? Board.annual(d) }

  // Serialize rapid taps against the newest revision, including across days.
  func updateJournal(_ entry: Entry, _ change: @escaping (inout Entry) -> Void) {
    pendingJournalEdits.append((entry, change))
    if pendingJournalEdits.count == 1 { writeNextEdit() }
  }
  private func writeNextEdit() {
    guard let (entry, change) = pendingJournalEdits.first else { return }
    var current = journal[entry["board"]] ?? entry
    change(&current)
    let next = { [self] in
      pendingJournalEdits.removeFirst()
      writeNextEdit()
    }
    save([current], onFailure: next, after: next)
  }
  @Published var items = [Entry]()
  @Published var trash = [Entry]()
  @Published var snapshot = Snapshot()
  @Published var cloudState = "Yerel depolama"
  @Published var syncState = "Eşzamanlama yapılandırılmadı"
  @Published var unlocked = false
  @Published var financeOpen = false
  @Published var hidden = UserDefaults.standard.bool(forKey: "hidden") {
    didSet { UserDefaults.standard.set(hidden, forKey: "hidden") }
  }
  var protected: Bool { UserDefaults.standard.bool(forKey: "financeLock") && !financeOpen }
  var masked: Bool { hidden || protected }
  var schedule = [Entry]()
  var store: Repository?
  var observers = [NSObjectProtocol]()
  var calendar = CalendarBridge()
  var alertService = Alerts()
  var refreshing: Task<Void, Never>?
  var session: Entry? { items.first { $0.kind == .focus && $0.open } }
  var categoryNames: [String] { Category.names(items) }
  var planner: Planner {
    let d = UserDefaults.standard
    func value(_ key: String, _ fallback: Int) -> Int { d.object(forKey: key) as? Int ?? fallback }
    return Planner(
      wake: value("wake", 480), weekend: value("weekend", 540), bed: value("bed", 1380),
      gap: value("gap", 15), weekdayMax: value("weekdayMax", 120),
      weekendMax: value("weekendMax", 120), preferred: value("preferred", 1080),
      afterWorkOnly: d.bool(forKey: "afterWorkOnly"))
  }
  func start() async {
    guard store == nil else { return }
    let defaults = UserDefaults.standard
    page = Page(rawValue: defaults.string(forKey: "initial") ?? "") ?? .home
    if !isVisible(page) { page = .home }
    unlocked = !defaults.bool(forKey: "appLock")
    let test = ProcessInfo.processInfo.arguments.contains("-UITest")
    let cloud = test ? nil : Bundle.main.object(forInfoDictionaryKey: "CloudContainer") as? String
    do {
      let root =
        test
        ? FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        : URL.applicationSupportDirectory.appendingPathComponent(
          Bundle.main.bundleIdentifier ?? "org.example.Yorunge")
      try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
      let url = root.appendingPathComponent("Yorunge.sqlite")
      let database = try await Task.detached {
        do { return try Store(url: url, cloud: cloud) } catch {
          if cloud != nil { return try Store(url: url) }
          throw error
        }
      }.value
      store = database
      if cloud != nil && database.cloud == nil { syncState = "iCloud deposu açılamadı. Yerel mod." }
      observe(database)
      try await reload()
      if !test {
        alertService.connect(self)
        updateServices()
        await checkCloud()
        expire()
      }
    } catch { message = error.localizedDescription }
    loading = false
  }
  func checkCloud() async {
    guard let id = (store as? Store)?.cloud else { return }
    do {
      let status = try await CKContainer(identifier: id).accountStatus()
      cloudState =
        status == .available ? "Hesap kullanılabilir" : "Hesap kullanılamıyor (\(status.rawValue))"
    } catch { cloudState = error.localizedDescription }
  }
  func observe(_ db: Store) {
    let nc = NotificationCenter.default
    observers.append(
      nc.addObserver(
        forName: .NSPersistentStoreRemoteChange, object: db.container.persistentStoreCoordinator,
        queue: .main
      ) { [weak self] _ in
        Task { @MainActor in
          self?.refreshing?.cancel()
          self?.refreshing = Task {
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            do {
              try await self?.reload()
              self?.updateServices()
            } catch { self?.message = error.localizedDescription }
          }
        }
      })
    guard db.cloud != nil else { return }
    syncState = "Sistem olayı bekleniyor"
    observers.append(
      nc.addObserver(
        forName: NSPersistentCloudKitContainer.eventChangedNotification, object: db.container,
        queue: .main
      ) { [weak self] n in
        guard
          let e = n.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
            as? NSPersistentCloudKitContainer.Event
        else { return }
        Task { @MainActor in
          if let error = e.error {
            self?.syncState = error.localizedDescription
          } else if let end = e.endDate, e.succeeded, e.type != .setup {
            let info = (e.type == .import ? "Alındı " : "Gönderildi ") + end.short + " " + end.clock
            UserDefaults.standard.set(info, forKey: "lastSync")
            self?.syncState = info
          } else {
            self?.syncState = e.endDate == nil ? "İşleniyor" : "Kurulum olayı"
          }
        }
      })
  }
  func reload() async throws {
    guard let store else { throw Problem("Depo açılamadı.") }
    let current = try await store.read()
    let all = current.rows.values.sorted {
      ($0.date ?? $0.start ?? $0.created) < ($1.date ?? $1.start ?? $1.created)
    }
    journal = Dictionary(
      all.filter { $0.deleted == nil && $0.isBoardRecord }.map { ($0["board"], $0) },
      uniquingKeysWith: { a, b in a.updated > b.updated ? a : b })
    items = all.filter { $0.deleted == nil && !$0.isBoardRecord }
    schedule = items.filter { $0.kind.scheduled }
    trash = all.filter { $0.deleted != nil }
    snapshot = current
  }
  func updateServices() {
    guard !ProcessInfo.processInfo.arguments.contains("-UITest") else { return }
    alertService.refresh(self)
    WidgetFeed.publish(self)
  }
  func between(_ a: Date, _ b: Date) -> [Entry] { Schedule.expand(schedule, a, b) }
  func day(_ d: Date) -> [Entry] {
    let c = Calendar.book
    return between(c.day(d), c.day(d, 1))
  }
  func new(
    _ kind: Kind, _ start: Date? = nil, parent: Entry? = nil, action: Action = .expense,
    category: String? = nil
  ) {
    var e = Entry(kind: kind, title: "", parent: parent?.id, start: start)
    if kind.finance {
      guard !protected else {
        page = .finance
        return
      }
      let d = UserDefaults.standard
      e.money = Money(
        currency: Currency(rawValue: d.string(forKey: "currency") ?? "") ?? .TRY, action: action,
        account: UUID(uuidString: d.string(forKey: "defaultAccount") ?? ""))
      e.start = start ?? .now
      if kind == .movement {
        e.title = action.rawValue
        e.status = .done
        if e.money?.account == nil {
          let code = e.money?.currency
          e.money?.account =
            items.first {
              $0.kind == .account && $0.money?.currency == code && $0.money?.type.liquid == true
                && $0.money?.archived == false
            }?.id
        }
      } else if kind == .account {
        e.money?.account = nil
      }
    }
    if kind == .study || kind == .lesson { e.category = Category.learning }
    if kind.language { e.category = Category.language }
    if kind == .workout { e.category = "Spor" }
    if let category {
      e.category = category
    } else if let parent, !parent.category.isEmpty && !kind.finance {
      e.category = parent.category
    }
    edit = e
  }
  func save(
    _ rows: [Entry], purge: Set<UUID> = [], files: [UUID: Data] = [:],
    onFailure: (() -> Void)? = nil, after: (() -> Void)? = nil
  ) {
    Task {
      do {
        guard let store else { throw Problem("Veri deposu hazır değil.") }
        try Integrity.check(snapshot, rows, purge)
        try await store.write(rows, purge: purge, files: files)
        try await reload()
        after?()
        updateServices()
      } catch {
        onFailure?()
        message = error.localizedDescription
      }
    }
  }
  func changes(_ item: Entry, _ scope: Scope = .one) -> [Entry] {
    if let id = UUID(uuidString: item["series"]), let root = snapshot.rows[id] {
      return Schedule.change(item, base: root, scope: scope)
    }
    return [item]
  }
  func mark(_ entry: Entry, _ state: Status) {
    var x = entry
    x.status = state
    if state == .done { x["finished"] = String(Date().timeIntervalSince1970) }
    save(changes(x))
  }
  func remove(_ entry: Entry) {
    var e = entry
    e.deleted = Date()
    save(changes(e))
  }
  func restore(_ rows: [Entry]) {
    save(
      rows.map {
        var x = $0
        x.deleted = nil
        return x
      })
  }
  func expire() {
    let linked = Set(
      snapshot.rows.values.flatMap {
        [$0.parent, $0.money?.account, $0.money?.other, $0.money?.goal].compactMap { $0 }
          + $0.references
      })
    let expired = trash.filter {
      !linked.contains($0.id) && ($0.deleted ?? .now) < Calendar.book.day(.now, -14)
    }
    if !expired.isEmpty { save([], purge: Set(expired.map(\.id))) }
  }
  func authenticate(_ success: @escaping () -> Void) {
    Task {
      do {
        if try await LAContext().evaluatePolicy(
          .deviceOwnerAuthentication,
          localizedReason: "Yörünge verilerini açmak için kimliğinizi doğrulayın.")
        {
          success()
        }
      } catch { message = error.localizedDescription }
    }
  }
}
