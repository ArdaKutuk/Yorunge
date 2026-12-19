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

    model.date = .now
    for (dark, width, height) in [
      (true, CGFloat(1210), CGFloat(845)), (true, CGFloat(1210), CGFloat(845)), (true, 780, 550),
      (false, 1100, 760),
    ] {
      let firstLaunch = model.items.isEmpty
      for n in 0..<(Page.allCases.count + 3) {
        let p = n < Page.allCases.count ? Page.allCases[n] : Page.home
        if firstLaunch && n != 0 { continue }
        if width == 1210 && p != .home && p != .focus { continue }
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
            firstLaunch ? "welcome.png" : "screen-\(Int(width))-\(n).png")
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
