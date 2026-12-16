import AVFoundation
import SwiftUI

struct Opening: View {
  @State private var player = AVPlayer()
  var source: URL? = Bundle.main.url(forResource: "Opening", withExtension: "mp4")
  let finish: () -> Void

  var body: some View {
    ZStack(alignment: .bottomTrailing) {
      Color.black.ignoresSafeArea()
      MovieSurface(player: player).ignoresSafeArea().allowsHitTesting(false)
        .accessibilityLabel("Yörünge açılışı")
      Button("Geç", action: finish).buttonStyle(.plain).font(.headline)
        .foregroundStyle(.white).padding(.horizontal, 20).padding(.vertical, 12)
        .background(.white.opacity(0.16), in: Capsule()).padding(22)
    }
    .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { event in
      if let item = event.object as? AVPlayerItem, item === player.currentItem { finish() }
    }
    .task {
      guard let url = source else {
        finish()
        return
      }
      player.replaceCurrentItem(with: AVPlayerItem(url: url))
      player.play()
      // Never block access to the user's plans on a decoder error.
      try? await Task.sleep(for: .milliseconds(4300))
      if !Task.isCancelled { finish() }
    }
    .onDisappear { player.pause() }
  }
}

#if os(macOS)
  private struct MovieSurface: NSViewRepresentable {
    let player: AVPlayer
    func makeNSView(context: Context) -> NSView {
      let view = NSView()
      let layer = AVPlayerLayer(player: player)
      layer.videoGravity = .resizeAspect
      view.layer = layer
      view.wantsLayer = true
      return view
    }
    func updateNSView(_ view: NSView, context: Context) {}
  }
#else
  private struct MovieSurface: UIViewRepresentable {
    final class PlayerView: UIView {
      override class var layerClass: AnyClass { AVPlayerLayer.self }
    }
    let player: AVPlayer
    func makeUIView(context: Context) -> PlayerView {
      let view = PlayerView()
      (view.layer as? AVPlayerLayer)?.player = player
      return view
    }
    func updateUIView(_ view: PlayerView, context: Context) {}
  }
#endif
