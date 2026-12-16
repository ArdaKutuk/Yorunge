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
struct AddMenu: View {
  @EnvironmentObject var book: BookModel
  var kinds: [Kind]
  var parent: Entry?
  var category: String? = nil
  var body: some View {
    Menu {
      ForEach(kinds, id: \.self) { kind in
        Button(kind.rawValue) { book.new(kind, parent: parent, category: category) }
      }
    } label: {
      Label("Ekle", systemImage: AppIcons.add)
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
  static let canvas = Color.paperTone(0xF4F4FB, 0x0B0B14)
  static let sheet = Color.paperTone(0xFFFFFF, 0x151522)
  static let margin = Color.paperTone(0xECECF7, 0x10101C)
  static let rule = Color.paperTone(0xE1DFEF, 0x29293D)
  static let ink = Color.paperTone(0x211E38, 0xF5F4FF)
  static let muted = Color.paperTone(0x686580, 0xB1AFC9)
  static let accent = Color.paperTone(0x6841C5, 0xBBA4FF)
  static let binding = Color.paperTone(0x6945D4, 0x7750DA)
  static let note = Color.paperTone(0xFFEFE4, 0x302335)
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
struct JournalSidebar: View {
  @EnvironmentObject var book: BookModel
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        HStack(spacing: 9) {
          OrbitMark()
          Text("Yörünge").font(AppTypography.heading(25)).tracking(-0.8)
        }.padding(.leading, 9).padding(.vertical, 5)
        ForEach(book.navigationGroups, id: \.0) { group in
          VStack(alignment: .leading, spacing: 3) {
            Text(group.0).font(.system(size: 10, weight: .semibold)).tracking(1.25)
              .foregroundStyle(AppColors.muted).padding(.leading, 12).padding(.bottom, 4)
            ForEach(group.1) { link($0) }
          }
        }
      }.padding(.horizontal, 12).padding(.vertical, 15)
    }.foregroundStyle(AppColors.ink).background(AppColors.margin.ignoresSafeArea())
  }
  func link(_ p: Page) -> some View {
    let selected = book.page == p
    return Button {
      book.page = p
    } label: {
      HStack(spacing: 10) {
        Image(systemName: p.icon).font(.system(size: 14, weight: .medium)).frame(width: 19)
        Text(p.rawValue).font(.system(size: 13.5, weight: selected ? .semibold : .medium))
          .lineLimit(1).minimumScaleFactor(0.85)
        Spacer(minLength: 0)
        if p == .focus && book.session != nil { Circle().fill(.orange).frame(width: 7, height: 7) }
      }.foregroundStyle(selected ? Color.white : AppColors.ink)
        .padding(.horizontal, 11).frame(minHeight: 34).contentShape(Rectangle())
        .background(selected ? AppColors.binding : .clear, in: RoundedRectangle(cornerRadius: 9))
    }.buttonStyle(.plain).accessibilityLabel(p.rawValue).accessibilityAddTraits(
      selected ? .isSelected : [])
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
