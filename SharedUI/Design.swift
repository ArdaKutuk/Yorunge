import SwiftUI

enum AppColors {
  static let palette: [Color] = [
    .blue, .orange, .purple, .green, .pink, .red, .teal, .indigo, .brown,
  ]
  static func color(_ e: Entry, _ items: [Entry]) -> Color {
    if let cat = items.first(where: { $0.kind == .category && $0.title == e.category }),
      let i = Int(cat["color"]), palette.indices.contains(i)
    {
      return palette[i]
    }
    switch e.category {
    case "İş": return .paperTone(0x986510, 0xFFD385)
    case "Spor": return accent
    case "Okul": return orange
    case Category.learning: return .paperTone(0x7253B1, 0xCCB6FF)
    case "Sosyal": return .paperTone(0xAB476D, 0xF39CBB)
    case Category.language: return .paperTone(0x3C65A2, 0xA3C6FA)
    default: return accent
    }
  }
}
enum AppTypography {
  static let section = Font.headline
  static let time = Font.callout.monospacedDigit()
}
enum AppSpacing { static let normal: CGFloat = 12 }
enum AppRadius { static let small: CGFloat = 6 }
enum AppLayout { static let editor: CGFloat = 540 }
enum AppIcons {
  static let add = "plus"
  static let check = "checkmark.circle.fill"
}
enum AppTheme {
  static func scheme(_ s: String) -> ColorScheme? {
    s == "Açık" ? .light : s == "Koyu" ? .dark : nil
  }
}
enum AppComponents {
  static func metric(_ title: String, _ value: String) -> some View {
    LabeledContent(title, value: value).monospacedDigit()
  }
}
enum Page: String, CaseIterable, Identifiable {
  case home = "Ana Sayfa"
  case calendar = "Takvim"
  case inbox = "Gelen Kutusu"
  case education = "Kurslar"
  case language = "Dil çalışmaları"
  case academic = "Dersler"
  case graduate = "Başvurular"
  case fitness = "Spor"
  case finance = "Finans"
  case stats = "İstatistikler"
  case trash = "Çöp Kutusu"
  case settings = "Ayarlar"
  case focus = "Odak"
  case notes = "Notlar"
  var id: String { rawValue }
  var icon: String {
    [
      "house", "calendar", "tray", "graduationcap", "text.book.closed", "building.columns",
      "building.2", "figure.strengthtraining.traditional", "wallet.pass", "chart.bar", "trash",
      "gear", "timer", "note.text",
    ][Self.allCases.firstIndex(of: self)!]
  }
  static let optional: [Page] = [.education, .language, .academic, .graduate, .fitness, .finance]
  static let groups: [(String, [Page])] = [
    ("GENEL", [.home, .calendar, .inbox, .notes, .focus]),
    ("EĞİTİM", [.education, .language, .academic, .graduate]),
    ("YAŞAM", [.fitness, .finance]), ("ANALİZ", [.stats]), ("DİĞER", [.trash, .settings]),
  ]
}
// Finish dismissing the type chooser before presenting the editor.
struct RecordChooser<Choices: View>: View {
  let title: String
  @ViewBuilder let choices: Choices
  @State private var showing = false
  @State private var pending: (() -> Void)?
  var body: some View {
    Button(title, systemImage: "plus") { showing = true }
      .sheet(
        isPresented: $showing,
        onDismiss: {
          let action = pending
          pending = nil
          action?()
        }
      ) {
        VStack(alignment: .leading, spacing: 18) {
          HStack {
            Text("Yeni kayıt").font(.title2.bold())
            Spacer()
            Button("Vazgeç", role: .cancel) { showing = false }
          }
          ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 138), spacing: 10)], spacing: 10) {
              choices
            }.environment(
              \.chooseRecord,
              { action in
                pending = action
                showing = false
              })
          }
        }.padding(20).background(AppColors.canvas)
          #if os(macOS)
            .frame(width: 430, height: 340)
          #else
            .presentationDetents([.medium, .large])
          #endif
      }
  }
}
private struct ChooseRecord: EnvironmentKey {
  static let defaultValue: (@escaping () -> Void) -> Void = { action in action() }
}
extension EnvironmentValues {
  fileprivate var chooseRecord: (@escaping () -> Void) -> Void {
    get { self[ChooseRecord.self] }
    set { self[ChooseRecord.self] = newValue }
  }
}
struct RecordType: View {
  @Environment(\.chooseRecord) private var choose
  let title: String
  let action: () -> Void
  init(_ title: String, action: @escaping () -> Void) {
    self.title = title
    self.action = action
  }
  var body: some View {
    Button {
      choose(action)
    } label: {
      Label(title, systemImage: "plus.circle").font(.body.weight(.medium))
        .foregroundStyle(AppColors.accent).padding(10)
        .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
        .background(AppColors.chip, in: RoundedRectangle(cornerRadius: 12))
    }.buttonStyle(.plain)
  }
}
struct AddRecord: View {
  @EnvironmentObject var book: BookModel
  var kinds: [Kind]
  var parent: Entry?
  var category: String? = nil
  var body: some View {
    RecordChooser(title: "Ekle") {
      ForEach(kinds, id: \.self) { kind in
        RecordType(kind.rawValue) { book.new(kind, parent: parent, category: category) }
      }
    }
  }
}
struct Issue: ViewModifier {
  @EnvironmentObject var book: BookModel
  func body(content: Content) -> some View {
    content.alert(
      "Yörünge",
      isPresented: Binding(get: { !book.message.isEmpty }, set: { if !$0 { book.message = "" } })
    ) {
      Button("Tamam") { book.message = "" }
    } message: {
      Text(book.message)
    }
  }
}

