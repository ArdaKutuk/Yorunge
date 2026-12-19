import Charts
import SwiftUI

struct MoneyFields: View {
  @EnvironmentObject var book: BookModel
  @Binding var e: Entry
  var info: Binding<Money> { Binding(get: { e.money ?? Money() }, set: { e.money = $0 }) }
  @State private var customBank = false
  var otherBank: Bool {
    customBank || (!e["institution"].isEmpty && !BankCatalog.names.contains(e["institution"]))
  }
  var bank: Binding<String> {
    Binding(
      get: { otherBank ? "Diğer" : e["institution"] },
      set: { choice in
        customBank = choice == "Diğer"
        e["institution"] = customBank ? "" : choice
      })
  }
  func cycle(_ title: String, _ key: String) -> some View {
    Picker(title, selection: $e[key]) {
      Text("Belirtilmedi").tag("")
      ForEach(1...31, id: \.self) { n in Text("Her ayın " + String(n) + ". günü").tag(String(n)) }
    }
  }
  @ViewBuilder var bankFields: some View {
    let type = info.wrappedValue.type
    Picker("Banka", selection: bank) {
      Text("Bankasız").tag("")
      ForEach(BankCatalog.names, id: \.self) { Text($0).tag($0) }
      Text("Diğer").tag("Diğer")
    }
    if otherBank { TextField("Kurum adı", text: $e["institution"]) }
    if type == .card || [.checking, .saving, .foreign].contains(type) {
      Picker("Kart türü", selection: $e["network"]) {
        Text(type == .card ? "Kredi kartı • Ağ belirtilmedi" : "Kart yok").tag("")
        ForEach(BankCatalog.networks, id: \.self) { name in
          Text((type == .card ? "Kredi kartı · " : "Banka kartı · ") + name).tag(name)
        }
      }
      if type == .card || !e["network"].isEmpty {
        TextField(
          "Kartın son 4 hanesi (isteğe bağlı)",
          text: Binding(
            get: { e["last4"] },
            set: { value in
              if value.count <= 4 && value.allSatisfy({ $0.isASCII && $0.isNumber }) {
                e["last4"] = value
              }
            }))
      }
    }
    if type == .card {
      TextField("Kart limiti", value: info.limit, format: .number)
      cycle("Hesap kesimi", "cutDay")
      cycle("Son ödeme", "dueDay")
      Text(
        "Takvim günleri ekstreye öneri olarak gelir. Bankanın bildirdiği gerçek tarihleri ekstrede değiştirebilirsin."
      ).font(.caption)
    }
    if type == .debt {
      Picker("Kredi türü", selection: $e["loanType"]) {
        Text("Diğer borç").tag("")
        ForEach(["İhtiyaç", "Konut", "Taşıt", "Eğitim", "Ticari"], id: \.self) { Text($0).tag($0) }
      }
      Text(
        "Faiz dahil kalan toplam borcu açılışa gir. Hesabı kaydettikten sonra Taksit planla ile aylara bölebilirsin."
      ).font(.caption)
    }
  }
  func eligible(_ x: Entry, secondary: Bool) -> Bool {
    guard let t = x.money?.type else { return false }
    if e.kind == .statement { return t == .card }
    guard e.kind == .movement else { return true }
    let a = info.wrappedValue.action
    if secondary {
      if x.id == info.wrappedValue.account { return false }
      switch a {
      case .repay: return t == .card
      case .loan, .debt: return t == .debt
      case .lend, .collect: return t == .due
      default: return t.liquid
      }
    }
    switch a {
    case .purchase: return t == .card
    case .refund: return t.liquid || t == .card
    case .adjust: return true
    default: return t.liquid
    }
  }
  var amountLabel: String {
    if e.kind == .account {
      return info.wrappedValue.type.liability ? "Açılış borcu" : "Açılış bakiyesi"
    }
    if e.kind == .statement { return "Ekstre borcu" }
    if info.wrappedValue.action == .debt && !e["loanParts"].isEmpty { return "Toplam geri ödeme" }
    return "Tutar"
  }
  func account(
    _ name: String, _ value: Binding<UUID?>, _ kind: Kind = .account, secondary: Bool = false
  ) -> some View {
    Picker(name, selection: value) {
      Text("Seçin").tag(UUID?.none)
      ForEach(
        book.items.filter {
          $0.kind == kind && (kind != .account || eligible($0, secondary: secondary))
            && $0.money?.currency == info.wrappedValue.currency
            && ($0.money?.archived == false || $0.id == value.wrappedValue)
        }
      ) { x in Text(x.accountLabel).tag(Optional(x.id)) }
    }
  }
  var body: some View {
    Section("Finans") {
      Picker("Para birimi", selection: info.currency) {
        ForEach(Currency.allCases, id: \.self) { Text($0.rawValue).tag($0) }
      }
      .onChange(of: info.wrappedValue.currency) { _, _ in
        info.wrappedValue.account = nil
        info.wrappedValue.other = nil
        info.wrappedValue.goal = nil
      }
      TextField(
        amountLabel, value: info.amount,
        format: .number.precision(.fractionLength(0...8)))
      if e.kind == .account {
        Picker("Hesap türü", selection: info.type) {
          ForEach(AccountType.allCases, id: \.self) {
            Text($0 == .debt ? "Kredi / borç" : $0.rawValue).tag($0)
          }
        }
        bankFields
        Toggle("Toplama kat", isOn: info.included)
        Toggle("Arşivle", isOn: info.archived)
      } else if e.kind == .rate {
        TextField("Karşı para birimi", text: $e["quote"])
        TextField("Kaynak", text: $e["provider"])
      } else {
        if e.kind == .movement {
          Picker("İşlem", selection: info.action) {
            ForEach(Action.allCases, id: \.self) { Text($0.rawValue).tag($0) }
          }.onChange(of: info.wrappedValue.action) { old, new in
            info.wrappedValue.account = nil
            info.wrappedValue.other = nil
            e["parts"] = ""
            e["loanParts"] = ""
            if e.title == old.rawValue { e.title = new.rawValue }
          }
          TextField("Kategori", text: $e.category)
        }
        account(e.kind == .statement ? "Kredi kartı" : "Hesap", info.account)
        if e.kind == .movement && info.wrappedValue.action.paired {
          account(
            info.wrappedValue.action == .debt
              ? "Kredi hesabı" : info.wrappedValue.action == .repay ? "Kredi kartı" : "Diğer hesap",
            info.other, secondary: true)
          if info.wrappedValue.action == .debt && e.revision == 0 && e["series"].isEmpty {
            TextField("Aylık taksit sayısı (isteğe bağlı)", text: $e["loanParts"])
              .onChange(of: e["loanParts"]) { _, text in if !text.isEmpty { e.status = .planned } }
            if !e["loanParts"].isEmpty {
              Text(
                "Toplam geri ödeme aylara bölünür. İlk taksit tarihini aşağıda seç. Taksitler onayladığında bakiyeye yansır. Faiz hesaplanmaz."
              ).font(.caption)
              if let n = Int(e["loanParts"]),
                let parts = try? Ledger.installments(
                  info.wrappedValue.amount, n, info.wrappedValue.currency), let first = parts.first
              {
                Text("İlk taksit · " + info.wrappedValue.currency.format(first)).foregroundStyle(
                  AppColors.accent)
              }
            }
          }
        }
        if [.save, .withdraw].contains(info.wrappedValue.action) {
          account("Birikim hedefi", info.goal, .goal)
        }
        if e.kind == .statement {
          Text(
            "Ekstre bilgilendirme amaçlıdır. Ödemeyi kart hesabından ayrıca kaydet."
          )
          TextField("Asgari ödeme", value: info.minimum, format: .number)
        }
        if e.kind == .movement && info.wrappedValue.action == .purchase && e.revision == 0 {
          TextField("Taksit sayısı", text: $e["parts"])
          if !e["parts"].isEmpty {
            account("Ödeme hesabı", info.other, secondary: true)
            Text("İlk ödeme için son tarih seçin.")
            Picker("Ödeme aralığı", selection: $e["cadence"]) {
              Text("Aylık").tag("")
              Text("Haftalık").tag("week")
              Text("İki haftada bir").tag("fortnight")
            }
          }
        }
      }
    }
  }
}
struct FinanceSummary: View {
  @EnvironmentObject var book: BookModel
  @AppStorage("currency") var currency = Currency.TRY
  var body: some View {
    let c = Calendar.book
    let now = Date()
    let b = Balance(
      book.items, currency, now: now,
      through: c.dateInterval(of: .month, for: now)!.end.addingTimeInterval(-1))
    Section {
      if !book.snapshot.conflicts.isEmpty {
        Text("Finans kayıtlarını uzlaştırın.").foregroundStyle(.red)
      } else if b.accounts.isEmpty {
        Text("Hesap eklenmedi.")
      } else if book.masked {
        Text("Tutarlar gizli")
      } else {
        totals(b)
        ForEach(book.items.filter { $0.kind == .goal && $0.money?.currency == currency }) { x in
          let current = b.allocations[x.id, default: 0]
          let target = x.money!.amount
          Text(
            x.title + " · " + currency.format(current) + " · Kalan "
              + currency.format(target - current))
          ProgressView(
            value: min(1, max(0, NSDecimalNumber(decimal: current / target).doubleValue)))
        }
      }
    } header: {
      HStack {
        Text("Finans · " + currency.rawValue)
        Spacer()
        Button {
          book.hidden.toggle()
        } label: {
          Image(systemName: book.masked ? "eye.slash" : "eye")
        }.accessibilityLabel("Tutarları göster veya gizle")
      }
    }
  }
  func totals(_ b: Balance) -> some View {
    let lines: [(String, Decimal)] = [
      ("Nakit", b.cash), ("Varlıklar", b.assets), ("Borç", b.debt), ("Net", b.assets - b.debt),
      ("Alacak", b.receivable), ("Ayın geliri", b.income), ("Ayın gideri", b.spent),
      ("Nakit akışı", b.flow), ("Bugünkü gider", b.today), ("Beklenen giriş", b.expected),
      ("Bekleyen ödeme", b.outgoing), ("Ay sonu tahmini", b.forecast.last?.balance ?? b.cash),
    ]
    return ForEach(lines, id: \.0) { pair in AppComponents.metric(pair.0, currency.format(pair.1)) }
  }
}
private struct FinanceLedger: View {
  @EnvironmentObject var book: BookModel
  @AppStorage("currency") var currency = Currency.TRY
  @State var start = Date()
  @State var end = Calendar.book.day(.now, 7)
  @State var range = 1
  let c = Calendar.book
  var body: some View {
    if book.protected {
      Button("Finans kilidini aç") { book.authenticate { book.financeOpen = true } }
    } else if !book.snapshot.conflicts.isEmpty && book.hidden {
      Button("Uzlaştırma için tutarları göster") { book.hidden = false }
    } else if !book.snapshot.conflicts.isEmpty {
      List {
        Text("Aynı kaydın farklı sürümleri var. Kullanılacak sürümü seçin.")
        ForEach(Array(book.snapshot.conflicts.keys), id: \.self) { id in
          let rows = book.snapshot.conflicts[id] ?? []
          ForEach(rows.indices, id: \.self) { i in
            let x = rows[i]
            Button(
              x.title + " · " + (x.money.map { $0.currency.format($0.amount) } ?? "") + " · "
                + x.updated.clock + " " + x.notes
            ) { book.save([x]) }
          }
        }
      }
    } else {
      content
    }
  }
  var content: some View {
    let b = Balance(book.items, currency, through: c.day(end, 1).addingTimeInterval(-1))
    return List {
      JournalHeading(page: .finance).listRowSeparator(.hidden)
      Picker("Para birimi", selection: $currency) {
        ForEach(Currency.allCases, id: \.self) { Text($0.rawValue).tag($0) }
      }
      if b.accounts.isEmpty {
        VStack(alignment: .leading, spacing: 14) {
          Image(systemName: "wallet.pass").font(.system(size: 28)).foregroundStyle(AppColors.accent)
          Text("İlk hesabını ekle").font(AppTypography.heading(22)).foregroundStyle(AppColors.ink)
          Text(currency.rawValue + " bakiyeni ve açılış tarihini girerek başlayabilirsin.")
            .foregroundStyle(AppColors.muted)
          Button("Hesap ekle") { book.new(.account) }.buttonStyle(JournalAction())
        }.paper().listRowSeparator(.hidden)
      } else {
        AddRecord(kinds: [.account, .movement, .statement, .goal, .rate])
      }
      if !b.accounts.isEmpty { FinanceSummary() }
      if !book.hidden && !b.accounts.isEmpty {
        Section("Hesaplar") {
          ForEach(book.items.filter { b.accounts[$0.id] != nil }) { x in
            let value = b.balances[x.id, default: 0]
            Button {
              book.edit = x
            } label: {
              AppComponents.metric(x.title, currency.format(value))
            }
            NavigationLink("Hareketler ve mutabakat") { AccountDetail(account: x) }
            if let m = x.money, m.type == .card {
              Text("Kullanılabilir limit " + currency.format(m.limit - value))
            }
          }
        }
        forecast(b)
        Section("Tekrarlı ödeme ve gelirleri onayla") {
          let series = book.items.filter {
            $0.kind == .movement && $0.rule != nil && $0.money?.currency == currency
          }
          ForEach(Schedule.expand(series, c.day(.now, -365), c.day(.now, 31))) { x in
            Button((x.date?.short ?? "") + " · " + x.title) { book.edit = x }
          }
        }
        Section("Hareketler ve diğer kayıtlar") {
          ForEach(
            book.items.reversed().filter {
              $0.kind.finance && $0.kind != .account && $0.money?.currency == currency
            }
          ) { x in
            HStack {
              ItemRow(e: x)
              Text(currency.format(x.money!.amount))
            }
          }
        }
      }
    }
  }
  func forecast(_ b: Balance) -> some View {
    Section("Nakit tahmini") {
      Picker("Aralık", selection: $range) {
        ForEach(
          Array(["Bugün", "7 gün", "Bu ay", "Gelecek ay", "3 ay", "Özel"].enumerated()),
          id: \.offset
        ) { i, label in Text(label).tag(i) }
      }.onChange(of: range) { _, i in
        let month = c.dateInterval(of: .month, for: Date())!.end
        start = i == 3 ? month : .now
        end =
          [
            Date(), c.day(.now, 7), c.day(month, -1),
            c.day(c.date(byAdding: .month, value: 1, to: month)!, -1),
            c.date(byAdding: .month, value: 3, to: .now)!, end,
          ][i]
      }
      DatePicker("Başlangıç", selection: $start, displayedComponents: .date)
      DatePicker("Bitiş", selection: $end, in: c.day(.now)..., displayedComponents: .date)
      ForEach(b.forecast.filter { ($0.entry.start ?? .now) >= c.day(start) }) { row in
        Button {
          book.edit = row.entry
        } label: {
          VStack(alignment: .leading) {
            Text(
              (row.entry.start?.short ?? "") + " · " + row.entry.title + " · "
                + row.entry.status.rawValue)
            Text(
              (row.entry.money?.account.flatMap { book.snapshot.rows[$0]?.title } ?? "") + " · "
                + (row.change > 0 ? "+" : "") + currency.format(row.change) + " → "
                + currency.format(row.balance)
            ).foregroundStyle(row.balance < 0 ? Color.red : .primary)
          }
        }
      }
      AppComponents.metric("Tahmini kapanış", currency.format(b.forecast.last?.balance ?? b.cash))
    }
  }
}

