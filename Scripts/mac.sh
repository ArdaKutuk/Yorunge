# Shared by the local macOS compiler and the isolated view checks.
mkdir -p .build/cache
sdk="${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}"
# Some standalone CLT installations lack the SwiftUI macro plug-in for SDK 27.
# Prefer their installed SDK 26 if available, leaving Xcode and explicit overrides alone.
if [[ -z "${SDKROOT:-}" && "$sdk" == */CommandLineTools/SDKs/* && -d "${sdk%/*}/MacOSX26.sdk" ]]; then
  sdk="${sdk%/*}/MacOSX26.sdk"
fi
echo "macOS SDK: $sdk"
arch="$(uname -m)"
macswift() {
  xcrun swiftc -sdk "$sdk" -swift-version 5 -parse-as-library \
    -target "$arch-apple-macos14.0" -module-cache-path .build/cache -j 6 "$@"
}
