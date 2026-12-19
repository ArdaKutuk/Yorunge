import AppKit
import SwiftUI

@main struct Screens {
  @MainActor static func main() async throws {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)
    let model = BookModel()
    let directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
      .appendingPathComponent(".build")
    let temp = directory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: temp) }
    let store = try Store(url: temp.appendingPathComponent("isolated.sqlite"))
    model.store = store
    model.loading = false
    model.unlocked = true
    try await model.reload()
    guard
      model.items.isEmpty && model.schedule.isEmpty && model.journal.isEmpty && model.trash.isEmpty
    else {
      throw Problem("Yeni depo boş olmalı.")
    }
    let c = Calendar.book
    let now = c.day(.now)
    var seed = [Entry]()
    let tasks = [
      "Sabah yürüyüşü", "Haftalık planı hazırla", "Veri analizi çalış", "Kitap kulübü", "Antrenman",
    ]
    let types: [Kind] = [.task, .task, .study, .event, .workout]
    for i in tasks.indices {
      let start = c.at(now, [480, 600, 780, 930, 1080][i])
      seed.append(
        Entry(
          kind: types[i], title: tasks[i], category: ["Spor", "İş", "Okul", "Sosyal", "Spor"][i],
          start: start, estimate: [30, 45, 60, 45, 50][i], status: i < 2 ? .done : .planned))
    }
    var year = Board.annual(now)
    year.notes = "Dengeli bir yıl"
    for (i, goal) in [
      "5 km koş", "24 kitap oku", "Portfolyo hazırla", "Dostlara zaman ayır", "Birikim yap",
      "Yeni yerler gör",
    ].enumerated() {
      year["goal\(i)"] = goal
      year["progress\(i)"] = String((i + 1) * 10)
    }
    year["step0"] = "İlk yürüyüş rotasını seç"
    year["step1"] = "Okuma listesi oluştur"
    year["step2"] = "Bir proje seç"
    year["step3"] = "Hafta sonu için buluşma planla"
    year["step4"] = "Aylık bütçeyi çıkar"
    year["step5"] = "Bir hafta sonu rotası bul"
    seed.append(year)
    for i in 0..<7 {
      let d = Board.week(now)[i]
      if d == now { continue }
      seed.append(
        Entry(
          kind: .task,
          title: [
            "Sunum taslağı", "Fotoğraf dersi", "Yüzme", "Kitap seç", "Sergi gezisi",
            "Bisiklet turu", "Haftayı değerlendir",
          ][i], start: c.at(d, 660), status: d < now ? .done : .planned))
    }
    var focus = Entry(kind: .focus, title: "Deneme", start: now, actual: 35, status: .done)
    focus["manual"] = "1"
    seed.append(focus)
    for n in 0...6 {
      var log = Board.day(c.day(now, -n))
      log["water"] = String(5 + n % 4)
      log["sleep"] = String([15, 17, 12, 14, 15, 13, 16][n])
      log["pages"] = String(12 + n)
      log["energy"] = String(4 - n % 3)
      log["mood"] = String(4 - n % 2)
      log.notes =
        n == 0 ? "Yürüyüşte yeni bir rota keşfettim." : n == 1 ? "Kitabın son bölümüne geldim." : ""
      for (i, habit) in Board.profile.checks.enumerated()
      where (n + i) % 5 != 3 && (n != 0 || i != 1) {
        log[habit.id.uuidString] = "1"
      }
      seed.append(log)
    }

    // Synthetic data in the isolated smoke-test store only.
    var mainAccount = Entry(kind: .account, title: "Günlük hesap", money: Money(amount: 14300))
    mainAccount["institution"] = "İş Bankası"
    var credit = Entry(
      kind: .account, title: "Alışveriş", money: Money(type: .card, amount: 3200, limit: 30000))
    credit["network"] = "TROY"
    credit["institution"] = "İş Bankası"
    credit["last4"] = "1234"
    credit["cutDay"] = "12"
    credit["dueDay"] = "22"
    var loan = Entry(
      kind: .account, title: "İhtiyaç kredisi", money: Money(type: .debt, amount: 9000))
    loan["institution"] = "Ziraat Bankası"
    let reserve = Entry(kind: .account, title: "Tatil hesabı", money: Money(type: .saving))
    let goal = Entry(kind: .goal, title: "Yaz tatili", money: Money(amount: 18000))
    seed += [mainAccount, credit, loan, reserve, goal]
    for i in 0...5 {
      let date = c.date(byAdding: .month, value: -i, to: now)!
      seed.append(
        Entry(
          kind: .movement, title: "Maaş", start: date, status: .done,
          money: Money(action: .income, amount: Decimal(24000 - i * 1800), account: mainAccount.id))
      )
      seed.append(
        Entry(
          kind: .movement, title: "Kira", category: "Ev", start: date, status: .done,
          money: Money(amount: Decimal(12000 - i * 550), account: mainAccount.id)))
    }
    for (key, cost) in [("Market", 2680), ("Ulaşım", 1150), ("Kafe", 380), ("Kitap", 620)] {
      seed.append(
        Entry(
          kind: .movement, title: key, category: key, start: now, status: .done,
          money: Money(action: .purchase, amount: Decimal(cost), account: credit.id)))
    }
    seed.append(
      Entry(
        kind: .movement, title: "Tatil birikimi", start: now, status: .done,
        money: Money(
          action: .save, amount: 7500, account: mainAccount.id, other: reserve.id, goal: goal.id)))
    seed.append(
      Entry(
        kind: .statement, title: "Kart ekstresi", start: c.day(now, -3), deadline: c.day(now, 4),
        money: Money(amount: 3200, minimum: 800, account: credit.id)))
    seed.append(
      Entry(
        kind: .movement, title: "Kredi taksiti · 1/3", start: c.day(now, 7),
        money: Money(action: .debt, amount: 3000, account: mainAccount.id, other: loan.id)))
    seed.append(
      Entry(kind: .important, title: "Kayıt yenileme", start: c.day(now, 1), allDay: true))
    seed.append(Entry(kind: .exam, title: "Dönem sınavı", start: c.at(c.day(now, 4), 640)))
    seed.append(
      Entry(
        kind: .assignment, title: "Araştırma raporu", start: c.day(now, 2), deadline: c.day(now, 5))
    )
    if let i = seed.firstIndex(where: { $0["board"] == Board.key(now) }) {
      seed[i]["emotion"] = "Huzurlu"
    }
    var goals = Board.record(
      "module." + Page.education.rawValue + "." + now.label("yyyy-MM"), "Hedefler")
    goals.checks = [
      Check(title: "İlk modülü tamamla", done: true), Check(title: "Proje taslağını hazırla"),
    ]
    seed.append(goals)
    var journey = TripPlan(
      city: "Doha", country: "Katar", people: 2, budget: 5500, currency: "QAR", picture: 0)
    journey.stops = [
      TripStop(
        minute: 540, name: "Hamad Havalimanı", type: "Uçuş", cost: 1450, paid: true, booked: true),
      TripStop(day: 3, minute: 1080, name: "Doha → İstanbul", type: "Uçuş", booked: false),
      TripStop(
        minute: 840, name: "West Bay", type: "Konaklama", cost: 1800, booked: true, checkOutDay: 3),
      TripStop(minute: 1020, name: "Corniche", type: "Gezi"),
      TripStop(day: 1, name: "Souq Waqif", type: "Gezi"),
    ]
    seed.append(try journey.record(nil, first: c.day(now, 12), last: c.day(now, 15)))
    model.date = .now
    for (dark, width, height) in [
      (true, CGFloat(1210), CGFloat(845)), (true, CGFloat(1210), CGFloat(845)), (true, 780, 550),
      (false, 1100, 760),
    ] {
      let firstLaunch = model.items.isEmpty
      for n in 0..<(Page.allCases.count + BoardTab.allCases.count - 1) {
        let p = n < Page.allCases.count ? Page.allCases[n] : Page.home
        if firstLaunch && n != 0 && n != Page.allCases.count + BoardTab.allCases.count - 2 {
          continue
        }
        if width == 1210 && p != .home && p != .focus && p != .education { continue }
        model.page = p
        let content =
          n < Page.allCases.count
          ? AnyView(Root())
          : AnyView(Dashboard(tab: BoardTab.allCases[n - Page.allCases.count + 1]))
        let view = NSHostingView(
          rootView: content.environmentObject(model).frame(width: width, height: height))
        view.frame = NSRect(x: 0, y: 0, width: width, height: height)
        let window = NSWindow(
          contentRect: view.frame, styleMask: [.titled, .resizable, .closable], backing: .buffered,
          defer: false)
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = view
        window.isReleasedWhenClosed = false
        window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
        window.orderBack(nil)
        view.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(260))
        window.display()
        defer { window.close() }
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
          throw Problem("Render")
        }
        view.cacheDisplay(in: view.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(
          to: directory.appendingPathComponent(
            firstLaunch
              ? (n == 0 ? "welcome.png" : "travel-welcome.png") : "screen-\(Int(width))-\(n).png")
        )
        guard view.fittingSize.width <= width + 1, view.fittingSize.height <= height + 1 else {
          throw Problem("Layout " + p.rawValue)
        }
        print(p.rawValue, view.fittingSize)
      }
      if firstLaunch {
        try await store.write(seed)
        try await model.reload()
        guard model.day(now).count == 5 else { throw Problem("Test günü") }
      }
    }
    guard model.snapshot.rows[credit.id]?["last4"] == "1234",
      model.snapshot.rows[credit.id]?["cutDay"] == "12",
      model.snapshot.rows[loan.id]?.bankName == "Ziraat Bankası"
    else { throw Problem("Finans kayıtları") }
    var plan = Entry(
      kind: .movement, title: "Taksit", start: now,
      money: Money(action: .debt, amount: 9000, account: mainAccount.id, other: loan.id))
    plan["loanParts"] = "3"
    for (label, item) in [
      ("card", credit), ("loan", plan), ("statement", seed.first { $0.kind == .statement }!),
    ] {
      let view = NSHostingView(
        rootView: Editor(item: item).environmentObject(model).frame(width: 620, height: 810))
      view.frame = NSRect(x: 0, y: 0, width: 620, height: 810)
      let window = NSWindow(
        contentRect: view.frame, styleMask: [.titled], backing: .buffered, defer: false)
      window.appearance = NSAppearance(named: .darkAqua)
      window.contentView = view
      window.isReleasedWhenClosed = false
      window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
      window.orderBack(nil)
      defer { window.close() }
      view.layoutSubtreeIfNeeded()
      try await Task.sleep(for: .milliseconds(300))
      guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
        throw Problem("Finance editor")
      }
      view.cacheDisplay(in: view.bounds, to: rep)
      try rep.representation(using: .png, properties: [:])!.write(
        to: directory.appendingPathComponent("edit-" + label + ".png"))
      print("Finance editor", label, view.fittingSize)
    }
    let testDay = c.day(now, -8)
    for _ in 0..<8 {
      model.updateJournal(model.daily(testDay)) { Board.change(&$0, "water", by: 1, maximum: 80) }
    }
    for _ in 0..<100 where model.daily(testDay).count("water") < 8 {
      try await Task.sleep(for: .milliseconds(50))
    }
    guard model.daily(testDay).count("water") == 8, model.daily(now).count("water") == 5 else {
      throw Problem("Rapid journal edits")
    }
    print("Rapid journal edits and isolation passed")
    model.new(.task)
    guard var e = model.edit else { throw Problem("New task") }
    e.title = "UI test"
    model.save([e])
    for _ in 0..<60 where model.snapshot.rows[e.id] == nil {
      try await Task.sleep(for: .milliseconds(50))
    }
    guard let saved = model.snapshot.rows[e.id] else { throw Problem("Save") }
    model.mark(saved, .done)
    for _ in 0..<60 where model.snapshot.rows[e.id]?.done != true {
      try await Task.sleep(for: .milliseconds(50))
    }
    guard model.snapshot.rows[e.id]?.done == true else { throw Problem("Mark") }
    print("View model task creation and completion passed")
    if !model.message.isEmpty {
      throw Problem(model.message)
    }
  }
}