struct AccountDetail: View {
  @EnvironmentObject var book: BookModel
  let account: Entry
  @State var verified: Decimal?
  var body: some View {
    if book.masked {
      Text("Tutarlar gizli")
    } else if let m = account.money {
      let balance = Balance(book.items, m.currency, through: Date()).balances[
        account.id, default: 0]
      let items = book.items.filter {
        $0.money?.account == account.id || $0.money?.other == account.id
      }
      List {
        Section("Mutabakat") {
          AppComponents.metric("Hesaplanan", m.currency.format(balance))
          TextField("Doğrulanmış bakiye", value: $verified, format: .number)
          if let verified, verified != balance {
            let delta = verified - balance
            Button("Düzeltme kaydı oluştur · " + m.currency.format(delta)) {
              var e = Entry(
                kind: .movement, title: "Bakiye düzeltmesi", start: Date(), status: .done)
              e.money = Money(
                currency: m.currency, action: .adjust, amount: delta, account: account.id)
              e.notes =
                "Önceki " + m.currency.format(balance) + " · Doğrulanan "
                + m.currency.format(verified)
              book.edit = e
            }
          }
        }
        Section("Bekleyen hareketler") {
          ForEach(items.filter { $0.open }) { e in
            ItemRow(e: e)
            Text(m.currency.format(e.money!.amount))
          }
        }
        Section("Geçmiş") {
          ForEach(items.reversed().filter { $0.done }) { e in
            ItemRow(e: e)
            Text(m.currency.format(e.money!.amount))
          }
        }
      }.navigationTitle(account.title)
    }
  }
}

