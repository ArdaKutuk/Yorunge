#if os(iOS)
  import ActivityKit
  import Foundation
  struct FocusAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
      var phase: String
      var end: Date
    }
  }
#endif
