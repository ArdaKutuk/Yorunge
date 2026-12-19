import SwiftUI

struct OrbitSky: View {
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.scenePhase) private var phase

  private static let art: Image? = {
    let url = Bundle.main.url(forResource: "Orbit", withExtension: "png")
    #if os(macOS)
      let source =
        url
        ?? (ProcessInfo.processInfo.arguments.contains("-UITest")
          ? URL(fileURLWithPath: "Resources/Orbit.png") : nil)
      guard let source, let image = NSImage(contentsOf: source) else { return nil }
      return Image(nsImage: image)
    #else
      guard let url, let image = UIImage(contentsOfFile: url.path) else { return nil }
      return Image(uiImage: image)
    #endif
  }()
  var body: some View {
    GeometryReader { proxy in
      let w = proxy.size.width
      let h = proxy.size.height
      let width = max(w, h * 2400 / 660)
      let height = width * 660 / 2400
      let x = min(w * 0.84, max(w * 0.734, w - h * 0.95))
      let center = min(x, width * 0.734)
      ZStack(alignment: .topLeading) {
        Color(red: 0.027, green: 0.092, blue: 0.069)
        Self.art?.resizable().frame(width: width, height: height)
          .position(x: center - width * 0.234, y: h / 2)
        if !reduced && phase == .active {
          OrbitLights(center: CGPoint(x: center, y: h / 2), radius: height * 0.424)
        }
        if w < 670 {
          LinearGradient(
            colors: [.black.opacity(0.8), .black.opacity(0.54), .clear],
            startPoint: .leading, endPoint: .trailing)
        }
      }.frame(width: w, height: h).clipped()
    }.accessibilityHidden(true).allowsHitTesting(false)
  }
}

private struct OrbitLights: View {
  let center: CGPoint
  let radius: CGFloat
  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 24)) { frame in
      Canvas { ctx, size in
        let t = frame.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 180)
        let theta = t * .pi / 9
        let a = 2.085 * cos(theta)
        let b = 0.228 * 2.085 * sin(theta)
        let dx = a * cos(0.30) + b * sin(0.30)
        let dy = b * cos(0.30) - a * sin(0.30)
        if b >= 0 || a * a + b * b > 1 {
          let p = CGPoint(x: center.x + radius * dx, y: center.y + radius * dy)
          let glow = Gradient(colors: [.white, .mint.opacity(0.45), .clear])
          ctx.blendMode = .plusLighter
          ctx.fill(
            Path(ellipseIn: CGRect(x: p.x - 16, y: p.y - 16, width: 32, height: 32)),
            with: .radialGradient(glow, center: p, startRadius: 1, endRadius: 16))
        }
        for i in 1...42 {
          let x = Double(i * 211 % 101) / 101 * size.width
          let y = Double(i * 43 % 89) / 89 * size.height
          if hypot(x - center.x, y - center.y) < radius { continue }
          let k = (1 + sin(t * .pi / 3 + Double(i))) * 0.5
          ctx.fill(
            Path(ellipseIn: CGRect(x: x, y: y, width: 1.6, height: 1.6)),
            with: .color(.white.opacity(k * 0.7)))
        }
      }
    }
  }
}

struct OrbitMark: View {
  var body: some View {
    ZStack {
      Circle().fill(
        LinearGradient(
          colors: [AppColors.lime, AppColors.accent, AppColors.binding],
          startPoint: .topLeading, endPoint: .bottomTrailing)
      ).frame(width: 25, height: 25)
      Ellipse().stroke(AppColors.accent, lineWidth: 1.6).frame(width: 39, height: 11)
        .rotationEffect(.degrees(-28))
      Circle().fill(AppColors.lime).frame(width: 5, height: 5).offset(x: 10, y: -14)
    }.frame(width: 38, height: 36).accessibilityHidden(true)
  }
}

#if os(macOS)
extension OrbitMark {
  static let menuIcon: NSImage = {
    let icon = NSImage(size: NSSize(width: 22, height: 18), flipped: false) { _ in
      NSColor.black.set()
      NSBezierPath(ovalIn: NSRect(x: 4.6, y: 2.6, width: 12.8, height: 12.8)).fill()
      NSBezierPath(ovalIn: NSRect(x: 15, y: 14.6, width: 3, height: 3)).fill()
      let ring = NSBezierPath(ovalIn: NSRect(x: -10.4, y: -3.3, width: 20.8, height: 6.6))
      var transform = AffineTransform()
      transform.translate(x: 11, y: 9)
      transform.rotate(byDegrees: 28)
      ring.transform(using: transform)
      ring.lineWidth = 1.7
      ring.stroke()
      return true
    }
    icon.isTemplate = true
    return icon
  }()
}
#endif
