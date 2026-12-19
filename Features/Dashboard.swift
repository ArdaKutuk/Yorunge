import SwiftUI

enum BoardTab: String, CaseIterable {
  case day = "Gün"
  case week = "Hafta"
  case year = "Yıl"
  case map = "Harita"
  var icon: String {
    switch self {
    case .day: return "sun.max"
    case .week: return "calendar"
    case .year: return "chart.bar"
    case .map: return "point.3.connected.trianglepath.dotted"
    }
  }
}

struct Dashboard: View {
  @EnvironmentObject var book: BookModel
  @Environment(\.dynamicTypeSize) var typeSize
  @AppStorage("displayName") private var name = ""
  @State private var picking = false
  @State private var reviewing = false
  @State private var dismissUntil = Date.distantPast
  @State private var note = ""
  @State private var pending: Task<Void, Never>?
  @State var tab: BoardTab = .day
  @State private var editing: Entry?
  @State private var capturing = false
  @State private var draft = ""
  @State private var expanded = false
  let c = Calendar.book
  var noteID: UUID { .stable("quick") }
  var body: some View {
    let day = c.day(book.date)
    GeometryReader { geo in
      let width = min(1440, geo.size.width) - 36
      let wide = width >= 920 && !typeSize.isAccessibilitySize
      VStack(spacing: 0) {
        masthead(day, width < 690).frame(width: max(0, width)).padding(.vertical, 12)
        ScrollView {
          VStack(spacing: 12) {
            switch tab {
            case .day: today(day, book.day(day), wide, width)
            case .week:
              WeekBoard(day: day, compact: width < 740) {
                book.date = $0
                tab = .day
              }
            case .year, .map:
              YearBoard(day: day, map: tab == .map, compact: width < 670)
            }
          }.frame(width: max(0, width)).padding(.bottom, 16).frame(maxWidth: .infinity)
        }.id(tab)
      }.background(BoardBackdrop())
    }.foregroundStyle(AppColors.ink)
      .onAppear { note = book.snapshot.rows[noteID]?.notes ?? "" }
      .onDisappear {
        pending?.cancel()
        persist()
      }
      .onChange(of: book.date) { _, _ in expanded = false }
      .sheet(item: $editing) { entry in BoardEditor(entry: entry) }
      .sheet(isPresented: $capturing) { CaptureSheet(day: day, draft: $draft) }
  }
  func masthead(_ day: Date, _ compact: Bool) -> some View {
    let layout =
      compact ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 10))
    return layout {
      HStack(spacing: 9) {
        Menu {
          ForEach(book.navigationGroups, id: \.0) { group in
            Section(group.0) {
              ForEach(group.1) { p in Button(p.rawValue, systemImage: p.icon) { book.page = p } }
            }
          }
        } label: {
          HStack(spacing: 7) {
            OrbitMark()
            Text("YÖRÜNGE").font(.system(size: 14, weight: .heavy)).tracking(1.8)
            Image(systemName: "chevron.down").font(.caption)
          }
        }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
          .accessibilityLabel("Yörünge bölümleri").accessibilityIdentifier("sections")
        Spacer(minLength: 0)
        if compact { controls(day) }
      }.frame(maxWidth: .infinity)
      HStack(spacing: 2) {
        ForEach(BoardTab.allCases, id: \.self) { item in
          Button {
            tab = item
          } label: {
            HStack(spacing: 5) {
              Image(systemName: item.icon)
              Text(item.rawValue)
            }.font(.system(size: 12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
              .padding(.horizontal, compact ? 6 : 15).frame(
                maxWidth: compact ? .infinity : nil, minHeight: 32
              )
              .foregroundStyle(tab == item ? AppColors.canvas : AppColors.muted)
              .background(tab == item ? AppColors.ink : .clear, in: Capsule()).contentShape(
                Capsule())
          }.buttonStyle(.plain).accessibilityAddTraits(tab == item ? .isSelected : [])
        }
      }.fixedSize(horizontal: !compact, vertical: true).padding(4).background(
        AppColors.sheet, in: Capsule()
      ).overlay { Capsule().strokeBorder(AppColors.rule) }
      if !compact {
        HStack {
          Spacer(minLength: 0)
          controls(day)
        }.frame(maxWidth: .infinity)
      }
    }.padding(.bottom, 2)
  }
  func controls(_ d: Date) -> some View {
    HStack(spacing: 8) {
      if !c.isDateInToday(d) {
        Button("Bugün") {
          book.date = .now
          tab = .day
        }.buttonStyle(BoardButton())
      } else {
        TimelineView(.periodic(from: .now, by: 60)) { t in
          Text(t.date.clock).font(.system(size: 15, weight: .semibold).monospacedDigit())
        }
      }
      #if os(macOS)
        Button {
          book.new(.task)
        } label: {
          Image(systemName: "plus").frame(width: 33, height: 33).background(
            AppColors.chip, in: Circle())
        }.buttonStyle(.plain).accessibilityLabel("Görev ekle").accessibilityIdentifier("newTask")
      #endif
      Button {
        editing = book.profile
      } label: {
        Image(systemName: "slider.horizontal.3").frame(width: 33, height: 33)
          .background(AppColors.chip, in: Circle())
      }.buttonStyle(.plain).accessibilityLabel("Panoyu düzenle").help(
        "Alışkanlıklar ve günlük hedefler")
    }
  }
  @ViewBuilder func today(_ day: Date, _ rows: [Entry], _ wide: Bool, _ width: CGFloat) -> some View
  {
    let log = book.daily(day)
    let year = book.annual(day)
    let left = (width - 24) * 0.36
    let stats = Metrics(book.items, day, c.day(day, 1))
    let compact = width < 560 || typeSize.isAccessibilitySize
    let split =
      compact
      ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
    if wide {
      HStack(spacing: 12) {
        dateTile(day, rows).frame(width: left)
        capture(day)
        priorities(rows, log).frame(width: (width - 24) * 0.27)
      }.fixedSize(horizontal: false, vertical: true)
      HStack(alignment: .top, spacing: 12) {
        agenda(day, rows).frame(width: left)
        DailyTrackers(day: day, log: log, compact: false).fixedSize(
          horizontal: false, vertical: expanded)
      }.fixedSize(horizontal: false, vertical: true)
    } else {
      dateTile(day, rows)
      split {
        capture(day)
        priorities(rows, log)
      }.fixedSize(horizontal: false, vertical: true)
      agenda(day, rows)
      DailyTrackers(day: day, log: log, compact: compact)
    }
    split {
      StreakTile(day: day).frame(width: wide ? left : nil)
      reflection(day, log)
      vision(year, day)
    }.fixedSize(horizontal: false, vertical: true)
    split {
      VStack(spacing: 12) {
        if book.isVisible(.education) || book.isVisible(.language) || stats.planned > 0
          || stats.actual > 0
        {
          study(rows, stats)
        }
        if dismissUntil < Date() { review(day, stats) }
        upcoming(day)
      }
      VStack(spacing: 12) {
        quickNote
        if book.isVisible(.finance) && book.items.contains(where: { $0.kind == .account }) {
          VStack(alignment: .leading, spacing: 10) { FinanceSummary() }.paper()
        }
      }
    }
  }
  func dateTile(_ d: Date, _ rows: [Entry]) -> some View {
    let tasks = rows.filter { $0.kind.scored && ($0.done || $0.open) }
    let done = tasks.filter(\.done).count
    let year = c.dateInterval(of: .year, for: d)!
    let days = c.dateComponents([.day], from: year.start, to: year.end).day ?? 365
    let passed = c.ordinality(of: .day, in: .year, for: d) ?? 1
    return VStack(alignment: .leading, spacing: 8) {
      HStack {
        Button {
          picking.toggle()
        } label: {
          HStack {
            Text(d.label("EEEE").uppercased(with: c.locale)).tracking(1.8)
            Image(systemName: "chevron.down")
          }.font(.system(size: 11, weight: .bold))
        }.buttonStyle(.plain).popover(isPresented: $picking) {
          DatePicker("Tarih", selection: $book.date, displayedComponents: .date)
            .datePickerStyle(.graphical).labelsHidden().padding().frame(minWidth: 300)
            .onChange(of: book.date) { _, _ in picking = false }
        }
        Spacer()
        ForEach([-1, 1], id: \.self) { step in
          Button {
            book.date = c.dateByAddingDays(step, to: book.date)
          } label: {
            Image(systemName: step == -1 ? "chevron.left" : "chevron.right").font(.caption.bold())
              .frame(width: 27, height: 27).background(AppColors.deep.opacity(0.09), in: Circle())
          }.buttonStyle(.plain).accessibilityLabel(step == -1 ? "Önceki gün" : "Sonraki gün")
        }
      }
      HStack(spacing: 10) {
        Text(d.label("d MMM").uppercased(with: c.locale)).font(.impact(63)).lineLimit(1)
          .minimumScaleFactor(0.55)
        Spacer(minLength: 0)
        ZStack {
          BoardRing(value: done, maximum: tasks.count, color: AppColors.deep)
          VStack(spacing: 0) {
            Text("\(done)/\(tasks.count)").font(.impact(20))
            Text("GÖREV").font(.system(size: 8, weight: .bold))
          }
        }.frame(width: 60, height: 60)
      }
      HStack {
        Text(c.isDateInToday(d) ? greeting(.now) : d.label("MMMM yyyy"))
        Spacer()
        Text("\(passed) / \(days)").monospacedDigit()
      }.font(.system(size: 12, weight: .semibold)).lineLimit(1)
      ThinBar(value: passed, maximum: days, color: AppColors.deep)
    }.padding(.horizontal, 19).padding(.vertical, 15).frame(
      maxWidth: .infinity, maxHeight: .infinity
    )
    .foregroundStyle(AppColors.deep)
    .background(
      LinearGradient(
        colors: [
          Color(red: 0.86, green: 1, blue: 0.68), Color(red: 0.52, green: 0.88, blue: 0.66),
          Color(red: 0.37, green: 0.74, blue: 0.59),
        ], startPoint: .topLeading, endPoint: .bottomTrailing)
    )
    .clipShape(RoundedRectangle(cornerRadius: 17))
  }
  func capture(_ day: Date) -> some View {
    BoardTile("Aklımdakiler", "text.bubble", day.label("d MMM")) {
      TextField("09:30 Sunumu hazırla\nKitap oku", text: $draft, axis: .vertical)
        .textFieldStyle(.plain).lineLimit(2...4).padding(11)
        .background(AppColors.chip.opacity(0.68), in: RoundedRectangle(cornerRadius: 10))
      Spacer(minLength: 0)
      HStack {
        Text("Her satır bir görev").font(.caption).foregroundStyle(AppColors.muted)
        Spacer(minLength: 0)
        Button("Planla") { capturing = true }.buttonStyle(BoardButton(primary: true))
      }
    }
  }
  func priorities(_ rows: [Entry], _ log: Entry) -> some View {
    let energy = log.count("energy")
    let top = Board.priorities(rows, energy: energy)
    return BoardTile(
      "İlk üç", "scope", energy == 0 || energy == 3 ? "" : energy < 3 ? "Kısa işler" : "Uzun işler"
    ) {
      ForEach(0..<3, id: \.self) { i in
        if top.indices.contains(i) {
          task(top[i], false)
        } else {
          Button {
            book.new(.task, book.date)
            book.edit?.priority = 5
          } label: {
            HStack {
              Image(systemName: "plus.circle").font(.title3)
              Text("Öncelik ekle")
            }
            .foregroundStyle(AppColors.muted).frame(minHeight: 25)
          }.buttonStyle(.plain)
        }
      }
    }
  }
  func task(_ e: Entry, _ time: Bool) -> some View {
    HStack(spacing: 9) {
      if time {
        Text(e.allDay ? "Gün" : e.date?.clock ?? "").font(
          .system(size: 12, weight: .semibold).monospacedDigit()
        )
        .foregroundStyle(AppColors.muted).frame(minWidth: 43, alignment: .leading)
        Capsule().fill(AppColors.color(e, book.items)).frame(width: 3, height: 24)
      }
      if !time { check(e) }
      Button {
        book.edit = e
      } label: {
        VStack(alignment: .leading, spacing: 3) {
          Text(e.title).font(.system(size: 13, weight: .semibold)).lineLimit(time ? 2 : 1)
            .strikethrough(e.done)
          if time {
            Text(
              [
                e.category.isEmpty ? e.kind.rawValue : e.category,
                e.allDay ? "" : "\(e.duration) dk",
                !e.open ? e.status.rawValue : "",
              ].filter { !$0.isEmpty }.joined(separator: "  ·  ")
            )
            .font(.caption).foregroundStyle(AppColors.muted).lineLimit(1)
          }
        }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
      }.buttonStyle(.plain).opacity(e.done ? 0.58 : 1)
      if time, let url = URL(string: e.link), ["https", "http"].contains(url.scheme) {
        Link(destination: url) { Image(systemName: "arrow.up.right") }.accessibilityLabel(
          "Kaynağı aç")
      }
      if time && e.kind.scored { check(e) }
    }.frame(minHeight: time ? 39 : 25)
  }
  func check(_ e: Entry) -> some View {
    Button {
      book.mark(e, e.done ? .planned : .done)
    } label: {
      RoundMark(done: e.done)
    }
    .buttonStyle(.plain).accessibilityLabel(e.title + (e.done ? " yeniden aç" : " tamamla"))
  }
  func agenda(_ day: Date, _ rows: [Entry]) -> some View {
    BoardTile("Günün akışı", "calendar.day.timeline.left", "\(rows.count) kayıt") {
      if rows.count < 4 {
        HStack(spacing: 3) {
          ForEach(Board.week(day), id: \.self) { date in
            Button {
              book.date = date
            } label: {
              VStack(spacing: 5) {
                Text(date.label("EEEEE")).font(.caption)
                Text(date.label("d")).font(.headline)
              }.padding(.vertical, 8).frame(maxWidth: .infinity)
                .foregroundStyle(date == day ? AppColors.canvas : AppColors.ink)
                .background(
                  date == day ? AppColors.accent : AppColors.chip,
                  in: RoundedRectangle(cornerRadius: 10))
            }.buttonStyle(.plain).accessibilityLabel(date.label("d MMMM EEEE"))
          }
        }
      }
      if rows.isEmpty {
        VStack(alignment: .leading, spacing: 12) {
          Text("Bugünü nasıl geçirmek istersin?").font(.title3.bold())
          Button("İlk görevi ekle") { book.new(.task, book.date) }.buttonStyle(
            BoardButton(primary: true))
          if book.items.allSatisfy({ $0.id == noteID }) {
            NavigationLink("Bölümleri seç") { ModulePicker() }
            NavigationLink("Planını içe aktar") { ImportPlan() }
          }
        }.padding(.vertical, 9)
      }
      ForEach(rows.prefix(expanded ? rows.count : 5)) { e in
        task(e, true)
        Divider()
      }
      if rows.count > 5 {
        Button(expanded ? "Daha az göster" : "Diğer \(rows.count-5) kaydı göster") {
          expanded.toggle()
        }.buttonStyle(.plain).foregroundStyle(AppColors.accent)
      }
      Spacer(minLength: 0)
      HStack {
        Menu {
          Button("Görev") { book.new(.task, book.date) }
          Button("Etkinlik") { book.new(.event, book.date) }
          Button("Not") { book.new(.note) }
          if book.isVisible(.finance) {
            Button("Gider") { book.new(.movement) }
            Button("Gelir") { book.new(.movement, action: .income) }
          }
        } label: {
          Label("Yeni ekle", systemImage: "plus")
        }.menuStyle(.button).buttonStyle(BoardButton())
        Spacer()
        Button("Takvim ↗") { book.page = .calendar }.buttonStyle(BoardButton())
      }
    }
  }
  func reflection(_ day: Date, _ log: Entry) -> some View {
    let previous = (1...7).compactMap { n -> Entry? in
      let row = book.journal[Board.key(c.day(day, -n))]
      return row?.notes.isEmpty == false ? row : nil
    }
    return BoardTile("Günde bir satır", "square.and.pencil") {
      Button {
        editing = log
      } label: {
        Text(log.notes.isEmpty ? "Bugünden ne hatırlamak istersin?" : log.notes)
          .frame(maxWidth: .infinity, alignment: .leading).lineLimit(3).padding(10)
          .background(AppColors.chip, in: RoundedRectangle(cornerRadius: 9))
      }.buttonStyle(.plain)
      ForEach(previous.prefix(2)) { line in
        Text(
          line["board"].suffix(5).split(separator: "-").reversed().joined(separator: ".") + "    "
            + line.notes
        ).lineLimit(1).font(.caption).foregroundStyle(AppColors.muted)
      }
    }
  }
  func vision(_ year: Entry, _ day: Date) -> some View {
    BoardTile("Yılın odağı", "sparkles", day.label("yyyy"), highlight: true) {
      Button {
        editing = year
      } label: {
        Text(year.notes.isEmpty ? "Bir niyet belirle" : year.notes)
          .font(.impact(30)).lineLimit(2).minimumScaleFactor(0.7)
      }.buttonStyle(.plain)
      Spacer(minLength: 0)
      Button("Hedef haritası ↗") { tab = .map }.buttonStyle(BoardButton())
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
            AngularGradient(
              colors: [AppColors.accent, AppColors.lime, AppColors.binding], center: .center),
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
