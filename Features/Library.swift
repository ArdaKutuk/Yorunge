import Charts
import SwiftUI

struct Library: View {
  @EnvironmentObject var book: BookModel
  var page: Page
  var kinds: [Kind] {
    switch page {
    case .education:
      return [.course, .chapter, .study, .lesson, .resource, .certificate, .note, .focus]
    case .language:
      return [
        .word, .study, .lesson, .grammar, .listening, .writing, .reading, .speaking, .mock,
        .mistake, .exam,
      ]
    case .academic: return [.subject, .duty, .assignment, .exam, .project, .milestone, .document]
    case .graduate: return [.program, .requirement, .document]
    case .fitness: return [.workout, .routine, .exercise, .set, .measurement]
    default: return [.note, .review, .important, .vacation]
    }
  }
  var body: some View {
    ModuleOverview(page: page, kinds: kinds)
  }
}
private struct LibraryDetail: View {
  @EnvironmentObject var book: BookModel
  var page: Page
  @State var kind: Kind?
  @State var limit = 80
  var kinds: [Kind] { Library(page: page).kinds }
  var upcomingLanguage: [Entry] {
    Array(
      book.items.filter {
        ($0.kind.language || $0.category == Category.language) && kinds.contains($0.kind)
          && $0.kind.scheduled && $0.open
          && ($0.date ?? .distantPast) >= Calendar.book.day(.now)
      }.prefix(3))
  }

