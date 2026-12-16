// swift-tools-version: 5.10
import PackageDescription

let package = Package(
  name: "Yorunge", platforms: [.macOS(.v14), .iOS(.v17)],
  targets: [
    .target(
      name: "Book", path: ".",
      exclude: [
        "Docs", "Scripts", "Build", "App", "Tests", "UITests", "Widgets", "Features", "SharedUI",
        "Resources", "Core", "README.md", "Yorunge.xcodeproj",
      ], sources: ["Domain", "Data"]),
    .testTarget(name: "BookTests", dependencies: ["Book"], path: "Tests"),
  ])
