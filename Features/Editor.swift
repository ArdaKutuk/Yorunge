import QuickLook
import SwiftUI
import UniformTypeIdentifiers

struct Editor: View {
  @EnvironmentObject var book: BookModel
  @Environment(\.dismiss) var dismiss
  @State var preview: URL?
  @State var e: Entry
  @State var scope = Scope.one
  @State var picking = false
  @State var confirm = false
  @State var catchUp = false
  @State var files = [UUID: Data]()
  @State var options = [Date]()
  @State var pieces = [Entry]()
  @State var sub = ""
  @State var rule = RepeatRule()
  @State var repeating = false
  @State var conflict = ""
  init(item: Entry) {
    _e = State(initialValue: item)
    _rule = State(initialValue: item.rule ?? RepeatRule())
    _repeating = State(initialValue: item.rule != nil)
  }
  var body: some View {
    NavigationStack {
      Form {
        Section(e.kind.rawValue) {
          TextField("Başlık", text: $e.title).accessibilityIdentifier("title")
          if !e.kind.finance && e.kind != .category {
            TextField("Kategori", text: $e.category)
            DisclosureGroup("Kategori seç") {
              ForEach(
                book.categoryNames, id: \.self
              ) { v in Button(v) { e.category = v } }
            }
          }
          if e.kind != .account {
            Picker("Durum", selection: $e.status) {
              ForEach(Status.allCases, id: \.self) { s in Text(status(s)).tag(s) }
            }
          }
          if !e["series"].isEmpty {
            Picker("Değişiklik", selection: $scope) {
              ForEach(Scope.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
          }
          if e.kind != .category && !e.kind.finance { parent }
        }
        if e.money != nil { MoneyFields(e: $e) }
        if e.kind != .category { dates }
        if e.kind.scheduled || (e.kind == .movement && (e["loanParts"].isEmpty || repeating)) {
          recurrence
        }
        if e.kind.scheduled { planning }
        ExtraFields(e: $e)
        details
        if e.revision > 0 && e.id != UUID.stable("quick") {
          Button("Çöpe taşı", role: .destructive) {
            e.deleted = Date()
            commit()
          }
        }
      }.formStyle(.grouped).navigationTitle(e.kind.rawValue)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
          ToolbarItem(placement: .confirmationAction) {
            Button("Kaydet") { check() }.keyboardShortcut(.defaultAction).accessibilityIdentifier(
              "save")
          }
        }
    }
    #if os(macOS)
      .frame(minWidth: AppLayout.editor, minHeight: 570, idealHeight: 730)
    #endif
    .quickLookPreview($preview)
    .confirmationDialog(conflict, isPresented: $confirm, titleVisibility: .visible) {
      Button("Bu haliyle kaydet") { commit() }
      Button("Vazgeç", role: .cancel) {}
    }
    .fileImporter(isPresented: $picking, allowedContentTypes: [.pdf, .image, .plainText, .data]) {
      result in
      do {
        let url = try result.get()
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) <= 25_000_000 else {
          throw Problem("Dosya sınırı 25 MB.")
        }
        let id = UUID()
        files = [id: try Data(contentsOf: url, options: .mappedIfSafe)]
        e.attachment = id
        e["filename"] = url.lastPathComponent
      } catch { book.message = error.localizedDescription }
    }
  }
  func status(_ s: Status) -> String {
    if e.kind == .movement { return s == .started ? "Bekliyor" : s.rawValue }
    if e.kind == .category && s == .done { return "Arşivlendi" }
    return s.rawValue
  }
  var parent: some View {
    Picker("Bağlantı", selection: $e.parent) {
      Text("Yok").tag(UUID?.none)
      ForEach(
        book.items.filter {
          $0.id != e.id && !$0.kind.finance
            && [
              .course, .chapter, .project, .subject, .program, .routine, .exercise, .workout,
              .study, .task, .mock, .exam, .assignment,
            ].contains($0.kind)
        }
      ) { x in Text(x.title).tag(Optional(x.id)) }
    }
  }
  func optionalDate(_ title: String, _ binding: Binding<Date?>, _ initial: Date) -> some View {
    Group {
      Toggle(
        title,
        isOn: Binding(
          get: { binding.wrappedValue != nil }, set: { binding.wrappedValue = $0 ? initial : nil }))
      if binding.wrappedValue != nil {
        DatePicker(
          title,
          selection: Binding(
            get: { binding.wrappedValue ?? initial }, set: { binding.wrappedValue = $0 }),
          displayedComponents: e.allDay ? [.date] : [.date, .hourAndMinute])
      }
    }
  }
  var dates: some View {
    Section("Zaman") {
      if !e.kind.finance { Toggle("Tüm gün", isOn: $e.allDay) }
      if e.kind == .focus {
        Toggle(
          "Çalışma süresine kat",
          isOn: Binding(get: { e["study"] == "1" }, set: { e["study"] = $0 ? "1" : "" }))
      }
      if e.kind == .statement {
        DatePicker(
          "Hesap kesim tarihi", selection: Binding(get: { e.start ?? .now }, set: { e.start = $0 }),
          displayedComponents: .date)
        if let due = e.deadline {
          DatePicker(
            "Son ödeme tarihi",
            selection: Binding(get: { e.deadline ?? due }, set: { e.deadline = $0 }),
            displayedComponents: .date)
        } else {
          Button("Son ödeme tarihi seç") { e.deadline = e.start ?? Date() }
        }
      } else if e.kind == .movement && !e["loanParts"].isEmpty {
        DatePicker(
          "İlk taksit tarihi",
          selection: Binding(get: { e.start ?? Date() }, set: { e.start = $0 }),
          displayedComponents: .date)
      } else if e.kind == .account && e.start != nil {
        DatePicker(
          "Açılış tarihi", selection: Binding(get: { e.start ?? Date() }, set: { e.start = $0 }),
          displayedComponents: .date)
        if e.deadline != nil || e.money?.type == .due || e.money?.type == .debt {
          optionalDate("Vade", $e.deadline, e.start ?? Date())
        }
      } else {
        optionalDate(e.kind == .account ? "Açılış tarihi" : "Başlangıç", $e.start, Date())
        if let s = e.start { optionalDate("Bitiş", $e.end, s.addingTimeInterval(3600)) }
        optionalDate("Son tarih", $e.deadline, e.start ?? Date())
      }
      if !e.kind.finance {
        Picker("Saat dilimi", selection: $e.zone) {
          Text("Otomatik").tag("")
          ForEach(TimeZone.knownTimeZoneIdentifiers, id: \.self) { Text($0).tag($0) }
        }
        TextField("Planlanan dakika", value: $e.estimate, format: .number)
        TextField("Gerçek dakika", value: $e.actual, format: .number)
        Stepper("Öncelik \(e.priority)", value: $e.priority, in: 1...5)
        Stepper("İlerleme %\(e.progress)", value: $e.progress, in: 0...100, step: 5)
        Toggle("Puan dışında", isOn: $e.excluded)
      }
    }.environment(\.timeZone, TimeZone(identifier: e.zone) ?? Calendar.book.timeZone)
  }
  var recurrence: some View {
    Section {
      Toggle("Tekrarla", isOn: $repeating)
      if repeating {
        Picker("Sıklık", selection: $rule.frequency) {
          ForEach(Frequency.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        Stepper("Her \(rule.interval) birimde", value: $rule.interval, in: 1...999)
        if rule.frequency == .week {
          HStack {
            ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { i in
              Button(Calendar.book.shortWeekdaySymbols[i - 1]) {
                if !rule.days.insert(i).inserted { rule.days.remove(i) }
              }.foregroundStyle(rule.days.contains(i) ? Color.accentColor : .secondary)
            }
          }.buttonStyle(.borderless)
        }
        optionalDate("Son tekrar", $rule.until, Calendar.book.day(e.start ?? Date(), 30))
        Toggle(
          "Adet sınırı",
          isOn: Binding(get: { rule.count != nil }, set: { rule.count = $0 ? 10 : nil }))
        if let n = rule.count {
          Stepper("\(n) kez", value: Binding(get: { n }, set: { rule.count = $0 }), in: 1...10000)
        }
      }
    }
  }
  var planning: some View {
    Section("Planlama") {
      TextField("Konum", text: $e["place"])
      TextField("Hatırlatma (dakika önce)", text: $e["reminder"])
      if (!repeating || !e["series"].isEmpty && scope == .one) && e.source != "EventKit" {
        Toggle(
          "Apple Takvim’e aktar",
          isOn: Binding(get: { e["export"] == "1" }, set: { e["export"] = $0 ? "1" : "" }))
      }
      Toggle("Ek telafi süresine izin ver", isOn: $catchUp)
      Button("Uygun saatleri bul") {
        let start = max(Date(), e.start ?? Date())
        let p = book.planner
        let list = book.between(p.c.day(start), p.c.day(start, 15))
        options = p.options(e, list, from: start, catchUp: catchUp)
        pieces = options.isEmpty ? p.split(e, list, from: start) : []
        if options.isEmpty && pieces.isEmpty { book.message = "14 gün içinde uygun saat yok." }
      }
      ForEach(options, id: \.self) { d in
        Button(d.short + " " + d.clock) {
          let n = e.duration
          e.start = d
          e.end = d.addingTimeInterval(Double(n) * 60)
        }
      }
      if pieces.count == 2 && e["series"].isEmpty && !repeating {
        ForEach(pieces) { x in Text(x.start!.short + " " + x.start!.clock + " · \(x.duration) dk") }
        Button("İki parçaya böl ve kaydet") { book.save(pieces, after: { dismiss() }) }
      }
    }
  }
  var details: some View {
    Section("Ayrıntılar") {
      TextField("Bağlantı adresi", text: $e.link)
      TextField("Açıklama", text: $e["description"], axis: .vertical)
      TextField("Notlar", text: $e.notes, axis: .vertical).lineLimit(3...12)
      ForEach($e.checks) { $check in
        HStack {
          Toggle(check.title, isOn: $check.done)
          Button("Kaldır") { e.checks.removeAll { $0.id == check.id } }
        }
      }
      HStack {
        TextField("Alt görev veya belge", text: $sub)
        Button("Ekle") {
          e.checks.append(Check(title: sub))
          sub = ""
        }.disabled(sub.isEmpty)
      }
      Button("Dosya iliştir") { picking = true }
      if let id = e.attachment {
        Button(e["filename"]) {
          Task {
            do {
              let data: Data
              if let file = files[id] {
                data = file
              } else if let store = book.store {
                data = try await store.file(id)
              } else {
                return
              }
              let url = FileManager.default.temporaryDirectory.appendingPathComponent(
                id.uuidString + "-" + (e["filename"] as NSString).lastPathComponent)
              try data.write(to: url, options: .atomic)
              preview = url
            } catch { book.message = error.localizedDescription }
          }
        }
      }
    }
  }
  func check() {
    e.rule = repeating ? rule : nil
    if e.start == nil { e.end = nil }
    if e.kind == .account, let m = e.money {
      if e.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        e.title =
          m.type == .debt && !e["loanType"].isEmpty ? e["loanType"] + " kredisi" : m.type.rawValue
      }
      if m.type != .card && e["network"].isEmpty { e["last4"] = "" }
    }
    if e.kind == .statement && e.start == nil { e.start = Calendar.book.day(.now) }
    if e.kind == .statement && e.title.isEmpty { e.title = "Kart ekstresi" }
    if e.kind == .movement, var m = e.money {
      if !m.action.paired && !(m.action == .purchase && !e["parts"].isEmpty) { m.other = nil }
      if ![Action.save, .withdraw].contains(m.action) { m.goal = nil }
      e.money = m
    }
    if e.allDay, let s = e.start {
      var c = Calendar.book
      if let zone = TimeZone(identifier: e.zone) { c.timeZone = zone }
      e.start = c.day(s)
      e.end = max(c.day(s, 1), c.day(e.end ?? s))
    }
    if let s = e.start, e.kind.scheduled {
      let c = Calendar.book
      let errors = book.planner.conflicts(
        e, book.between(c.day(s), c.day(e.finish ?? s, 1)), catchUp: catchUp)
      if !errors.isEmpty {
        conflict =
          "Çakışma • " + errors.joined(separator: ", ")
          + " · Planlama bölümünden alternatif seçebilirsiniz."
        confirm = true
        return
      }
    }
    commit()
  }
  func commit() {
    if e.kind == .movement && e.status == .done && (e.start ?? Date.distantPast) > Date()
      && e.deleted == nil
    {
      book.message = "Gelecek tarihli işlemi planlandı veya bekliyor olarak kaydedin."
      return
    }
    if e.kind == .program, book.snapshot.rows[e.id]?["stage"] != e["stage"] {
      e["history"] += "\n" + Date().short + " " + e["stage"]
    }
    do {
      var changes = book.changes(e, scope)
      if e.kind == .movement && e.revision == 0 && e["series"].isEmpty {
        changes = try Ledger.paymentPlan(e)
      }
      book.save(changes, files: files, after: { dismiss() })
    } catch { book.message = error.localizedDescription }
  }
}