  var body: some View {
    let highlighted = page == .language && kind == nil ? Set(upcomingLanguage.map(\.id)) : []
    let rows = book.items.filter { e in
      guard kinds.contains(e.kind), kind == nil || e.kind == kind else { return false }
      if e.kind == .document, let id = e.parent, book.snapshot.rows[id]?.kind == .vacation {
        return false
      }
      if page == .academic && e.kind == .duty { return e.category != "İş" }
      if page == .education && (e.kind == .study || e.kind == .lesson) {
        return e.category != Category.language
          && (kind != nil
            || !Calendar.book.isDate(
              e.start ?? .distantPast, equalTo: Date(), toGranularity: .weekOfYear))
      }
      if page == .education && e.kind == .focus {
        return e["study"] == "1" && e["topic"] != Category.language
      }
      if page == .language && highlighted.contains(e.id) {
        return false
      }
      if page == .language { return e.kind.language || e.category == Category.language }
      return true
    }
    VStack(spacing: 0) {
      ViewThatFits(in: .horizontal) {
        HStack {
          JournalHeading(page: page).fixedSize()
          Spacer()
          selectors.fixedSize()
        }
        VStack(alignment: .leading, spacing: 10) {
          JournalHeading(page: page)
          selectors
        }
      }.padding(.horizontal, 22).padding(.vertical, 17)
      List {

        if page == .education && kind == nil { education }
        if page == .language && (kind == nil || kind == .word || kind == .writing) { language }
        if page == .fitness && book.items.contains(where: { $0.kind == .set && $0.done }) {
          fitness
        }
        if page == .academic
          && book.items.contains(where: { $0.kind == .subject && $0.parent == nil })
        {
          academic
        }
        Section((highlighted.isEmpty ? "Kayıtlar" : "Diğer kayıtlar") + " · " + String(rows.count))
        {
          if rows.isEmpty && highlighted.isEmpty {
            if kind != nil {
              ContentUnavailableView("Bu bölümde kayıt yok", systemImage: page.icon)
            } else if page != .education && page != .language {
              emptyState
            }
          }
          ForEach(Array(rows.prefix(limit))) { e in
            VStack(alignment: .leading) {
              ItemRow(e: e)
              if !e["stage"].isEmpty { Text(e["stage"]).font(.caption) }
              if [.chapter, .course, .project, .program, .subject, .routine].contains(e.kind) {
                NavigationLink("İçerik ve ilerleme") { Children(parent: e) }
              }
              if e.kind == .workout { NavigationLink("Antrenmanı aç") { Workout(session: e) } }
              if e.kind == .program, let url = URL(string: e["portal"]), url.scheme == "https" {
                Link("Başvuru portalı", destination: url)
              }
              if e.kind == .writing { NavigationLink("Metni aç") { Writing(id: e.id) } }
              if e.kind == .vacation || e.kind == .exam {
                NavigationLink("Plan önerilerini incele") { Adjustments(item: e) }
              }
            }
          }
          if rows.count > limit { Button("Daha fazla göster") { limit += 80 } }
        }
      }
    }
  }
  @ViewBuilder var emptyState: some View {
    switch page {
    case .graduate:
      ContentUnavailableView {
        Label("İlk başvurunu oluştur", systemImage: page.icon)
      } description: {
        Text("İş, okul veya burs başvurularının tarih ve belgelerini takip et.")
      } actions: {
        Button("Başvuru ekle") { book.new(.program) }
      }
    case .academic:
      ContentUnavailableView {
        Label("Derslerini planla", systemImage: page.icon)
      } description: {
        Text("Bir ders ekleyip ödevlerini ve sınavlarını ona bağla.")
      } actions: {
        Button("Ders ekle") { book.new(.subject) }
      }
    case .fitness:
      ContentUnavailableView {
        Label("Henüz antrenman yok", systemImage: page.icon)
      } actions: {
        Button("Antrenman ekle") { book.new(.workout, .now) }
      }
    default:
      ContentUnavailableView {
        Label("Henüz not yok", systemImage: page.icon)
      } actions: {
        Button("Not ekle") { book.new(.note) }
      }
    }
  }
  var selectors: some View {
    HStack {
      Picker("Bölüm", selection: $kind) {
        Text("Genel Bakış").tag(Kind?.none)
        ForEach(kinds, id: \.self) { Text($0.rawValue).tag(Optional($0)) }
      }.labelsHidden().onChange(of: kind) { _, _ in limit = 80 }
      AddRecord(
        kinds: kinds.filter { $0 != .focus }, category: page == .language ? Category.language : nil)

    }
  }
  var education: some View {
    let all = book.items.filter {
      ($0.kind == .study || $0.kind == .lesson) && $0.category != Category.language
    }
    let next = all.first(where: \.open)
    let c = Calendar.book
    let span = c.dateInterval(of: .weekOfYear, for: Date())!
    let week = all.filter { span.contains($0.start ?? .distantPast) }
    return Section {
      if let p = Study.progress(all) {
        VStack(alignment: .leading, spacing: 14) {
          Text("Öğrenme planı").font(AppTypography.heading(20)).foregroundStyle(AppColors.ink)
          ProgressView(
            "Gerçek %\(p) · Planda %\(all.filter{($0.start ?? .distantFuture)<Date()}.count*100/all.count)",
            value: Double(p), total: 100)
          let actual = FocusClock.total(
            book.items.filter {
              if $0.kind == .focus { return $0["study"] == "1" && $0["topic"] != Category.language }
              return ($0.kind == .study || $0.kind == .lesson) && $0.category != Category.language
            }, .distantPast, .now, .now)
          let duration = all.reduce(0) { $0 + $1.duration }
          ViewThatFits(in: .horizontal) {
            HStack {
              timeLabel("Plan", duration)
              Spacer()
              timeLabel("Çalışılan", actual)
              Spacer()
              targetDate(all)
            }
            VStack(alignment: .leading) {
              timeLabel("Plan", duration)
              timeLabel("Çalışılan", actual)
              targetDate(all)
            }
          }
          if let next {
            Button((next.late(Date()) ? "Yeniden planla • " : "Sıradaki • ") + next.title) {
              book.edit = next
            }.buttonStyle(JournalAction())
          }
        }.paper().listRowSeparator(.hidden)
        Text("Bu hafta · \(week.filter(\.done).count)/\(week.count)").font(
          AppTypography.heading(18)
        ).foregroundStyle(AppColors.ink)
        ForEach(week) { ItemRow(e: $0) }
      } else {
        VStack(alignment: .leading, spacing: 12) {
          Text("Yeni bir şey öğren").font(AppTypography.heading(20))
          Text("Bir kurs oluştur veya doğrudan çalışma saati planla. İlerlemen burada görünecek.")
            .foregroundStyle(AppColors.muted)
          HStack {
            Button("Kurs ekle") { book.new(.course, category: Category.learning) }
              .buttonStyle(JournalAction())
            Button("Çalışma planla") { book.new(.study, .now) }
          }
        }.paper().listRowSeparator(.hidden)
      }
    }
  }
  func timeLabel(_ title: String, _ minutes: Int) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(title).foregroundStyle(AppColors.muted).font(.caption)
      Text("\(minutes/60) sa \(minutes%60) dk").font(.headline.monospacedDigit())
    }
  }
  func targetDate(_ all: [Entry]) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text("Son çalışma").foregroundStyle(AppColors.muted).font(.caption)
      Text(all.compactMap(\.date).max()?.short ?? "—").font(.headline)
    }
  }
  var language: some View {
    let words = book.items.filter { $0.kind == .word }
    let week = Calendar.book.dateInterval(of: .weekOfYear, for: Date())!
    let practice = book.items.filter {
      $0.kind.language || $0.category == Category.language
        || $0.kind == .focus && $0["topic"] == Category.language
    }
    let exam = practice.first {
      $0.kind == .exam && $0.open && ($0.date ?? .distantPast) >= Calendar.book.day(.now)
    }
    return Section {
      VStack(alignment: .leading, spacing: 12) {
        Text("Dil pratiği").font(AppTypography.heading(20)).foregroundStyle(AppColors.ink)
        if let exam, let date = exam.date {
          Label(exam.title + " · " + date.short, systemImage: "calendar")
        }
        Text("Bu hafta \(FocusClock.total(practice, week.start, week.end, Date())) dk")
        if words.isEmpty {
          Button("İlk kelimeyi ekle") { book.new(.word) }
        } else {
          NavigationLink(
            "Kelime çalış · \(words.filter { $0["level"] == "Usta" || $0["level"] == "Biliniyor" }.count)/\(words.count)"
          ) {
            Cards()
          }
        }
        Button("Yazma çalışması ekle") {
          book.new(.writing, .now, category: Category.language)
        }.buttonStyle(JournalAction())
      }.paper().listRowSeparator(.hidden)
      if kind == nil {
        ForEach(practice.filter { Study.percentage($0["score"]) != nil }.suffix(5)) { x in
          Text(x.title + " · " + x["score"] + " / 100")
        }
      }
      if kind == nil && !upcomingLanguage.isEmpty {
        Text("Sıradaki çalışmalar").font(AppTypography.heading(18)).foregroundStyle(AppColors.ink)
        ForEach(upcomingLanguage) { ItemRow(e: $0) }
      }
    }
  }
  var academic: some View {
    Section("Ağırlıklı not ortalaması") {
      ForEach(book.items.filter { $0.kind == .subject }) { subject in
        if let average = Study.weightedGrade(book.items.filter { $0.parent == subject.id }) {
          Text("\(subject.title) · \(average, specifier: "%.2f")")
        } else {
          Text(subject.title + " · Not ve ağırlık bekleniyor").foregroundStyle(AppColors.muted)
        }
      }
    }
  }
  var fitness: some View {
    let sets = book.items.filter { $0.kind == .set && $0.done }
    return Section("Kişisel rekorlar") {
      ForEach(Dictionary(grouping: sets, by: \.title).keys.sorted(), id: \.self) { name in
        let list = sets.filter { $0.title == name }
        Text("\(name) · \(list.compactMap{Double($0["weight"])}.max() ?? 0,specifier:"%.1f") kg")
        Chart(list) { s in
          if let d = s.start, let v = Double(s["weight"]) {
            LineMark(x: .value("Tarih", d), y: .value("kg", v))
          }
        }.frame(height: 100)
      }
    }
  }
}
struct Children: View {
  @EnvironmentObject var book: BookModel
  let parent: Entry
  var body: some View {
    let rows = book.items.filter { $0.parent == parent.id || parent.references.contains($0.id) }
    List {
      if let p = Study.progress(rows) {
        ProgressView("İlerleme %\(p)", value: Double(p), total: 100)
      }
      AddRecord(
        kinds: [
          .chapter, .lesson, .task, .study, .milestone, .note, .document, .exercise, .assignment,
          .exam,
        ], parent: parent, category: parent.category == Category.language ? Category.language : nil)
      ForEach(rows) { ItemRow(e: $0) }
    }.navigationTitle(parent.title)
  }
}
struct Cards: View {
  @EnvironmentObject var book: BookModel
  @State var reverse = false
  @State var difficult = false
  @State var revealed = false
  @State var answer = ""
  @AppStorage("intervals") var intervals = "1,3,7,14,30"
  var body: some View {
    let words = book.items.filter { $0.kind == .word }
    let due = words.filter {
      ($0.start ?? .distantPast) <= Date() && ($0.deadline ?? .distantPast) <= Date()
        && $0["level"] != "Biliniyor" && (!difficult || $0["level"] == "Tekrar gerekli")
    }
    Form {
      Toggle("Önce anlamını göster", isOn: $reverse)
      Toggle("Zor kelimeler", isOn: $difficult)
      if let x = due.first {
        let correct = reverse ? x.title : x["meaning"]
        Text(reverse ? x["meaning"] : x.title).font(.title)
        TextField("Yanıt", text: $answer)
        Button("Kontrol et") {
          rate(
            x,
            answer.trimmingCharacters(in: .whitespacesAndNewlines).localizedCaseInsensitiveCompare(
              correct) == .orderedSame)
        }
        ForEach(([x] + words.filter { $0.id != x.id }.prefix(3)).sorted { $0.title < $1.title }) {
          y in
          Button(reverse ? y.title : y["meaning"]) { rate(x, y.id == x.id) }
        }
        Button("Kartı çevir") { revealed.toggle() }
        if revealed {
          Text(correct)
          Text(x["example"])
          Button("Bildim") { rate(x, true) }
          Button("Tekrar çalış") { rate(x, false) }
        }
        Button("Zaten biliyorum") {
          var w = x
          w["level"] = "Biliniyor"
          book.save([w])
        }
        Button("Kelimeyi değiştir") { book.edit = x }
      } else {
        Text("Bekleyen tekrar yok.")
      }
      Button("Kelime ekle") { book.new(.word) }
    }.formStyle(.grouped)
  }
  func rate(_ e: Entry, _ correct: Bool) {
    book.save([Study.review(e, correct: correct, intervals: intervals.integers, now: Date())])
    answer = ""
    revealed = false
  }
}
struct Writing: View {
  @EnvironmentObject var book: BookModel
  let id: UUID
  @State var draft = ""
  @State var pending: Task<Void, Never>?
  var body: some View {
    if let x = book.snapshot.rows[id] {
      let words = draft.split(whereSeparator: \.isWhitespace).count
      VStack(alignment: .leading) {
        if !x["question"].isEmpty { Text(x["question"]).font(.headline) }
        HStack {
          if let target = Int(x["wordGoal"]) {
            Text("\(words) / \(target) kelime")
          } else {
            Text("\(words) kelime")
          }
          if let time = x.running {
            if let minutes = Int(x["timeGoal"]), minutes > 0 {
              Text(
                timerInterval: time...time.addingTimeInterval(Double(minutes) * 60),
                countsDown: true)
            } else {
              Text(time, style: .timer)
            }
          } else if let minutes = Int(x["timeGoal"]) {
            Text("\(minutes) dk")
          }
          Button(x.running == nil ? "Süreyi başlat" : "Sıfırla") {
            pending?.cancel()
            var e = x
            e.running = x.running == nil ? Date() : nil
            e["draft"] = draft
            book.save([e])
          }
        }
        TextEditor(text: $draft).font(.body)
        Button("Yazıyı tamamla") {
          pending?.cancel()
          var e = x
          e["draft"] = draft
          e.running = nil
          e.status = .done
          let note = Entry(
            kind: .note, title: x.title + " · " + Date().clock, parent: x.id, notes: draft)
          book.save([e, note])
        }
        ForEach(book.items.filter { $0.parent == id }) { ItemRow(e: $0) }
      }.padding().navigationTitle(x.title).onAppear { draft = x["draft"] }.onChange(of: draft) {
        _, _ in
        pending?.cancel()
        pending = Task {
          try? await Task.sleep(for: .milliseconds(400))
          if !Task.isCancelled { persist() }
        }
      }.onDisappear {
        pending?.cancel()
        persist()
      }
    }
  }
  func persist() {
    if var e = book.snapshot.rows[id], e["draft"] != draft {
      e["draft"] = draft
      book.save([e])
    }
  }
}

