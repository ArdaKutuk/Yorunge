import SwiftUI

struct PeriodHeader: View {
  @EnvironmentObject var book: BookModel
  let title: String
  let unit: Calendar.Component
  var body: some View {
    HStack {
      Text(title).font(.impact(33)).lineLimit(1).minimumScaleFactor(0.6)
      Spacer()
      ForEach([-1, 1], id: \.self) { step in
        Button {
          book.date = Calendar.book.date(byAdding: unit, value: step, to: book.date) ?? book.date
        } label: {
          Image(systemName: step < 0 ? "chevron.left" : "chevron.right")
        }
        .buttonStyle(BoardButton()).accessibilityLabel(step < 0 ? "Önceki dönem" : "Sonraki dönem")
      }
    }.padding(.vertical, 5)
  }
}
struct WeekBoard: View {
  @EnvironmentObject var book: BookModel
  let day: Date
  let compact: Bool
  let select: (Date) -> Void
  var body: some View {
    let dates = Board.week(day)
    let layout =
      compact ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
    PeriodHeader(
      title: dates[0].label("d MMM") + " – " + dates[6].label("d MMM yyyy"), unit: .weekOfYear)
    layout {
      ForEach(dates, id: \.self) { date in
        let tasks = book.day(date).filter { $0.kind.scored && ($0.open || $0.done) }
        let done = tasks.filter(\.done).count
        Button {
          select(date)
        } label: {
          BoardTile(
            date.label("EEE"), date == day ? "sun.max.fill" : "calendar", highlight: date == day
          ) {
            HStack {
              Text(date.label("d")).font(.impact(30))
              Spacer(minLength: 0)
              Text("\(done)/\(tasks.count)").font(.caption.monospacedDigit())
            }
            ThinBar(value: done, maximum: tasks.count)
            ForEach(tasks.prefix(3)) { t in
              Text(t.title).strikethrough(t.done).lineLimit(2).font(.callout).foregroundStyle(
                t.done ? AppColors.muted : AppColors.ink)
            }
            if tasks.count > 3 { Text("+\(tasks.count-3)").font(.caption) }
          }
        }.buttonStyle(.plain)
      }
    }.fixedSize(horizontal: false, vertical: true)
    BoardTile("Alışkanlıklar", "checkmark.seal") {
      HStack(spacing: 3) {
        Text("Gün").frame(maxWidth: .infinity, alignment: .leading)
        ForEach(dates, id: \.self) { date in
          Text(date.label("EEEEE")).frame(maxWidth: compact ? 24 : .infinity)
        }
      }.font(.caption).foregroundStyle(AppColors.muted)
      ForEach(book.profile.checks.filter { !$0.done }) { habit in
        HStack(spacing: 3) {
          Text(habit.title).frame(maxWidth: .infinity, alignment: .leading)
          ForEach(dates, id: \.self) { date in
            let log = book.daily(date)
            let field = habit.id.uuidString
            Button {
              book.updateJournal(log) { $0[field] = $0[field] == "1" ? "" : "1" }
            } label: {
              RoundMark(done: log[field] == "1").frame(maxWidth: compact ? 24 : .infinity)
            }
            .buttonStyle(.plain).disabled(date > Calendar.book.day(.now))
            .accessibilityLabel(habit.title + " " + date.label("EEEE"))
            .accessibilityValue(log[field] == "1" ? "Tamamlandı" : "Açık")
          }
        }
      }
    }
    layout {
      graph(dates, "Enerji", "bolt", "energy", 5)
      graph(dates, "Ruh hâli", "heart", "mood", 5)
      graph(dates, "Su · bardak", "drop", "water", book.profile.count("water"))
    }.fixedSize(horizontal: false, vertical: true)
  }
  func graph(_ dates: [Date], _ title: String, _ icon: String, _ key: String, _ goal: Int)
    -> some View
  {
    let values = dates.map { book.journal[Board.key($0)]?.count(key) ?? 0 }
    let top = max(1, goal, values.max() ?? 0)
    return BoardTile(title, icon) {
      HStack(alignment: .bottom) {
        ForEach(dates.indices, id: \.self) { i in
          let value = values[i]
          VStack(spacing: 7) {
            Text(value == 0 ? "–" : String(value))
            Capsule().fill(AppColors.accent).frame(
              width: 14, height: max(2, 88 * CGFloat(value) / CGFloat(top)))
            Text(dates[i].label("EEEEE"))
            if key == "mood" {
              let emotion = book.journal[Board.key(dates[i])]?["emotion"] ?? ""
              Text(emotion.isEmpty ? "–" : emotion).font(.caption2).lineLimit(1).minimumScaleFactor(
                0.55
              ).foregroundStyle(AppColors.accent)
            }
          }.frame(maxWidth: .infinity).font(.caption)
        }
      }
    }
  }
}
struct YearBoard: View {
  @EnvironmentObject var book: BookModel
  let day: Date
  let map: Bool
  let compact: Bool
  @State private var editing: Entry?
  @State private var area: Int?
  var year: Entry { book.annual(day) }
  let icons = ["heart", "book", "briefcase", "person.2", "wallet.pass", "globe.europe.africa"]
  var body: some View {
    VStack(spacing: 14) {
      PeriodHeader(
        title: day.label("yyyy") + (map ? "  ·  Hedef haritası" : "  ·  Yıl planı"), unit: .year)
      HStack {
        Text(year.notes.isEmpty ? "Bu yıl nasıl biri olmak istiyorum?" : year.notes).font(
          .title3.bold())
        Spacer()
        Button("Düzenle") {
          area = nil
          editing = year
        }.buttonStyle(BoardButton(primary: true))
      }.padding(.horizontal, 6)
      if map {
        constellation
      } else {
        totals
        AnnualBalance(day: day, year: year, compact: compact)
        LazyVGrid(
          columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: compact ? 1 : 3),
          spacing: 12
        ) {
          ForEach(Board.areas.indices, id: \.self) { i in
            let goal = year["goal\(i)"]
            let step = year["step\(i)"]
            let value = Board.progress(year, area: i, records: book.journal)
            Button {
              area = i
              editing = year
            } label: {
              BoardTile(Board.areas[i], icons[i], goal.isEmpty ? "" : "%\(value)") {
                Text(goal.isEmpty ? "Hedef belirle +" : goal).font(.headline).lineLimit(2)
                if !step.isEmpty { Text(step).foregroundStyle(AppColors.muted).lineLimit(2) }
                Spacer(minLength: 0)
                ThinBar(value: goal.isEmpty ? 0 : value, maximum: 100)
              }.frame(minHeight: 145)
            }.buttonStyle(.plain)
          }
        }
      }
    }.sheet(item: $editing) { entry in BoardEditor(entry: entry, area: area) }
  }
  var totals: some View {
    let prefix = day.label("yyyy") + "-"
    let logs = book.journal.values.filter { $0["board"].hasPrefix(prefix) }
    let stats = [
      ("Takip edilen gün", logs.count), ("Okunan sayfa", logs.reduce(0) { $0 + $1.count("pages") }),
      ("Su · bardak", logs.reduce(0) { $0 + $1.count("water") }),
      ("Günlük not", logs.filter { !$0.notes.isEmpty }.count),
    ]
    return BoardTile("Yılın sayıları", "chart.bar.fill", highlight: true) {
      LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: compact ? 2 : 4)) {
        ForEach(stats, id: \.0) { pair in
          VStack(alignment: .leading, spacing: 2) {
            Text("\(pair.1)").font(.impact(36))
            Text(pair.0).foregroundStyle(AppColors.muted)
          }.frame(maxWidth: .infinity, alignment: .leading)
        }
      }
    }
  }
  var constellation: some View {
    GeometryReader { geo in
      let w = geo.size.width
      let h = geo.size.height
      let diameter = min(138, w * 0.29)
      let center = CGPoint(x: w / 2, y: h / 2)
      let points = (0..<6).map { i -> CGPoint in
        let angle = CGFloat(i) * .pi / 3 - .pi / 2
        return CGPoint(
          x: w / 2 + cos(angle) * min(370, w * 0.39),
          y: h / 2 + sin(angle) * (h / 2 - diameter * 0.59))
      }
      ZStack(alignment: .topLeading) {
        RadialGradient(
          colors: [AppColors.glow, AppColors.sheet.opacity(0.6)], center: .center, startRadius: 6,
          endRadius: w * 0.45)
        Path { path in
          for point in points {
            path.move(to: center)
            path.addLine(to: point)
          }
        }.stroke(AppColors.accent.opacity(0.65), style: StrokeStyle(lineWidth: 1.2, dash: [3, 4]))
        ForEach(Board.areas.indices, id: \.self) { i in
          let goal = year["goal\(i)"]
          let progress = Board.progress(year, area: i, records: book.journal)
          Button {
            area = i
            editing = year
          } label: {
            ZStack {
              Circle().fill(AppColors.sheet)
              BoardRing(value: goal.isEmpty ? 0 : progress, maximum: 100)
              VStack(spacing: 5) {
                Image(systemName: icons[i]).foregroundStyle(AppColors.accent)
                Text(Board.areas[i]).font(.headline)
                Text(goal.isEmpty ? "+ Ekle" : goal).font(.caption).lineLimit(2)
                  .multilineTextAlignment(.center).foregroundStyle(AppColors.muted)
              }.padding(9).minimumScaleFactor(0.7)
            }.frame(width: diameter, height: diameter)
          }.buttonStyle(.plain).position(points[i])
        }
        Button {
          area = nil
          editing = year
        } label: {
          VStack(spacing: 3) {
            Text(day.label("yyyy")).font(.impact(32))
            Text("ODAĞIM").font(.caption.bold()).tracking(1)
          }.foregroundStyle(AppColors.canvas).frame(width: diameter, height: diameter)
            .background(AppColors.lime, in: Circle()).shadow(
              color: AppColors.accent.opacity(0.55), radius: 28)
        }.buttonStyle(.plain).position(center)
      }.clipShape(RoundedRectangle(cornerRadius: 22))
    }.frame(height: compact ? 455 : 555)
  }
}