struct Finance: View {
  @EnvironmentObject var book: BookModel
  @AppStorage("currency") var currency = Currency.TRY
  @Environment(\.dynamicTypeSize) var type
  var body: some View {
    if book.protected || !book.snapshot.conflicts.isEmpty {
      FinanceLedger()
    } else {
      GeometryReader { geo in
        let width = min(1440, geo.size.width)
        ScrollView {
          VStack(spacing: 14) {
            header
            if book.hidden {
              ContentUnavailableView(
                "Tutarlar gizli", systemImage: "eye.slash",
                description: Text("Görüntülemek için göz simgesine dokun."))
            } else {
              FinanceBoard(
                entries: book.items, currency: currency, width: width,
                compact: type.isAccessibilitySize
              )
              .id(currency)
            }
          }.frame(width: max(1, width - 36)).padding(.bottom, 24).frame(maxWidth: .infinity)
        }
      }.background(BoardBackdrop())
    }
  }
  var header: some View {
    HStack(spacing: 10) {
      Text("Finans").font(AppTypography.heading(24))
      Spacer()
      Picker("Para birimi", selection: $currency) {
        ForEach(Currency.allCases, id: \.self) { Text($0.rawValue).tag($0) }
      }.labelsHidden().fixedSize()
      Button {
        book.hidden.toggle()
      } label: {
        Image(systemName: book.hidden ? "eye.slash" : "eye").frame(width: 32, height: 32)
          .background(AppColors.chip, in: Circle())
      }.buttonStyle(.plain).accessibilityLabel(book.hidden ? "Tutarları göster" : "Tutarları gizle")
      if !book.hidden {
        NavigationLink {
          FinanceLedger().journalPage().navigationTitle("Hesap defteri")
        } label: {
          Label("Hesap defteri", systemImage: "book.closed").labelStyle(.iconOnly)
            .frame(width: 32, height: 32).background(AppColors.chip, in: Circle())
        }.buttonStyle(.plain).help("Tüm kayıtlar, nakit tahmini ve mutabakat")
      }
    }
  }
}