private struct ModuleOverview: View {
  @EnvironmentObject var book: BookModel
  @Environment(\.dynamicTypeSize) var typeSize
  let page: Page
  let kinds: [Kind]
  @State private var selected = Calendar.book.day(.now)
  @State private var goalText = ""
  @State private var deleting: Entry?
  @State private var removing: Check?
  @State private var editGoal: Check?
  @State private var filter = 0
  @State private var rowLimit = 30
  let c = Calendar.book
  var options: [Kind] {
    switch page {
    case .education: return [.study, .course, .lesson]
    case .language: return [.mock, .word, .exam]
    case .graduate: return [.program, .requirement, .document]
    case .academic: return [.assignment, .exam, .subject]
    case .fitness: return [.workout, .exercise, .measurement]
    default: return [.note, .important, .vacation]
    }
  }
  var labels: (String, String, String) {
    switch page {
    case .education: return ("Çalışma planı", "Dersler ve çalışmalar", "Bir modülü bitir")
    case .language: return ("Dil pratiği", "Denemeler ve çalışmalar", "Yeni kelimeleri tekrar et")
    case .graduate: return ("Başvuru takibi", "Son tarihler ve belgeler", "Niyet mektubunu tamamla")
    case .academic: return ("Ders planı", "Sınavlar ve teslimler", "Ödev taslağını bitir")
    case .fitness: return ("Antrenman planı", "Antrenmanlar ve ölçümler", "Üç antrenman yap")
    default: return ("Not defteri", "Notlar ve önemli günler", "Haftayı değerlendir")
    }
  }
  func belongs(_ x: Entry) -> Bool {
    if x["module"] == page.rawValue { return true }
    if !x["module"].isEmpty { return false }
    if page == .language && x.category == Category.language { return true }
    guard kinds.contains(x.kind) else { return false }
    if x.kind == .document, let parent = x.parent, let owner = book.snapshot.rows[parent] {
      if owner.kind == .vacation { return false }
      return page == (owner.kind == .program ? .graduate : .academic)
    }
    if x.kind == .focus { return x["study"] == "1" && x["topic"] != Category.language }
    if page == .language {
      return [.word, .grammar, .reading, .writing, .speaking, .listening, .mock, .mistake].contains(
        x.kind)
    }
    if x.category == Category.language || x.kind == .duty && x.category == "İş" { return false }
    if page == .education && x.kind == .note { return x.category == Category.learning }
    return true
  }
  var goalRecord: Entry {
    let key = "module." + page.rawValue + "." + selected.label("yyyy-MM")
    return book.journal[key]
      ?? Board.record(key, page.rawValue + " · " + selected.label("MMMM yyyy"))
  }
  func add(_ kind: Kind) {
    let target = c.at(selected, 9 * 60)
    book.new(kind, target)
    book.edit?["module"] = page.rawValue
    if [.program, .project].contains(kind) {
      book.edit?.start = nil
      book.edit?.deadline = target
    }
    if page == .language { book.edit?.category = Category.language }
    if page == .academic { book.edit?.category = "Okul" }
    if page == .education { book.edit?.category = Category.learning }
  }
  var body: some View {
    let interval = c.dateInterval(of: .month, for: selected)!
    let entries = book.items.filter(belongs)
    let month =
      (entries.filter { $0.rule == nil && interval.contains($0.keyDate ?? .distantPast) }
      + Schedule.expand(entries.filter { $0.rule != nil }, interval.start, interval.end))
      .filter { $0.open || $0.done }.sorted {
        ($0.keyDate ?? .distantFuture) < ($1.keyDate ?? .distantFuture)
      }
    let groups = Dictionary(grouping: month) { c.day($0.keyDate ?? selected) }
    GeometryReader { proxy in
      let wide = proxy.size.width > 825 && !typeSize.isAccessibilitySize
      let layout =
        wide
        ? AnyLayout(HStackLayout(alignment: .top, spacing: 14))
        : AnyLayout(VStackLayout(spacing: 14))
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          ViewThatFits(in: .horizontal) {
            HStack {
              JournalHeading(page: page)
              Spacer()
              shortcuts.fixedSize()
            }
            VStack(alignment: .leading) {
              JournalHeading(page: page)
              shortcuts
            }
          }
          layout {
            VStack(spacing: 14) {
              overview(month)
              calendar(groups)
            }.frame(width: wide ? min(430, proxy.size.width * 0.4) : nil)
            VStack(spacing: 14) {
              goals
              records(groups[selected] ?? [], month, entries)
            }.frame(maxWidth: .infinity)
          }
        }.frame(maxWidth: 1340).padding(20).frame(maxWidth: .infinity)
      }.background(BoardBackdrop())
    }.foregroundStyle(AppColors.ink)
      .alert(
        "Kaydı çöpe taşı?",
        isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
        presenting: deleting
      ) { x in
        Button("Çöpe taşı", role: .destructive) { book.remove(x) }
        Button("Vazgeç", role: .cancel) {}
      } message: { x in
        Text(x.title)
      }
      .alert(
        "Hedefi kaldır?",
        isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
        presenting: removing
      ) { x in
        Button("Kaldır", role: .destructive) {
          book.updateJournal(goalRecord) { $0.checks.removeAll { $0.id == x.id } }
        }
        Button("Vazgeç", role: .cancel) {}
      } message: { x in
        Text(x.title)
      }
  }
  var shortcuts: some View {
    HStack(spacing: 8) {
      ForEach(options, id: \.self) { k in
        Button("+ " + k.rawValue) { add(k) }.buttonStyle(BoardButton(primary: k == options.first))
      }
    }
  }
  func overview(_ month: [Entry]) -> some View {
    let done = month.filter(\.done).count
    let next = month.first { $0.open && ($0.keyDate ?? .distantPast) >= c.day(.now) }
    return VStack(alignment: .leading, spacing: 12) {
      HStack {
        VStack(alignment: .leading, spacing: 5) {
          Label(labels.0, systemImage: page.icon).font(.headline)
          Text(String(done) + " / " + String(month.count)).font(
            .system(size: 32, weight: .heavy, design: .rounded))
          Text("Bu ay tamamlanan").font(.caption)
        }
        Spacer()
        BoardRing(value: done, maximum: month.count, color: AppColors.deep).frame(
          width: 76, height: 76
        )
        .overlay {
          Text(month.isEmpty ? "—" : "%" + String(done * 100 / month.count)).font(.headline)
        }
      }
      if let next, let date = next.keyDate {
        Button {
          selected = c.day(date)
          filter = 0
        } label: {
          Text("Sıradaki  ·  " + date.label("d MMM") + "  " + next.title).lineLimit(1).font(
            .callout.bold())
        }.buttonStyle(.plain)
      }
    }.padding(18).foregroundStyle(AppColors.deep)
      .background(
        LinearGradient(
          colors: [
            Color(red: 0.86, green: 1, blue: 0.71), Color(red: 0.44, green: 0.86, blue: 0.70),
          ], startPoint: .topLeading, endPoint: .bottomTrailing),
        in: RoundedRectangle(cornerRadius: 18))
  }
  func shift(_ n: Int) {
    let first = c.dateInterval(of: .month, for: selected)!.start
    selected = c.date(byAdding: .month, value: n, to: first)!
    filter = 1
    editGoal = nil
    goalText = ""
  }
  func calendar(_ groups: [Date: [Entry]]) -> some View {
    let start = c.dateInterval(of: .month, for: selected)!.start
    let offset = (c.component(.weekday, from: start) - c.firstWeekday + 7) % 7
    let days = c.range(of: .day, in: .month, for: start)!.count
    return VStack(spacing: 12) {
      HStack {
        Text(selected.label("MMMM yyyy")).font(.headline)
        Spacer()
        Button("‹") { shift(-1) }.accessibilityLabel("Önceki ay")
        Button("Bugün") {
          selected = c.day(.now)
          filter = 0
          editGoal = nil
          goalText = ""
        }
        Button("›") { shift(1) }.accessibilityLabel("Sonraki ay")
      }.buttonStyle(BoardButton())
      LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 7), spacing: 5)
      {
        ForEach(0..<7, id: \.self) { i in
          Text(c.day(start, i - offset).label("EEE")).font(.caption.bold()).foregroundStyle(
            AppColors.muted)
        }
        ForEach(0..<(offset + days), id: \.self) { i in
          if i < offset {
            Color.clear.frame(height: 38)
          } else {
            let date = c.day(start, i - offset)
            let events = groups[date] ?? []
            Button {
              selected = date
              filter = 0
            } label: {
              VStack(spacing: 3) {
                Text(String(i - offset + 1)).font(.callout.weight(.semibold))
                HStack(spacing: 2) {
                  ForEach(events.prefix(3)) { x in
                    Circle().fill(
                      date == selected
                        ? AppColors.canvas : x.done ? AppColors.muted : AppColors.orange
                    ).frame(width: 4, height: 4)
                  }
                }.frame(height: 4)
              }.frame(maxWidth: .infinity, minHeight: 38)
                .foregroundStyle(date == selected ? AppColors.canvas : AppColors.ink)
                .background(
                  date == selected
                    ? AppColors.accent : events.isEmpty ? Color.clear : AppColors.chip,
                  in: RoundedRectangle(cornerRadius: 10)
                )
                .overlay {
                  if c.isDateInToday(date) {
                    RoundedRectangle(cornerRadius: 10).strokeBorder(AppColors.accent)
                  }
                }
            }.buttonStyle(.plain).accessibilityLabel(
              date.label("d MMMM") + " · " + String(events.count) + " kayıt")
          }
        }
      }
    }.paper()
  }
  var goals: some View {
    let list = goalRecord.checks
    let done = list.filter(\.done).count
    return VStack(alignment: .leading, spacing: 12) {
      HStack {
        Label(selected.label("MMMM") + " hedefleri", systemImage: "target").font(.headline)
        Spacer()
        Text(String(done) + " / " + String(list.count)).foregroundStyle(AppColors.accent)
      }
      if !list.isEmpty { ThinBar(value: done, maximum: list.count) }
      ForEach(list) { item in
        HStack {
          Button {
            book.updateJournal(goalRecord) { entry in
              if let i = entry.checks.firstIndex(where: { $0.id == item.id }) {
                entry.checks[i].done.toggle()
              }
            }
          } label: {
            RoundMark(done: item.done)
          }.accessibilityLabel("Hedef durumunu değiştir")
          Text(item.title).strikethrough(item.done)
          Spacer()
          Button {
            editGoal = item
            goalText = item.title
          } label: {
            Image(systemName: "pencil")
          }.accessibilityLabel("Hedefi düzenle")
          Button {
            removing = item
          } label: {
            Image(systemName: "trash")
          }.accessibilityLabel("Hedefi kaldır")
        }.buttonStyle(.plain)
      }
      HStack {
        TextField(labels.2, text: $goalText).textFieldStyle(.plain).onSubmit(saveGoal)
          .padding(10).background(AppColors.chip, in: RoundedRectangle(cornerRadius: 10))
        if editGoal != nil {
          Button("Vazgeç") {
            editGoal = nil
            goalText = ""
          }.buttonStyle(.plain)
        }
        Button(editGoal == nil ? "Hedef ekle" : "Kaydet", action: saveGoal).buttonStyle(
          BoardButton(primary: true)
        )
        .disabled(goalText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }.paper()
  }
  func saveGoal() {
    let title = goalText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !title.isEmpty else { return }
    let id = editGoal?.id
    book.updateJournal(goalRecord) { x in
      if let id {
        if let i = x.checks.firstIndex(where: { $0.id == id }) { x.checks[i].title = title }
      } else {
        x.checks.append(Check(title: title))
      }
    }
    goalText = ""
    editGoal = nil
  }
  func records(_ today: [Entry], _ month: [Entry], _ all: [Entry]) -> some View {
    let rows = filter == 0 ? today : filter == 1 ? month : all.filter { $0.keyDate == nil }
    return VStack(alignment: .leading, spacing: 13) {
      HStack {
        Text(labels.1).font(.headline)
        Spacer()
        NavigationLink("Tüm kayıtlar ↗") {
          LibraryDetail(page: page).journalPage().navigationTitle(page.rawValue)
        }.buttonStyle(BoardButton())
      }
      Picker("Dönem", selection: $filter) {
        Text(selected.label("d MMM")).tag(0)
        Text("Ay").tag(1)
        Text("Tarihsiz").tag(2)
      }.labelsHidden().pickerStyle(.segmented)
      if rows.isEmpty {
        Text("Bu görünümde kayıt yok.").font(.callout).foregroundStyle(AppColors.muted)
        Button("+ " + options[0].rawValue + " ekle") { add(options[0]) }.buttonStyle(
          BoardButton(primary: true))
      }
      ForEach(rows.prefix(rowLimit)) { x in
        HStack(spacing: 10) {
          Button {
            book.mark(x, x.done ? .planned : .done)
          } label: {
            RoundMark(done: x.done)
          }.buttonStyle(.plain).accessibilityLabel("Durumu değiştir")
          Button {
            book.edit = x
          } label: {
            VStack(alignment: .leading, spacing: 4) {
              Text(x.title).font(.headline).strikethrough(x.done).lineLimit(2)
              Text(
                [
                  x.kind.rawValue, x.keyDate?.label(x.allDay ? "d MMM" : "d MMM · HH:mm") ?? "",
                  x["stage"],
                ].filter { !$0.isEmpty }.joined(separator: " · ")
              ).font(.caption).foregroundStyle(AppColors.muted)
            }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
          }.buttonStyle(.plain)
          if x.kind == .workout {
            NavigationLink("Başla") { Workout(session: x) }.buttonStyle(BoardButton())
          }
          if [.course, .subject, .program, .project, .routine].contains(x.kind) {
            NavigationLink("İçerik") { Children(parent: x) }.buttonStyle(BoardButton())
          }
          Button {
            deleting = x
          } label: {
            Image(systemName: "trash").foregroundStyle(AppColors.muted)
          }.buttonStyle(.plain).accessibilityLabel("Çöpe taşı")
        }.padding(11).background(
          AppColors.chip.opacity(0.58), in: RoundedRectangle(cornerRadius: 13))
      }
      if rows.count > rowLimit {
        Button("Daha fazla göster") { rowLimit += 30 }.buttonStyle(BoardButton())
      }
      if page == .language {
        NavigationLink("Kelime kartları ↗") { Cards() }.buttonStyle(BoardButton())
      }
    }.paper()
  }
}
