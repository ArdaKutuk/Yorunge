import AVFoundation
import AppKit
import SwiftUI

// Exercise the actual opening view with the signed app's bundled movie, without opening any store.
@main struct PlaybackCheck {
  @MainActor static func main() async throws {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)
    let url = URL(fileURLWithPath: "Build/Yörünge.app/Contents/Resources/Opening.mp4")
    var finished = false
    let content = NSHostingView(rootView: Opening(source: url) { finished = true })
    let window = NSWindow(
      contentRect: NSRect(x: -4000, y: -4000, width: 900, height: 540),
      styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = content
    window.orderBack(nil)
    window.display()
    defer { window.close() }
    func videoLayer(in view: NSView) -> AVPlayerLayer? {
      if let layer = view.layer as? AVPlayerLayer { return layer }
      for child in view.subviews {
        if let layer = videoLayer(in: child) { return layer }
      }
      return nil
    }
    var ready = false
    var seconds = 0.0
    for _ in 0..<52 {
      try await Task.sleep(for: .milliseconds(100))
      if let layer = videoLayer(in: content), let player = layer.player {
        seconds = max(seconds, player.currentTime().seconds)
        if layer.isReadyForDisplay && layer.bounds.width > 0 { ready = true }
      }
      if finished { break }
    }
    print("Layer ready \(ready), played \(seconds) seconds, dismissed \(finished)")
    guard ready && finished && seconds >= 3.5 else { exit(1) }
  }
}
