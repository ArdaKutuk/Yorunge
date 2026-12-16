import SwiftUI

struct Dashboard: View {
  @EnvironmentObject var book: BookModel
  @Environment(\.dynamicTypeSize) var typeSize
  @AppStorage("displayName") private var name = ""
  @State private var picking = false
  @State private var reviewing = false
  @State private var dismissUntil = Date.distantPast
  @State private var note = ""
  @State private var pending: Task<Void, Never>?
  let c = Calendar.book
  var noteID: UUID { .stable("quick") }
  var body: some View {
    let d = c.day(book.date)
    let rows = book.day(d)
    let gettingStarted = book.items.allSatisfy { $0.id == noteID }
    let stats = Metrics(book.items, d, c.day(d, 1))
    GeometryReader { g in
      let wide = g.size.width >= 730 && !typeSize.isAccessibilitySize
      let pad: CGFloat = wide ? 26 : 16
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          header(d, rows, g.size.width - 2 * pad < 590)
          week(d, g.size.width < 510)
          let columns =
            wide
            ? AnyLayout(HStackLayout(alignment: .top, spacing: 20))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
          columns {
            VStack(spacing: 16) {
              if gettingStarted {
                firstSteps
              } else {
                flow(d, rows)
                if dismissUntil < Date() { review(d, stats) }
              }
            }.frame(maxWidth: .infinity)
            VStack(spacing: 16) {
              if !gettingStarted
                && (book.isVisible(.education) || book.isVisible(.language) || stats.planned > 0
                  || stats.actual > 0)
              {
                study(rows, stats)
              }
              quickNote
              upcoming(d)
              if book.isVisible(.finance) && book.items.contains(where: { $0.kind == .account }) {
                VStack(alignment: .leading, spacing: 10) { FinanceSummary() }.paper()
              }
            }.frame(width: wide ? min(336, g.size.width * 0.34) : nil)
          }
        }.padding(pad).frame(maxWidth: 1290).frame(maxWidth: .infinity)
      }.background(AppColors.canvas)
    }.foregroundStyle(AppColors.ink)
      .onAppear { note = book.snapshot.rows[noteID]?.notes ?? "" }
      .onDisappear {
        pending?.cancel()
        persist()
      }
  }
  func greeting(_ now: Date) -> String {
    let words: String
    switch c.component(.hour, from: now) {
    case 5..<12: words = "Günaydın"
    case 12..<18: words = "İyi günler"
    case 18..<23: words = "İyi akşamlar"
    default: words = "İyi geceler"
    }
    let person = name.trimmingCharacters(in: .whitespacesAndNewlines)
    return words + (person.isEmpty ? "." : ", \(person).")
  }
  func header(_ d: Date, _ rows: [Entry], _ compact: Bool) -> some View {
    let tasks = rows.filter { $0.kind.scored }
    let done = tasks.filter(\.done).count
    let today = c.isDateInToday(d)
    return VStack(alignment: .leading, spacing: compact ? 12 : 15) {
      Button {
        picking.toggle()
      } label: {
        HStack(spacing: 7) {
          Image(systemName: "calendar")
          Text(d.label("d MMMM yyyy · EEEE").uppercased(with: Locale(identifier: "tr_TR")))
            .tracking(compact ? 0.4 : 1.5)
          Image(systemName: "chevron.down")
        }.font(.system(size: compact ? 10 : 11, weight: .semibold))
          .foregroundStyle(Color(red: 0.82, green: 0.76, blue: 1)).padding(.vertical, 5)
      }.buttonStyle(.plain).popover(isPresented: $picking) {
        DatePicker("Tarih", selection: $book.date, displayedComponents: .date)
          .datePickerStyle(.graphical).labelsHidden().padding().frame(minWidth: 300)
          .onChange(of: book.date) { _, _ in picking = false }.presentationCompactAdaptation(
            .popover)
      }
      VStack(alignment: .leading, spacing: 8) {
        TimelineView(.periodic(from: .now, by: 60)) { time in
          Text(today ? greeting(time.date) : d.label("d MMMM"))
            .font(AppTypography.heading(compact ? 28 : 42)).tracking(compact ? -0.9 : -1.6)
            .lineLimit(1).minimumScaleFactor(0.65)
        }
        HStack(spacing: 9) {
          if !tasks.isEmpty {
            Capsule().fill(.white.opacity(0.25))
              .overlay(alignment: .leading) {
                GeometryReader { bar in
                  Capsule().fill(
                    LinearGradient(
                      colors: [.purple, .pink], startPoint: .leading, endPoint: .trailing)
                  )
                  .frame(width: bar.size.width * CGFloat(done) / CGFloat(tasks.count))
                }
              }.frame(width: compact ? 47 : 78, height: 5).accessibilityHidden(true)
            Text("\(done) / \(tasks.count) tamamlandı")
          } else {
            Text(rows.isEmpty ? "Günün planı henüz boş." : "\(rows.count) kayıt")
          }
        }.font(.callout.weight(.medium)).foregroundStyle(.white.opacity(0.85))
      }
      HStack(spacing: 10) {
        Menu {
          Button("Görev") { book.new(.task, book.date) }
          Button("Etkinlik") { book.new(.event, book.date) }
          Button("Not") { book.new(.note) }
          if book.isVisible(.finance) {
            Button("Gider") { book.new(.movement) }
            Button("Gelir") { book.new(.movement, action: .income) }
          }
        } label: {
          HStack(spacing: 6) {
            Image(systemName: "plus")
            Text("Yeni ekle")
          }.foregroundStyle(Color(red: 0.12, green: 0.07, blue: 0.24))
            .padding(.horizontal, 16).frame(height: 36).background(.white, in: Capsule())
        }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
          .accessibilityLabel("Hızlı ekle")
        Button {
          if today { book.page = .focus } else { book.date = Date() }
        } label: {
          HStack(spacing: 6) {
            Image(systemName: today ? "timer" : "arrow.uturn.backward")
            Text(today ? (book.session == nil ? "Odaklan" : "Odağa dön") : "Bugün")
          }.padding(.horizontal, 16).frame(height: 36)
            .background(.white.opacity(0.12), in: Capsule())
            .overlay { Capsule().strokeBorder(.white.opacity(0.25)) }
        }.buttonStyle(.plain)
      }.font(.callout.weight(.semibold)).padding(.top, 5)
    }.foregroundStyle(.white)
      .padding(.leading, compact ? 18 : 30).padding(.trailing, compact ? 12 : 25)
      .padding(.vertical, compact ? 17 : 23)
      .frame(maxWidth: .infinity, minHeight: compact ? 190 : 218, alignment: .leading)
      .background { OrbitSky() }
      .clipShape(RoundedRectangle(cornerRadius: 25, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 25, style: .continuous).strokeBorder(.white.opacity(0.14))
      }
  }
  func week(_ d: Date, _ compact: Bool) -> some View {
    let first = c.dateInterval(of: .weekOfYear, for: d)!.start
    return HStack(spacing: compact ? 1 : 7) {
      arrow(-7)
      ForEach(0..<7, id: \.self) { i in
        let date = c.day(first, i)
        let list = book.day(date).filter { $0.kind.scored }
        let done = list.filter(\.done).count
        let selected = date == d
        Button {
          book.date = date
        } label: {
          let cell =
            compact ? AnyLayout(VStackLayout(spacing: 3)) : AnyLayout(HStackLayout(spacing: 7))
          VStack(spacing: 4) {
            cell {
              Text(date.label("EEE")).font(.caption.weight(.medium))
              Text(date.label("d")).font(
                .system(size: compact ? 16 : 18, weight: .bold, design: .rounded))
            }
            HStack(spacing: 3) {
              if list.isEmpty { Color.clear.frame(width: 4, height: 5) }
              ForEach(list.prefix(6)) { x in
                Circle().fill(
                  x.done ? Color.green : selected ? Color.white : AppColors.color(x, book.items)
                ).frame(width: 4.5, height: 4.5)
              }
            }
          }.foregroundStyle(selected ? Color.white : AppColors.ink).frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(
              selected ? AppColors.binding : c.isDateInToday(date) ? AppColors.margin : .clear,
              in: RoundedRectangle(cornerRadius: 12)
            )
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(
          date.label("d MMMM EEEE") + ", \(list.count) görev, \(done) tamamlandı"
        )
        .accessibilityAddTraits(selected ? .isSelected : []).help(
          "\(done) / \(list.count) tamamlandı")
      }
      arrow(7)
    }.paper(padding: 5)
  }
  func arrow(_ count: Int) -> some View {
    Button {
      book.date = c.dateByAddingDays(count, to: book.date)
    } label: {
      Image(systemName: count < 0 ? "chevron.left" : "chevron.right").font(.callout.weight(.medium))
        .frame(width: 21, height: 35).contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityLabel(count < 0 ? "Önceki hafta" : "Sonraki hafta")
  }
  var firstSteps: some View {
    VStack(alignment: .leading, spacing: 15) {
      Text("Nereden başlayalım?").font(AppTypography.heading(22))
      Button {
        book.new(.task, book.date)
      } label: {
        StartRow(
          icon: "checkmark.circle", title: "İlk görevini ekle",
          detail: "Seçili gün için bir plan yap.", color: AppColors.accent)
      }.buttonStyle(.plain)
      NavigationLink {
        ModulePicker()
      } label: {
        StartRow(
          icon: "square.grid.2x2", title: "Bölümleri seç",
          detail: "Kurslar, spor, finans ve diğerleri.", color: AppColors.orange)
      }.buttonStyle(.plain)
      NavigationLink {
        ImportPlan()
      } label: {
        StartRow(
          icon: "square.and.arrow.down", title: "Planını içe aktar",
          detail: "Bir JSON dosyasındaki kayıtları incele.", color: .blue)
      }.buttonStyle(.plain)
    }.paper()
  }
  func flow(_ day: Date, _ rows: [Entry]) -> some View {
    let tasks = rows.filter { $0.kind.scored }
    return VStack(alignment: .leading, spacing: 11) {
      HStack {
        Text("Günün akışı").font(AppTypography.heading(22))
        Spacer()
        if !tasks.isEmpty {
          Text("\(tasks.filter(\.open).count) açık").font(.callout.weight(.medium))
            .foregroundStyle(AppColors.accent).padding(.horizontal, 10).padding(.vertical, 5)
            .background(AppColors.accent.opacity(0.12), in: Capsule())
        }
      }
      TimelineView(.periodic(from: .now, by: 60)) { time in
        let next = rows.first { ($0.date ?? .distantPast) > time.date }?.id
        VStack(alignment: .leading, spacing: 5) {
          ForEach(rows) { e in
            if c.isDateInToday(day), next == e.id { indicator(time.date) }
            ItemRow(e: e, now: time.date, showDate: false)
          }
          if c.isDateInToday(day), next == nil { indicator(time.date) }
        }
      }
      if rows.isEmpty {
        Text("Bu gün için bir plan yok.").foregroundStyle(AppColors.muted)
        Button("Etkinlik ekle") { book.new(.event, book.date) }
      }
    }.paper()
  }
  func indicator(_ date: Date) -> some View {
    HStack(spacing: 6) {
      Text(date.clock).font(.caption.monospacedDigit().weight(.semibold)).frame(
        minWidth: 44, alignment: .trailing)
      Circle().frame(width: 6, height: 6)
      Rectangle().frame(height: 1)
    }.foregroundStyle(AppColors.orange)
  }
  func study(_ rows: [Entry], _ stats: Metrics) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text("Çalışma ritmi").font(AppTypography.heading(19))
        Spacer()
        Image(systemName: "waveform.path.ecg").foregroundStyle(AppColors.accent).font(.title2)
      }
      HStack(spacing: 16) {
        let fraction = stats.planned > 0 ? min(1, Double(stats.actual) / Double(stats.planned)) : 0
        ZStack {
          Circle().stroke(AppColors.accent.opacity(0.17), lineWidth: 7)
          Circle().stroke(
            AppColors.accent.opacity(0.55), style: StrokeStyle(lineWidth: 3, dash: [1, 5])
          ).padding(-6)
          Circle().trim(from: 0, to: fraction).stroke(
            AngularGradient(colors: [.indigo, .purple, .pink], center: .center),
            style: StrokeStyle(lineWidth: 7, lineCap: .round)
          ).rotationEffect(.degrees(-90))
          VStack(spacing: 0) {
            Text("\(stats.actual)").font(.system(size: 22, weight: .semibold, design: .rounded))
            Text("dk").font(.caption).foregroundStyle(AppColors.muted)
          }
        }.frame(width: 74, height: 74).padding(5).accessibilityElement(children: .ignore)
          .accessibilityLabel(
            "Çalışılan \(stats.actual) dakika")
        VStack(spacing: 8) {
          AppComponents.metric("Plan", "\(stats.planned) dk")
          AppComponents.metric("Kalan", "\(max(0,stats.planned-stats.actual)) dk")
        }.font(.callout)
      }
      if let x = rows.first(where: { $0.kind == .study }) {
        Divider()
        Button {
          book.edit = x
        } label: {
          VStack(alignment: .leading, spacing: 6) {
            Text(x.title).font(.headline)
            Text(x.notes.components(separatedBy: "\n\n").first ?? x.notes).font(.callout)
              .foregroundStyle(AppColors.muted).lineLimit(4).fixedSize(
                horizontal: false, vertical: true)
          }.frame(maxWidth: .infinity, alignment: .leading)
        }.buttonStyle(.plain)
        if let parent = x.parent,
          let value = Study.progress(book.items.filter { $0.parent == parent && $0.kind == .study })
        {
          ProgressView("Bölüm  %\(value)", value: Double(value), total: 100).font(.caption)
        }
      }
      ForEach(rows.filter { $0.kind == .workout }) { x in
        NavigationLink(x.title + " · " + x.status.rawValue) { Workout(session: x) }
      }
    }.paper()
  }
  var quickNote: some View {
    VStack(alignment: .leading, spacing: 11) {
      HStack {
        Image(systemName: "square.and.pencil")
        Text("Hızlı not").font(AppTypography.heading(18))
        Spacer()
        if !note.isEmpty { Button("Temizle") { note = "" }.buttonStyle(.plain).font(.caption) }
      }
      TextField("Bir şeyler yaz…", text: $note, axis: .vertical).textFieldStyle(.plain).lineLimit(
        3...8
      ).onChange(of: note) { _, _ in
        pending?.cancel()
        pending = Task {
          try? await Task.sleep(for: .milliseconds(450))
          if !Task.isCancelled { persist() }
        }
      }
    }.paper(AppColors.note)
  }
  func persist() {
    var x = book.snapshot.rows[noteID] ?? Entry(id: noteID, kind: .note, title: "Hızlı not")
    if x.notes != note {
      x.notes = note
      book.save([x])
    }
  }
  @ViewBuilder func upcoming(_ d: Date) -> some View {
    let dates = book.schedule.filter {
      [.important, .exam, .program, .vacation].contains($0.kind) && ($0.date ?? .distantPast) >= d
    }.prefix(8)
    if !dates.isEmpty {
      VStack(alignment: .leading, spacing: 12) {
        Text("Yaklaşan tarihler").font(AppTypography.heading(18))
        ForEach(dates) { e in
          if let date = e.date {
            Button {
              book.edit = e
            } label: {
              HStack {
                Text(date.label("d MMM")).font(.callout.bold()).foregroundStyle(AppColors.accent)
                Text(e.title)
                Spacer()
                Text("\(c.dateComponents([.day],from:d,to:date).day ?? 0) gün").foregroundStyle(
                  AppColors.muted)
              }.contentShape(Rectangle())
            }.buttonStyle(.plain)
          }
        }
      }.paper()
    }
  }
  func review(_ d: Date, _ stats: Metrics) -> some View {
    DisclosureGroup(isExpanded: $reviewing) {
      VStack(alignment: .leading, spacing: 12) {
        Text(
          "\(stats.tasks.filter(\.done).count) tamamlandı · \(stats.tasks.filter(\.open).count) açık · \(stats.actual) dk çalışma"
        )
        ForEach(stats.tasks.filter { $0.open || $0.status == .delayed }) { ItemRow(e: $0) }
        Text("Yarın").bold()
        ForEach(book.day(c.day(d, 1))) { ItemRow(e: $0) }
        Button("Değerlendirme yaz") { book.new(.review, d) }
        Button("Bir saat ertele") { dismissUntil = Date().addingTimeInterval(3600) }
        Button("Bugün kapat") { dismissUntil = c.day(.now, 1) }
      }.padding(.top, 10)
    } label: {
      Label("Günü değerlendir", systemImage: "moon.stars").font(.headline)
    }.paper()
  }
}
struct Focus: View {
  @EnvironmentObject var book: BookModel
  @State var target: UUID?
  @State var title = "Odak"
  @State var notes = ""
  @AppStorage("duration") var duration = 25
  @AppStorage("short") var short = 5
  @AppStorage("long") var long = 15
  @State var pomodoro = true
  var body: some View {
    Form {
      TimelineView(.periodic(from: .now, by: 1)) { time in
        let session = book.session
        let elapsed = session.map { FocusClock.seconds($0, time.date) } ?? 0
        let total = (session?.estimate ?? (pomodoro ? duration : 0)) * 60
        let seconds = total > 0 ? max(0, total - elapsed) : elapsed
        let label = session == nil ? "ODAK" : session?["phase"] == "Mola" ? "MOLA" : "ODAK"
        VStack(alignment: .leading, spacing: 12) {
          Label(label, systemImage: "timer").font(.headline).tracking(2)
          Text(String(format: "%02d:%02d", seconds / 60, seconds % 60))
            .font(.system(size: 52, weight: .bold, design: .rounded).monospacedDigit())
            .lineLimit(1).minimumScaleFactor(0.6)
          if session != nil && total > 0 {
            ProgressView(value: Double(min(elapsed, total)), total: Double(total))
              .progressViewStyle(.linear).frame(maxWidth: 160).tint(.white)
          }
        }.foregroundStyle(.white).padding(22)
          .frame(maxWidth: .infinity, minHeight: 165, alignment: .leading)
          .background { OrbitSky() }.clipShape(RoundedRectangle(cornerRadius: 20))
      }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
      if let s = book.session {
        Section(s.title) {
          let rest = s["phase"] == "Mola"
          Button(s.running == nil ? "Sürdür" : "Duraklat") {
            var x = s
            if x.running == nil { x.running = Date() } else { FocusClock.pause(&x, Date()) }
            book.save([x])
          }
          TextField("Notlar", text: $notes).onAppear { notes = s.notes }.onSubmit {
            var y = s
            y.notes = notes
            book.save([y])
          }
          Button("Bitir") { finish(s, false) }
          if s.estimate > 0 { Button(rest ? "Yeni odak" : "Molaya geç") { finish(s, true) } }
          Button("İptal", role: .destructive) { book.mark(s, .cancelled) }
        }
      } else {
        Section("Yeni oturum") {
          TextField("Başlık", text: $title)
          Picker("Görev", selection: $target) {
            Text("Bağımsız").tag(UUID?.none)
            ForEach(book.items.filter { $0.kind.scored && $0.open }) {
              Text($0.title).tag(Optional($0.id))
            }
          }
          Toggle("Pomodoro", isOn: $pomodoro)
          if pomodoro {
            Stepper("Odak \(duration) dk", value: $duration, in: 1...180)
            Stepper("Kısa mola \(short) dk", value: $short, in: 1...60)
            Stepper("Uzun mola \(long) dk", value: $long, in: 1...90)
          }
          Button("Başlat") {
            var x = Entry(
              kind: .focus, title: title, parent: target, start: Date(),
              estimate: pomodoro ? duration : 0, status: .started, running: Date())
            x["topic"] = target.flatMap { book.snapshot.rows[$0] }?.category ?? ""
            x["study"] = target.flatMap { book.snapshot.rows[$0] }?.study == true ? "1" : ""
            book.save([x])
          }.buttonStyle(JournalAction())
        }
      }
      Section("Geçmiş") {
        Button("Elle süre gir") {
          var x = Entry(kind: .focus, title: "", start: Date(), status: .done)
          x["manual"] = "1"
          book.edit = x
        }
        ForEach(book.items.filter { $0.kind == .focus && !$0.open }.reversed()) { x in
          Button(x.title + " · \(x.actual) dk") {
            var copy = x
            copy["manual"] = "1"
            book.edit = copy
          }
        }
      }
    }.formStyle(.grouped)
  }
  func finish(_ s: Entry, _ next: Bool) {
    var x = s
    FocusClock.pause(&x, Date())
    x.end = Date()
    x.status = .done
    x.notes = notes
    x.actual = FocusClock.seconds(x, Date()) / 60
    var list = [x]
    if next {
      let rest = s["phase"] != "Mola"
      let n = (Int(s["round"]) ?? 0) + (rest ? 1 : 0)
      var y = Entry(
        kind: .focus, title: s.title, parent: s.parent, start: Date(),
        estimate: rest ? (n % 4 == 0 ? long : short) : duration, status: .started, running: Date())
      y["topic"] = rest ? "" : s.parent.flatMap { book.snapshot.rows[$0] }?.category ?? ""
      y["phase"] = rest ? "Mola" : "Odak"
      y["round"] = String(n)
      y["study"] = rest ? "" : s.parent.flatMap { book.snapshot.rows[$0] }?.study == true ? "1" : ""
      list.append(y)
    }
    book.save(list)
  }
}
