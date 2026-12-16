import EventKit
import SwiftUI
import UserNotifications

struct Preferences: View {
  @EnvironmentObject var book: BookModel
  @AppStorage("appearance") var appearance = "Koyu"
  @AppStorage("menu") var menu = true
  @AppStorage("zone") var zone = ""
  @AppStorage("initial") var initial = Page.home
  @AppStorage("clock12") var clock12 = false
  @AppStorage("dateFormat") var dateFormat = "d MMM yyyy"
  @AppStorage("currency") var currency = Currency.TRY
  @AppStorage("defaultAccount") var account = ""
  @AppStorage("weekStart") var weekStart = 2
  @AppStorage("intervals") var intervals = "1,3,7,14,30"
  @AppStorage("afterWorkOnly") private var afterWorkOnly = false
  @AppStorage("restDays") var restDays = ""
  @AppStorage("appLock") var appLock = false
  @AppStorage("financeLock") var financeLock = false
  @AppStorage("noticeDetail") var detail = false
  @AppStorage("alerts") var alerts = false
  @State var update = 0
  var body: some View {
    Form {
      JournalHeading(page: .settings)
      general
      Section("Planlama") {
        ForEach(
          [
            ("wake", "Hafta içi uyanış", 480), ("weekend", "Hafta sonu uyanış", 540),
            ("bed", "Uyku", 1380), ("preferred", "Tercih edilen çalışma", 1080),
          ], id: \.0
        ) { p in
          let value = number(p.0, p.2)
          let c = Calendar.book
          DatePicker(
            p.1,
            selection: Binding(
              get: { c.at(.now, value.wrappedValue) },
              set: {
                value.wrappedValue =
                  c.component(.hour, from: $0) * 60 + c.component(.minute, from: $0)
              }), displayedComponents: .hourAndMinute)
        }
        step("gap", "Mola (dk)", 15, 15...120)
        Toggle("Çalışmayı işten sonraya planla", isOn: $afterWorkOnly)
        step("weekdayMax", "Hafta içi kategori başına (dk)", 120, 15...600)
        step("weekendMax", "Hafta sonu kategori başına (dk)", 120, 15...600)
        step("streak", "Seri hedefi (dk)", 0, 0...600)
        TextField("Dinlenme günleri (Pazar 1)", text: $restDays)
        TextField("Kelime tekrar günleri", text: $intervals)
        NavigationLink("Kategoriler") {
          Records(kinds: [.category], rows: book.items.filter { $0.kind == .category })
        }
        NavigationLink("Türkiye resmî tatilleri") { Holidays() }
        NavigationLink("Tatiller ve önemli günler") { Library(page: .notes) }
      }
      security
      Section("Bildirimler") {
        Button(alerts ? "Bildirimleri kapat" : "Bildirim izni ver") {
          let center = UNUserNotificationCenter.current()
          if alerts {
            alerts = false
            book.alertService.task?.cancel()
            center.removeAllPendingNotificationRequests()
          } else {
            Task {
              do {
                alerts = try await center.requestAuthorization(options: [.alert, .sound, .badge])
                if !alerts { book.message = "Sistem ayarlarından bildirimlere izin verin." }
                book.updateServices()
              } catch { book.message = error.localizedDescription }
            }
          }
        }
        if alerts {
          Toggle("Finans dışı başlıkları göster", isOn: $detail)
          Text(
            "Süreleri dakika olarak virgülle ayırın. Sabah uyanıştan sonra, diğerleri etkinlikten önce uygulanır."
          )
          ForEach(Notice.allCases, id: \.self) { NoticeField(n: $0) }
          Button("Bildirim planını güncelle") { book.updateServices() }
        }
      }
      Section("Eşzamanlama") {
        Text(book.cloudState)
        Text(book.syncState)
        if let last = UserDefaults.standard.string(forKey: "lastSync") {
          Text("Son işlem • " + last)
        }
        Button("Hesabı denetle ve yerel verileri yenile") {
          Task {
            await book.checkCloud()
            do { try await book.reload() } catch { book.message = error.localizedDescription }
          }
        }
        NavigationLink("Apple Takvim") { CalendarOptions(bridge: book.calendar) }
      }
      Section("Veri yönetimi") {
        NavigationLink("Dosyadan plan aktar") { ImportPlan() }
        NavigationLink("Yedek, geri yükleme ve PDF") { Transfer() }
        NavigationLink("Çöp Kutusu") { Trash() }
        Button("Veri tutarlılığını denetle") {
          do {
            try Integrity.check(Snapshot(), Array(book.snapshot.rows.values), [])
            book.message = "\(book.snapshot.rows.count) kayıt denetlendi."
          } catch { book.message = error.localizedDescription }
        }
      }
    }.formStyle(.grouped).onDisappear { book.updateServices() }
  }
  var general: some View {
    Section("Genel") {
      StartPreferences()
      Picker("Görünüm", selection: $appearance) {
        ForEach(["Sistem", "Açık", "Koyu"], id: \.self) { Text($0).tag($0) }
      }
      NavigationLink("Görünür bölümler") { ModulePicker() }
      Picker("Başlangıç", selection: $initial) {
        ForEach(Page.allCases.filter(book.isVisible)) { Text($0.rawValue).tag($0) }
      }
      Picker("Tarih", selection: $dateFormat) {
        ForEach(["d MMM yyyy", "dd.MM.yyyy", "yyyy-MM-dd"], id: \.self) { Text($0).tag($0) }
      }
      Toggle("12 saat", isOn: $clock12)
      Picker("Hafta başı", selection: $weekStart) {
        Text("Pazartesi").tag(2)
        Text("Pazar").tag(1)
      }
      Picker("Saat dilimi", selection: $zone) {
        Text("Otomatik").tag("")
        ForEach(TimeZone.knownTimeZoneIdentifiers, id: \.self) { Text($0).tag($0) }
      }
      step("firstHour", "İlk saat", 7, 0...12)
      step("lastHour", "Son saat", 24, 13...24)
      #if os(macOS)
        Toggle("Menü çubuğu", isOn: $menu)
      #endif
    }
  }
  var security: some View {
    Section("Finans ve güvenlik") {
      Picker("Para birimi", selection: $currency) {
        ForEach(Currency.allCases, id: \.self) { Text($0.rawValue).tag($0) }
      }
      if !book.protected {
        Picker("Varsayılan hesap", selection: $account) {
          Text("Yok").tag("")
          ForEach(book.items.filter { $0.kind == .account }) {
            Text($0.title).tag($0.id.uuidString)
          }
        }
      }
      Toggle("Tutarları gizle", isOn: $book.hidden)
      Button(appLock ? "Uygulama kilidini kaldır" : "Uygulama kilidini aç") {
        book.authenticate { appLock.toggle() }
      }
      Button(financeLock ? "Finans kilidini kaldır" : "Finans kilidi etkinleştir") {
        book.authenticate {
          financeLock.toggle()
          book.financeOpen = false
        }
      }
      step("autoLock", "Yeniden kilitle (dk)", 0, 0...60)
      if appLock {
        Button("Şimdi kilitle") {
          book.unlocked = false
          book.financeOpen = false
        }
      }
    }
  }
  func number(_ key: String, _ fallback: Int) -> Binding<Int> {
    let d = UserDefaults.standard
    let _ = update
    return Binding(
      get: { d.object(forKey: key) as? Int ?? fallback },
      set: {
        d.set($0, forKey: key)
        update += 1
      })
  }
  func step(_ key: String, _ title: String, _ fallback: Int, _ range: ClosedRange<Int>) -> some View
  {
    let value = number(key, fallback)
    return Stepper(title + " · \(value.wrappedValue)", value: value, in: range)
  }
}
struct NoticeField: View {
  let n: Notice
  @State var active = true
  @State var values = ""
  var body: some View {
    HStack {
      Toggle(n.rawValue, isOn: $active)
      TextField("Zaman", text: $values).disabled(!active)
    }
    .onAppear {
      active = n.enabled
      values = n.values
    }
    .onChange(of: active) { _, v in UserDefaults.standard.set(!v, forKey: "off" + n.rawValue) }
    .onChange(of: values) { _, v in UserDefaults.standard.set(v, forKey: "offset" + n.rawValue) }
  }
}
struct CalendarOptions: View {
  @EnvironmentObject var book: BookModel
  @ObservedObject var bridge: CalendarBridge
  var body: some View {
    Form {
      Text(
        "Seçilen takvimlerden son 90 gün ve gelecek 366 gün alınır. Yalnız aktarım için işaretlediğiniz kayıtlar hedef takvime yazılır."
      )
      Button("Takvim erişimi iste") {
        Task {
          do { try await bridge.request() } catch { book.message = error.localizedDescription }
        }
      }
      if bridge.allowed {
        ForEach(bridge.calendars, id: \.calendarIdentifier) { c in
          Toggle(
            c.title,
            isOn: Binding(
              get: { bridge.selected.contains(c.calendarIdentifier) },
              set: {
                if $0 {
                  bridge.selected.insert(c.calendarIdentifier)
                } else {
                  bridge.selected.remove(c.calendarIdentifier)
                }
              }))
        }
        Picker("Yazma hedefi", selection: $bridge.target) {
          Text("Kapalı").tag("")
          ForEach(bridge.calendars.filter(\.allowsContentModifications), id: \.calendarIdentifier) {
            Text($0.title).tag($0.calendarIdentifier)
          }
        }
        Button("Yörünge takvimi oluştur") {
          do { try bridge.create() } catch { book.message = error.localizedDescription }
        }
        Button("Şimdi eşzamanla") {
          do { try bridge.sync(book) } catch { book.message = error.localizedDescription }
        }
        Text(bridge.result)
      }
    }.formStyle(.grouped).onAppear { bridge.refresh() }
  }
}
struct Trash: View {
  @EnvironmentObject var book: BookModel
  @State var purge = Set<UUID>()
  var body: some View {
    let rows = book.trash.filter { !$0.kind.finance || !book.protected && !book.hidden }
    List {
      JournalHeading(page: .trash).listRowSeparator(.hidden)
      if rows.isEmpty {
        ContentUnavailableView("Çöp kutusu boş", systemImage: "trash")
      } else {
        Button("Tümünü geri yükle") { book.restore(rows) }
        Button("Görünenleri kalıcı sil", role: .destructive) { purge = Set(rows.map(\.id)) }
        ForEach(rows) { e in
          HStack {
            VStack(alignment: .leading) {
              Text(e.title)
              Text("Silinme · " + Calendar.book.day(e.deleted!, 14).short).font(.caption)
            }
            Spacer()
            Button("Geri yükle") { book.restore([e]) }
            Button("Kalıcı sil", role: .destructive) { purge = [e.id] }
          }.buttonStyle(.borderless)
        }
      }
    }.confirmationDialog(
      "Seçilen kayıtlar kalıcı silinsin mi?",
      isPresented: Binding(get: { !purge.isEmpty }, set: { if !$0 { purge = [] } }),
      titleVisibility: .visible
    ) { Button("Kalıcı sil", role: .destructive) { book.save([], purge: purge) } }
  }
}
