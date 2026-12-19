import SwiftUI

extension AppColors {
  static let lime = Color.paperTone(0x227844, 0xCAFFA7)
  static let tile = Color.paperTone(0xFFFFFF, 0x162F27)
  static let rim = Color.paperTone(0xB4D1BF, 0x416152)
  static let chip = Color.paperTone(0xDAEDE1, 0x29463B)
  static let glow = Color.paperTone(0xCBEDDA, 0x24563C)
  static let deep = Color(red: 0.035, green: 0.13, blue: 0.095)
}
extension Font {
  static func impact(_ size: CGFloat) -> Font {
    .system(size: size, weight: .black).width(.compressed)
  }
}
struct BoardBackdrop: View {
  var body: some View {
    ZStack {
      AppColors.canvas
      RadialGradient(
        colors: [AppColors.glow, .clear], center: .topLeading, startRadius: 10, endRadius: 650)
      RadialGradient(
        colors: [AppColors.glow.opacity(0.82), .clear], center: .bottomTrailing, startRadius: 10,
        endRadius: 510)
    }.ignoresSafeArea().allowsHitTesting(false)
  }
}
private struct BoardSelection: EnvironmentKey {
  static let defaultValue = Binding.constant("")
}
extension EnvironmentValues {
  var boardSelection: Binding<String> {
    get { self[BoardSelection.self] }
    set { self[BoardSelection.self] = newValue }
  }
}
private struct CardSelection: ViewModifier {
  @Environment(\.boardSelection) private var selection
  let name: String
  func body(content: Content) -> some View {
    let selected = selection.wrappedValue == name
    content.contentShape(RoundedRectangle(cornerRadius: 17))
      .simultaneousGesture(TapGesture().onEnded { selection.wrappedValue = name })
      .overlay {
        if selected {
          RoundedRectangle(cornerRadius: 17, style: .continuous)
            .strokeBorder(AppColors.accent, lineWidth: 2.5).allowsHitTesting(false)
        }
      }
      .accessibilityAddTraits(selected ? .isSelected : [])
  }
}
extension View {
  func boardCard(_ name: String) -> some View { modifier(CardSelection(name: name)) }
}
struct BoardTile<Content: View>: View {
  @Environment(\.boardSelection) private var selection
  var name: String
  var icon: String
  var detail: String
  var highlight: Bool
  @ViewBuilder var content: Content
  init(
    _ name: String, _ icon: String, _ detail: String = "", highlight: Bool = false,
    @ViewBuilder content: () -> Content
  ) {
    self.name = name
    self.icon = icon
    self.detail = detail
    self.highlight = highlight
    self.content = content()
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 11) {
      HStack(spacing: 7) {
        Image(systemName: selection.wrappedValue == name ? "checkmark.circle.fill" : icon).font(
          .system(size: 11, weight: .bold)
        )
        .foregroundStyle(AppColors.accent).frame(width: 23, height: 23)
        .background(AppColors.accent.opacity(0.13), in: RoundedRectangle(cornerRadius: 7))
        Text(name.uppercased(with: Locale(identifier: "tr_TR")))
          .font(.system(size: 10.5, weight: .bold)).tracking(1.35)
        Spacer(minLength: 0)
        if !detail.isEmpty {
          Text(detail).font(.caption.monospacedDigit()).foregroundStyle(AppColors.muted)
        }
      }.lineLimit(1).minimumScaleFactor(0.74)
      content
    }.padding(15).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .background {
        LinearGradient(
          colors: [highlight ? AppColors.glow : AppColors.tile, AppColors.sheet.opacity(0.84)],
          startPoint: .topLeading, endPoint: .bottomTrailing)
      }
      .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(
          AppColors.rim.opacity(0.75), lineWidth: 0.8
        ).allowsHitTesting(false)
      }.boardCard(name)
  }
}
struct BoardButton: ButtonStyle {
  var primary = false
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(.system(size: 12, weight: .semibold))
      .lineLimit(1).minimumScaleFactor(0.78).padding(.horizontal, 11).frame(minHeight: 29)
      .foregroundStyle(primary ? AppColors.canvas : AppColors.ink)
      .background(primary ? AppColors.accent : AppColors.chip, in: Capsule())
      .shadow(color: primary ? AppColors.accent.opacity(0.2) : .clear, radius: 6)
      .contentShape(Capsule()).opacity(configuration.isPressed ? 0.64 : 1)
  }
}
struct BoardRing: View {
  var value: Int
  var maximum: Int
  var color: Color = AppColors.accent
  var body: some View {
    ZStack {
      Circle().stroke(color.opacity(0.22), lineWidth: 5)
      Circle().trim(from: 0, to: min(1, CGFloat(value) / CGFloat(max(1, maximum))))
        .stroke(color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
        .rotationEffect(.degrees(-90))
    }.padding(3).accessibilityHidden(true)
  }
}
struct ThinBar: View {
  let value: Int
  let maximum: Int
  var color: Color = AppColors.accent
  var body: some View {
    GeometryReader { geo in
      Capsule().fill(color.opacity(0.17)).overlay(alignment: .leading) {
        Capsule().fill(color).frame(
          width: geo.size.width * min(1, max(0, CGFloat(value) / CGFloat(max(1, maximum)))))
      }
    }.frame(height: 5).accessibilityHidden(true)
  }
}
struct RoundMark: View {
  var done: Bool
  var body: some View {
    Image(systemName: done ? "checkmark.circle.fill" : "circle")
      .font(.system(size: 18, weight: .medium)).foregroundStyle(
        done ? AppColors.lime : AppColors.muted
      )
      .frame(width: 24, height: 24).contentShape(Rectangle())
  }
}