private struct FinanceBoard: View {
  @EnvironmentObject var book: BookModel
  let currency: Currency
  let width: CGFloat
  let compact: Bool
  let b: Balance
  let history: FinanceHistory
  let accounts: [Entry]
  let goals: [Entry]
  @State private var filter = 0
  @State private var selected: UUID?
  let palette = [AppColors.accent, Color.teal, Color.orange, Color.purple, Color.blue]
  init(entries: [Entry], currency: Currency, width: CGFloat, compact: Bool) {
    self.currency = currency
    self.width = width
    self.compact = compact
    let now = Date()
    let end = Calendar.book.dateInterval(of: .month, for: now)!.end.addingTimeInterval(-1)
    b = Balance(entries, currency, now: now, through: end)
    history = FinanceHistory(entries, currency: currency, now: now)
    let rows = entries.filter { $0.money?.currency == currency && $0.deleted == nil }
    accounts = rows.filter { $0.kind == .account && $0.money?.archived == false }
      .sorted { ($0.bankName, $0.title) < ($1.bankName, $1.title) }
    goals = rows.filter { $0.kind == .goal }
  }
  var body: some View {
    VStack(spacing: 12) {
      actions
      if accounts.isEmpty {
        VStack(spacing: 14) {
          OrbitMark().scaleEffect(1.6).padding()
          Text("İlk hesabını ekle").font(AppTypography.heading(24))
          Text(
            "Bankanı seç, hesabına bir ad ver ve açılış bakiyeni gir. İşlemlerini elle kaydedebilirsin."
          ).multilineTextAlignment(.center).foregroundStyle(AppColors.muted)
          Button("Banka hesabı ekle") { create(.checking) }.buttonStyle(JournalAction())
        }.frame(maxWidth: .infinity).padding(.vertical, 38).paper()
      } else {
        let wide = width >= 965 && !compact
        let layout =
          wide
          ? AnyLayout(HStackLayout(alignment: .top, spacing: 12))
          : AnyLayout(VStackLayout(spacing: 12))
        layout {
          VStack(spacing: 12) {
            hero
            trend
            if !goals.isEmpty { savings }
          }.frame(maxWidth: .infinity)
          VStack(spacing: 12) {
            recent
            spending
          }.frame(maxWidth: .infinity)
          VStack(spacing: 12) {
            wallet
            payments
          }.frame(maxWidth: .infinity)
        }
        accountsView
        NavigationLink("Tüm kayıtlar, tahmin ve mutabakat ↗") {
          FinanceLedger().journalPage().navigationTitle("Hesap defteri")
        }.buttonStyle(BoardButton())
      }
    }
  }
  func create(_ type: AccountType, bank: String = "") {
    book.new(.account)
    book.edit?.money?.type = type
    book.edit?["institution"] = bank
  }
  func movement(_ action: Action, target: Entry? = nil, plan: Bool = false) {
    book.new(.movement, action: action)
    guard var x = book.edit else { return }
    let source =
      accounts.first { $0.id == x.money?.account && $0.money?.type.liquid == true }
      ?? accounts.first { $0.money?.type.liquid == true }
    x.money?.account = action == .purchase ? target?.id : source?.id
    if action.paired { x.money?.other = target?.id }
    if let target { x.title = target.title + " · " + (plan ? "Taksit" : action.rawValue) }
    if plan {
      x.status = .planned
      x["loanParts"] = "1"
      x.money?.amount = max(0, target.flatMap { b.balances[$0.id] } ?? 0)
    }
    book.edit = x
  }
  func statement(_ card: Entry) {
    book.new(.statement)
    guard var x = book.edit else { return }
    x.title = card.title + " · Ekstre"
    x.money?.account = card.id
    let cut = BankCatalog.nextDay(Int(card["cutDay"]) ?? 0, from: .now) ?? Calendar.book.day(.now)
    x.start = cut
    x.deadline = BankCatalog.nextDay(Int(card["dueDay"]) ?? 0, from: Calendar.book.day(cut, 1))
    book.edit = x
  }
  var actions: some View {
    let layout =
      width > 820 && !compact
      ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 8))
    return layout {
      HStack {
        Button("+ Hesap") { create(.checking) }
        Button("+ Kart") { create(.card) }
        Button("+ Kredi") { create(.debt) }
      }.buttonStyle(BoardButton(primary: true))
      if !accounts.isEmpty {
        if width > 820 && !compact { Spacer() }
        HStack {
          Button("Gelir") { movement(.income) }
          Button("Gider") { movement(.expense) }
          Button("Transfer") { movement(.transfer) }
          Button("Hedef") { book.new(.goal) }
        }.buttonStyle(BoardButton())
      }
    }
  }
  func number(_ amount: Decimal, _ size: CGFloat) -> some View {
    Text(currency.format(amount)).font(.system(size: size, weight: .bold, design: .rounded))
      .monospacedDigit().lineLimit(1).minimumScaleFactor(0.48)
  }
  var hero: some View {
    VStack(alignment: .leading, spacing: 15) {
      Label("NET VARLIK", systemImage: "globe.europe.africa.fill").font(.caption.bold()).tracking(
        1.2)
      number(b.assets - b.debt, 34)
      HStack {
        VStack(alignment: .leading) {
          Text("Nakit").font(.caption)
          number(b.cash, 15)
        }
        Spacer()
        VStack(alignment: .trailing) {
          Text("Borç").font(.caption)
          number(b.debt, 15)
        }
      }
      Divider()
      HStack {
        VStack(alignment: .leading) {
          Label("Ayın geliri", systemImage: "arrow.down.left").font(.caption)
          number(b.income, 17)
        }
        Spacer()
        VStack(alignment: .trailing) {
          Label("Ayın gideri", systemImage: "arrow.up.right").font(.caption)
          number(b.spent, 17)
        }
      }
    }.padding(18).foregroundStyle(AppColors.deep)
      .background(
        LinearGradient(
          colors: [
            Color(red: 0.85, green: 1, blue: 0.7), Color(red: 0.43, green: 0.86, blue: 0.7),
          ], startPoint: .topLeading, endPoint: .bottomTrailing)
      )
      .clipShape(RoundedRectangle(cornerRadius: 19))
  }
  var trend: some View {
    BoardTile("Nakit görünümü", "chart.bar.fill", "6 ay") {
      HStack {
        Label("Gelir", systemImage: "circle.fill").foregroundStyle(AppColors.accent)
        Label("Net gider", systemImage: "circle.fill").foregroundStyle(AppColors.orange)
      }.font(.caption)
      Chart(history.months) { month in
        BarMark(
          x: .value("Ay", month.id.label("MMM")),
          y: .value("Gelir", NSDecimalNumber(decimal: month.income).doubleValue)
        )
        .position(by: .value("Tür", "Gelir")).foregroundStyle(AppColors.accent).cornerRadius(3)
        BarMark(
          x: .value("Ay", month.id.label("MMM")),
          y: .value("Net gider", NSDecimalNumber(decimal: month.expense).doubleValue)
        )
        .position(by: .value("Tür", "Gider")).foregroundStyle(AppColors.orange).cornerRadius(3)
      }.chartLegend(.hidden).frame(height: 132)
      Divider()
      Text("Ay sonu nakit tahmini").font(.caption).foregroundStyle(AppColors.muted)
      number(b.forecast.last?.balance ?? b.cash, 18)
    }.fixedSize(horizontal: false, vertical: true)
  }
  var spending: some View {
    let sorted = history.categories.sorted { $0.value > $1.value }
    let total = sorted.reduce(Decimal.zero) { $0 + $1.value }
    var groups = sorted.prefix(4).map { ($0.key, $0.value) }
    if sorted.count > 4 {
      groups.append(
        ("Kalan kategoriler", sorted.dropFirst(4).reduce(Decimal.zero) { $0 + $1.value }))
    }
    return BoardTile("Harcama dağılımı", "chart.pie", "Bu ay") {
      if groups.isEmpty {
        empty("Gider ve kart harcamaların burada görünecek.")
      } else {
        Chart(Array(groups.indices), id: \.self) { i in
          SectorMark(
            angle: .value("Tutar", NSDecimalNumber(decimal: groups[i].1).doubleValue),
            innerRadius: .ratio(0.78), angularInset: 1.5
          )
          .foregroundStyle(palette[i]).cornerRadius(3)
        }.frame(height: 116).overlay { number(total, 14).frame(width: 82) }
        ForEach(groups.indices, id: \.self) { i in
          HStack {
            Circle().fill(palette[i]).frame(width: 8, height: 8)
            Text(groups[i].0).lineLimit(1)
            Spacer()
            number(groups[i].1, 13)
          }
        }
        Text("İadeler düşülmeden önce").font(.caption).foregroundStyle(AppColors.muted)
      }
    }.fixedSize(horizontal: false, vertical: true)
  }
  var savings: some View {
    BoardTile("Birikim hedefleri", "target") {
      ForEach(goals) { goal in
        let value = b.allocations[goal.id, default: 0]
        let target = goal.money?.amount ?? 0
        Button(goal.title) { book.edit = goal }.buttonStyle(.plain)
        ProgressView(
          value: target > 0
            ? min(1, max(0, NSDecimalNumber(decimal: value / target).doubleValue)) : 0)
        Text(currency.format(value) + " / " + currency.format(target)).font(.caption)
      }
      Button("Katkı ekle") { movement(.save) }.buttonStyle(BoardButton())
    }.fixedSize(horizontal: false, vertical: true)
  }
  func empty(_ text: String) -> some View {
    Text(text).font(.callout).foregroundStyle(AppColors.muted).padding(.vertical, 14)
  }
  var recent: some View {
    let matches = history.recent.filter { x in
      guard let m = x.money else { return false }
      return filter == 0
        || (filter == 1 ? m.action == .income : [.purchase, .expense, .refund].contains(m.action))
    }
    return BoardTile("Son işlemler", "arrow.left.arrow.right") {
      Picker("İşlemler", selection: $filter) {
        Text("Tümü").tag(0)
        Text("Gelir").tag(1)
        Text("Gider").tag(2)
      }.labelsHidden().pickerStyle(.segmented)
      if matches.isEmpty { empty("Bu filtrede tamamlanan işlem yok.") }
      ForEach(matches.prefix(5)) { x in
        if let m = x.money {
          Button {
            book.edit = x
          } label: {
            HStack(spacing: 8) {
              Image(
                systemName: m.action == .income
                  ? "arrow.down.left"
                  : m.action == .purchase ? "creditcard" : "arrow.left.arrow.right"
              )
              .frame(width: 30, height: 30).background(AppColors.chip, in: Circle())
              VStack(alignment: .leading, spacing: 3) {
                Text(x.title).font(.callout.bold()).lineLimit(1)
                Text((x.start?.label("d MMM") ?? "") + " · " + m.action.rawValue).font(.caption)
                  .foregroundStyle(AppColors.muted).lineLimit(1)
              }
              Spacer(minLength: 0)
              number(m.amount, 14).foregroundStyle(
                m.action == .income ? AppColors.accent : AppColors.ink)
            }.padding(.vertical, 3).contentShape(Rectangle())
          }.buttonStyle(.plain)
        }
      }
    }.fixedSize(horizontal: false, vertical: true)
  }
  var cards: [Entry] {
    accounts.filter {
      $0.money?.type == .card || ($0.money?.type.liquid == true && !$0["network"].isEmpty)
    }
  }
  @ViewBuilder var wallet: some View {
    if let card = cards.first(where: { $0.id == selected }) ?? cards.first, let m = card.money {
      let value = b.balances[card.id, default: 0]
      VStack(alignment: .leading, spacing: 12) {
        HStack {
          Text(card.bankName).font(.headline).lineLimit(1)
          Spacer()
          if cards.count > 1 {
            Button {
              let i = cards.firstIndex(where: { $0.id == card.id }) ?? 0
              selected = cards[(i + 1) % cards.count].id
            } label: {
              Image(systemName: "arrow.right.circle.fill").font(.title2)
            }
            .buttonStyle(.plain).accessibilityLabel("Sonraki kart")
          }
        }
        Button {
          book.edit = card
        } label: {
          VStack(alignment: .leading, spacing: 5) {
            Text(card.title).font(.callout)
            number(value, 26)
            Text(m.type == .card ? "Güncel kart borcu" : "Hesap bakiyesi").font(.caption)
            Text(card.cardLabel).font(.caption.monospacedDigit())
          }
        }.buttonStyle(.plain)
        if m.type == .card {
          if m.limit > 0 {
            ProgressView(
              value: max(0, min(1, NSDecimalNumber(decimal: value / m.limit).doubleValue))
            ).tint(.white)
            Text("Kullanılabilir limit  " + currency.format(max(0, m.limit - value))).font(.caption)
          }
          Text("Kesim  " + dayText(card["cutDay"]) + "     Son ödeme  " + dayText(card["dueDay"]))
            .font(.caption)
          HStack {
            Button("Harcama") { movement(.purchase, target: card) }
            Button("Ekstre") { statement(card) }
            Button("Ödeme") { movement(.repay, target: card) }
          }.buttonStyle(BoardButton())
        }
      }.foregroundStyle(.white).padding(17).frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topTrailing) {
          OrbitMark().scaleEffect(3.8).opacity(0.19).padding(45).allowsHitTesting(false)
        }
        .background(
          LinearGradient(
            colors: [Color(red: 0.15, green: 0.46, blue: 0.37), AppColors.deep],
            startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 19))
    }
  }
  func dayText(_ text: String) -> String { text.isEmpty ? "—" : "Ayın " + text + ". günü" }
  var payments: some View {
    BoardTile("Ödemeler", "calendar.badge.clock") {
      if history.upcoming.isEmpty { empty("Bekleyen ekstre veya yakın tarihli ödeme yok.") }
      ForEach(history.upcoming.prefix(5)) { x in
        let date = FinanceHistory.due(x)
        Button {
          book.edit = x
        } label: {
          HStack {
            VStack(alignment: .leading, spacing: 4) {
              Text(x.title).lineLimit(1).font(.callout.bold())
              Text(date.label("d MMM yyyy") + (x.kind == .statement ? " · Ekstre" : " · Plan"))
                .font(.caption).foregroundStyle(
                  date < Calendar.book.day(.now) ? AppColors.orange : AppColors.muted)
              if x.kind == .statement, let m = x.money, m.minimum > 0 {
                Text("Asgari " + currency.format(m.minimum)).font(.caption)
              }
            }
            Spacer()
            number(x.money?.amount ?? 0, 14)
          }.contentShape(Rectangle())
        }.buttonStyle(.plain)
      }
      Text(
        "Ödemeyi yaptıysan planlanan kaydı açıp Tamamlandı olarak işaretle. Ekstreler bakiyeyi etkilemez."
      ).font(.caption).foregroundStyle(AppColors.muted)
    }.fixedSize(horizontal: false, vertical: true)
  }
  func hasPlan(_ account: Entry) -> Bool {
    book.items.contains {
      $0.kind == .movement && $0.money?.action == .debt && $0.money?.other == account.id && $0.open
    }
  }
  var accountsView: some View {
    let groups = Dictionary(grouping: accounts, by: \.bankName)
    return VStack(alignment: .leading, spacing: 12) {
      Text("Bankalar ve hesaplar").font(.title3.bold())
      LazyVGrid(
        columns: [GridItem(.adaptive(minimum: compact ? 230 : 316), spacing: 12, alignment: .top)],
        alignment: .leading, spacing: 12
      ) {
        ForEach(groups.keys.sorted(), id: \.self) { bank in
          VStack(alignment: .leading, spacing: 12) {
            HStack {
              Label(bank, systemImage: "building.columns.fill").font(.headline)
              Spacer()
              Button("+ Hesap") { create(.checking, bank: bank == "Diğer hesaplar" ? "" : bank) }
                .buttonStyle(BoardButton())
            }
            ForEach(groups[bank] ?? []) { x in
              Divider()
              Button {
                book.edit = x
              } label: {
                HStack {
                  VStack(alignment: .leading, spacing: 3) {
                    Text(x.title).font(.callout.bold())
                    Text(
                      x.money?.type == .debt && !x["loanType"].isEmpty
                        ? x["loanType"] + " kredisi" : x.money?.type.rawValue ?? ""
                    ).font(.caption).foregroundStyle(AppColors.muted)
                  }
                  Spacer()
                  number(b.balances[x.id, default: 0], 15)
                  Image(systemName: "pencil").foregroundStyle(AppColors.accent)
                }.contentShape(Rectangle())
              }.buttonStyle(.plain)
              HStack {
                NavigationLink("Hareketler") { AccountDetail(account: x) }.buttonStyle(
                  BoardButton())
                if x.money?.type == .debt {
                  Button("Taksit planla") { movement(.debt, target: x, plan: true) }.buttonStyle(
                    BoardButton(primary: true)
                  )
                  .disabled(b.balances[x.id, default: 0] <= 0 || hasPlan(x))
                  Button("Öde") { movement(.debt, target: x) }.buttonStyle(BoardButton())
                }
                if x.money?.type == .card {
                  Button("Ekstre ekle") { statement(x) }.buttonStyle(BoardButton())
                }
              }
              if x.money?.type == .debt && hasPlan(x) {
                Text("Ödeme planı var. Taksitlerini Hareketler’den düzenleyebilirsin.").font(
                  .caption
                ).foregroundStyle(AppColors.muted)
              }
            }
          }.paper()
        }
      }
    }
  }
}