struct AnnualBalance: View {
  @EnvironmentObject var book: BookModel
  let day: Date
  let year: Entry
  let compact: Bool
  let colors: [Color] = [AppColors.lime, .teal, .cyan, .orange, .pink, .purple]
  var body: some View {
    let layout =
      compact ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
    layout {
      BoardTile("Yaşam dengesi", "circle.hexagongrid", "Hedef ilerlemesi") {
        HStack(spacing: 20) {
          ZStack {
            ForEach(Board.areas.indices, id: \.self) { i in
              let value =
                year["goal\(i)"].isEmpty ? 0 : Board.progress(year, area: i, records: book.journal)
              let start = Double(i) / 6 + 0.006
              let end = Double(i + 1) / 6 - 0.006
              Circle().trim(from: start, to: end).stroke(colors[i].opacity(0.17), lineWidth: 15)
              Circle().trim(from: start, to: start + (end - start) * Double(value) / 100).stroke(
                colors[i], lineWidth: 15)
            }
          }.rotationEffect(.degrees(-90)).frame(width: 104, height: 104).padding(9)
          VStack(spacing: 6) {
            ForEach(Board.areas.indices, id: \.self) { i in
              HStack {
                Circle().fill(colors[i]).frame(width: 7, height: 7)
                Text(Board.areas[i])
                Spacer(minLength: 0)
                Text(
                  year["goal\(i)"].isEmpty
                    ? "–" : "%\(Board.progress(year,area:i,records:book.journal))"
                ).monospacedDigit()
              }.font(.caption)
            }
          }
        }
      }
      BoardTile("Yılın ritmi", "square.grid.3x3", "Haftalık takip") {
        let weeks = Board.activity(day, records: book.journal)
        LazyVGrid(
          columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 14), spacing: 5
        ) {
          ForEach(weeks.indices, id: \.self) { i in
            let week = weeks[i]
            Button {
              book.date = week.start
              book.page = .calendar
            } label: {
              RoundedRectangle(cornerRadius: 4).fill(
                week.count == 0
                  ? AppColors.chip : AppColors.accent.opacity(0.25 + 0.75 * Double(week.count) / 7)
              )
              .frame(height: 21)
            }.buttonStyle(.plain).help(week.start.label("d MMM") + " · \(week.count) gün")
              .accessibilityLabel(week.start.label("d MMM") + " · \(week.count) gün")
          }
        }
        Text("Her kare bir hafta. Renk yoğunluğu kayıt girilen gün sayısını gösterir.")
          .font(.caption).foregroundStyle(AppColors.muted)
      }
    }.fixedSize(horizontal: false, vertical: true)
  }
}
