#!/usr/bin/env bash
# Builds core-rs/ffi as a static library for every Apple target whose Rust
# standard library is installed, and assembles LumenRS.xcframework for SwiftPM
# (ADR-008). Assembled by hand (no xcodebuild), so it works with only the
# Command Line Tools; layout per Apple's XCFramework format:
# https://developer.apple.com/documentation/xcode/creating-a-multi-platform-binary-framework-bundle
#
# Usage: scripts/build-rust-xcframework.sh [--require-ios]
#   --require-ios  fail unless the iOS device and simulator slices are built (CI)
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
out="$root/apps/ios/LumenCore/Frameworks/LumenRS.xcframework"
require_ios=0
[[ "${1:-}" == "--require-ios" ]] && require_ios=1

export MACOSX_DEPLOYMENT_TARGET=15.0
export IPHONEOS_DEPLOYMENT_TARGET=18.0

sysroot="$(rustc --print sysroot)"
has_target() { [[ -d "$sysroot/lib/rustlib/$1" ]]; }

# target triple | xcframework library identifier | platform | variant
slices=(
  "aarch64-apple-darwin|macos-arm64|macos|"
  "aarch64-apple-ios|ios-arm64|ios|"
  "aarch64-apple-ios-sim|ios-arm64-simulator|ios|simulator"
)

rm -rf "$out"
mkdir -p "$out"
plist_entries=""
built=()
for slice in "${slices[@]}"; do
  IFS='|' read -r triple ident platform variant <<<"$slice"
  if ! has_target "$triple"; then
    if [[ $require_ios -eq 1 && "$platform" == "ios" ]]; then
      echo "error: Rust target $triple not installed (rustup target add $triple)" >&2
      exit 1
    fi
    echo "skip $triple (Rust standard library not installed)"
    continue
  fi
  (cd "$root/core-rs" && cargo build --release -p lumen_ffi --target "$triple" --quiet)
  mkdir -p "$out/$ident/Headers"
  cp "$root/core-rs/target/$triple/release/liblumen_ffi.a" "$out/$ident/liblumen_ffi.a"
  cp "$root/core-rs/ffi/include/lumen_rs.h" "$out/$ident/Headers/"
  cat >"$out/$ident/Headers/module.modulemap" <<'EOF'
module LumenRS {
  header "lumen_rs.h"
  link "lumen_ffi"
  export *
}
EOF
  variant_xml=""
  [[ -n "$variant" ]] && variant_xml="<key>SupportedPlatformVariant</key><string>$variant</string>"
  plist_entries+="<dict><key>BinaryPath</key><string>liblumen_ffi.a</string><key>HeadersPath</key><string>Headers</string><key>LibraryIdentifier</key><string>$ident</string><key>LibraryPath</key><string>liblumen_ffi.a</string><key>SupportedArchitectures</key><array><string>arm64</string></array><key>SupportedPlatform</key><string>$platform</string>$variant_xml</dict>"
  built+=("$ident")
done

cat >"$out/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>AvailableLibraries</key>
  <array>$plist_entries</array>
  <key>CFBundlePackageType</key>
  <string>XFWK</string>
  <key>XCFrameworkFormatVersion</key>
  <string>1.0</string>
</dict>
</plist>
EOF
plutil -lint "$out/Info.plist" >/dev/null
echo "built $out (${built[*]})"
