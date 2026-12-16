import Charts
import SwiftUI

struct Library: View {
  @EnvironmentObject var book: BookModel
  var page: Page
  @State var kind: Kind?
  @State var limit = 80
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
      AddMenu(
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
      AddMenu(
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
