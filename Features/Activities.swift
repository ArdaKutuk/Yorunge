import Charts
import SwiftUI

struct Workout: View {
  @EnvironmentObject var book: BookModel
  let session: Entry
  @State var name = ""
  @State var weight = ""
  @State var reps = ""
  @State var rest = 90
  @State var until: Date?
  var body: some View {
    let x = book.snapshot.rows[session.id] ?? session
    let sets = book.items.filter { $0.kind == .set && $0.parent == x.id }
    let previous = book.items.last { $0.kind == .set && $0.title == name && $0.done }
    let prior = book.items.last {
      $0.kind == .set && $0.title == name && $0.parent != session.id && $0.done
    }
    let routine = book.items.filter {
      $0.kind == .exercise && ($0.parent == x.id || $0.parent != nil && $0.parent == x.parent)
    }
    .sorted { (Int($0["order"]) ?? 0) < (Int($1["order"]) ?? 0) }
    let next = routine.dropFirst((routine.firstIndex { $0.title == name } ?? -1) + 1).first
    Form {
      Section(x.title) {
        if x.running == nil {
          Button(x.done ? "Yeniden başlat" : "Antrenmanı başlat") {
            var s = x
            s.running = Date()
            s.status = .started
            book.save([s])
          }
        } else {
          Text(x.running!, style: .timer)
        }
        DisclosureGroup("Egzersiz seç") {
          ForEach(book.items.filter { $0.kind == .exercise }.sorted { $0["order"] < $1["order"] }) {
            y in Button(y.title) { name = y.title }
          }
        }
        TextField("Egzersiz", text: $name)
        if let next {
          Button("Sıradaki • " + next.title) {
            name = next.title
            weight = next["weight"]
            reps = next["reps"]
          }
        }
        if let p = prior {
          Button("Önceki antrenman · " + p["weight"] + " kg × " + p["reps"]) {
            weight = p["weight"]
            reps = p["reps"]
          }
        }
        if let p = previous {
          Button("Son seti kopyala · \(p["weight"]) kg × \(p["reps"])") {
            weight = p["weight"]
            reps = p["reps"]
          }
        }
        TextField("kg", text: $weight)
        TextField("Tekrar", text: $reps)
        Stepper("Dinlenme \(rest) sn", value: $rest, in: 0...600, step: 5)
        if let until { Text(timerInterval: Date.distantPast...until, countsDown: true) }
        Button("Set \(sets.count+1) tamamla") {
          var y = Entry(kind: .set, title: name, parent: x.id, start: Date(), status: .done)
          y["weight"] = weight.replacingOccurrences(of: ",", with: ".")
          y["reps"] = reps
          y["rest"] = String(rest)
          var state = x
          state["currentExercise"] = name
          book.save([y, state])
          until = Date().addingTimeInterval(Double(rest))
        }.disabled(
          name.isEmpty || (Int(reps) ?? 0) < 1
            || (Double(weight.replacingOccurrences(of: ",", with: ".")) ?? -1) < 0)
        Button("Egzersizi atla") {
          book.save([Entry(kind: .set, title: name, parent: x.id, start: Date(), status: .skipped)])
          name = ""
        }.disabled(name.isEmpty)
        Button("Antrenmanı bitir") {
          var s = x
          FocusClock.pause(&s, Date())
          s.actual = FocusClock.seconds(s, Date()) / 60
          s.status = .done
          book.save([s])
        }
      }
      ForEach(sets) { y in
        ItemRow(e: y)
        Text(y["weight"] + " kg × " + y["reps"])
      }
    }.formStyle(.grouped).onAppear {
      name = x["currentExercise"]
      if let last = sets.last, let date = last.start, let seconds = Double(last["rest"]),
        date.addingTimeInterval(seconds) > Date()
      {
        until = date.addingTimeInterval(seconds)
      }
    }
  }
}
struct Adjustments: View {
  @EnvironmentObject var book: BookModel
  let item: Entry
  var body: some View {
    List {
      if let start = item.start {
        let vacation = item.kind == .vacation
        let c = Calendar.book
        let a = vacation ? start : c.day(start, -min(365, max(1, Int(item["prep"]) ?? 7)))
        let b = vacation ? item.end ?? c.day(start, 1) : start
        let list = book.between(a, b).filter {
          $0.id != item.id && $0.open
            && (vacation || $0.priority < item.priority && $0.kind.scored && $0.kind != .duty)
        }
        if !vacation {
          Button("Sınava hazırlık planla") {
            book.edit = Entry(
              kind: .study, title: item.title + " hazırlık", parent: item.id,
              category: item.category.isEmpty ? "Okul" : item.category,
              start: a, deadline: start, priority: item.priority, estimate: item.estimate)
          }
        }
        ForEach(list) { x in
          let policy = item["vacationPolicy/" + x.category]
          VStack(alignment: .leading) {
            ItemRow(e: x)
            if policy == "Atla" {
              Button("Puan dışında atla") {
                var y = x
                y.status = .skipped
                y.excluded = true
                y["reason"] = item.id.uuidString
                book.save(book.changes(y))
              }
            } else if policy != "Devam" {
              Button("Taşıma önerisini aç") {
                var y = x
                y["original"] = String(x.start?.timeIntervalSince1970 ?? 0)
                y["reason"] = item.id.uuidString
                y.move(
                  policy == "İleri taşı"
                    ? c.dateByAddingDays(
                      c.dateComponents([.day], from: a, to: b).day ?? 1, to: x.date!) : b)
                book.edit = y
              }
            }
          }
        }
      } else {
        Text("Tarih henüz belirlenmedi.")
      }
    }
  }
}
struct Statistics: View {
  @EnvironmentObject var book: BookModel
  @State var range = 1
  @AppStorage("streak") var streak = 0
  @AppStorage("restDays") var restDays = ""
  var body: some View {
    let c = Calendar.book
    let period = c.dateInterval(
      of: [Calendar.Component.day, .weekOfYear, .month, .year][range], for: book.date)!
    let m = Metrics(book.items, period.start, period.end)
    let groups = Dictionary(grouping: m.tasks, by: \.category)
    List {
      JournalHeading(page: .stats).listRowSeparator(.hidden)
      Picker("Dönem", selection: $range) {
        Text("Gün").tag(0)
        Text("Hafta").tag(1)
        Text("Ay").tag(2)
        Text("Yıl").tag(3)
      }.pickerStyle(.segmented)
      DatePicker("Tarih", selection: $book.date, displayedComponents: .date)
      VStack(alignment: .leading, spacing: 11) {
        Text("Performans").font(AppTypography.heading(20)).foregroundStyle(AppColors.ink)
        AppComponents.metric("Kişisel gelişim", m.score(false).map { "%\($0)" } ?? "Veri yok")
        AppComponents.metric("Sorumluluk", m.score(true).map { "%\($0)" } ?? "Veri yok")
        ForEach(groups.keys.sorted(), id: \.self) { k in
          if let score = m.score(true, k) { AppComponents.metric(k, "%\(score)") }
        }
        Text(
          "Tamamlanan \(m.tasks.filter(\.done).count) · Açık \(m.tasks.filter(\.open).count) · Geciken \(m.tasks.filter{$0.late(Date())}.count)"
        )
        Text(
          "Çalışma \(m.actual) / \(m.planned) dk · Spor \(m.tasks.filter{$0.kind == .workout && $0.done}.count)"
        )
        Text(
          "Seri \(Metrics.streak(book.items,today:Date(),target:streak,rest:Set(restDays.integers))) gün"
        )
      }.paper().listRowSeparator(.hidden)
      Section("Planlanan süre (dk)") {
        Chart(groups.keys.sorted(), id: \.self) { key in
          BarMark(
            x: .value("Dakika", groups[key]!.reduce(0) { $0 + $1.duration }),
            y: .value("Kategori", key.isEmpty ? "Diğer" : key))
        }.frame(height: 190)
      }
      Trends(period: period)
      Section("Kaçırılanlar") { ForEach(m.tasks.filter { $0.late(Date()) }) { ItemRow(e: $0) } }
      if range == 1 {
        Section("Gelecek hafta") {
          ForEach(book.between(period.end, c.day(period.end, 7))) { ItemRow(e: $0) }
        }
      }
    }
  }
}