extension Page {
  static func module(_ e: Entry) -> Page? {
    if e.kind.finance { return .finance }
    if e.kind.language || e.category == Category.language { return .language }
    if e.category == "Okul" { return .academic }
    switch e.kind {
    case .workout, .exercise, .set, .routine: return .fitness
    case .study, .lesson, .chapter, .course: return .education
    case .exam, .assignment, .subject, .project, .milestone: return .academic
    case .program, .requirement: return .graduate
    case .vacation, .important, .note, .review: return .notes
    default: return nil
    }
  }
}

// Adaptive surface and content colors.
extension Color {
  static func paperTone(_ light: Int, _ dark: Int) -> Color {
    func channels(_ value: Int) -> (CGFloat, CGFloat, CGFloat) {
      (
        CGFloat(value >> 16 & 255) / 255, CGFloat(value >> 8 & 255) / 255,
        CGFloat(value & 255) / 255
      )
    }
    #if os(macOS)
      return Color(
        nsColor: NSColor(name: nil) { appearance in
          let rgb = channels(
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light)
          return NSColor(srgbRed: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1)
        })
    #else
      return Color(
        uiColor: UIColor { trait in
          let rgb = channels(trait.userInterfaceStyle == .dark ? dark : light)
          return UIColor(red: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1)
        })
    #endif
  }
}
extension AppColors {
  static let canvas = Color.paperTone(0xEDF4EF, 0x071510)
  static let sheet = Color.paperTone(0xFFFFFF, 0x142A23)
  static let margin = Color.paperTone(0xE5F0E9, 0x0A1D17)
  static let rule = Color.paperTone(0xCEDFD3, 0x2E493E)
  static let ink = Color.paperTone(0x102D24, 0xF4FFF6)
  static let muted = Color.paperTone(0x46675C, 0xA8C5B8)
  static let accent = Color.paperTone(0x116346, 0xA4F7C8)
  static let binding = Color.paperTone(0x146449, 0x216C4C)
  static let note = Color.paperTone(0xE1F3DD, 0x1C392C)
  static let orange = Color.paperTone(0xB84023, 0xFF9D84)
  static func paper(for e: Entry) -> Color {
    switch e.category {
    case Category.language: return .paperTone(0xEAF1FB, 0x253547)
    case "Okul": return .paperTone(0xFBEDE5, 0x422F28)
    case Category.learning: return .paperTone(0xF0ECFB, 0x362F49)
    case "İş": return .paperTone(0xFBF1D4, 0x393321)
    case "Sosyal": return .paperTone(0xF9EAF0, 0x422D37)
    default: return .paperTone(0xEEE9FF, 0x30274C)
    }
  }
}
extension AppTypography {
  static func heading(_ size: CGFloat) -> Font {
    .system(size: size, weight: .bold, design: .default)
  }
}
extension View {
  func paper(_ fill: Color = AppColors.sheet, padding: CGFloat = 18) -> some View {
    self.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
      .background(fill, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(
          AppColors.rule, lineWidth: 0.8
        ).allowsHitTesting(false)
      }
  }
  func journalPage() -> some View {
    self.scrollContentBackground(.hidden).background(AppColors.canvas).tint(AppColors.accent)
  }
}
struct JournalHeading: View {
  let page: Page
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(Page.groups.first { $0.1.contains(page) }?.0 ?? "GENEL").tracking(1.5).font(
        .system(size: 10.5, weight: .semibold)
      ).foregroundStyle(AppColors.muted)
      Text(page.rawValue).font(AppTypography.heading(29)).foregroundStyle(AppColors.ink)
        .minimumScaleFactor(0.8)
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}
struct JournalAction: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(.callout.weight(.semibold)).foregroundStyle(.white)
      .padding(.horizontal, 15).padding(.vertical, 9).background(AppColors.binding, in: Capsule())
      .opacity(configuration.isPressed ? 0.75 : 1)
  }
}
