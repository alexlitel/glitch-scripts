#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="GlitchLab"
APP_BUNDLE="$ROOT_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RES_DIR="$CONTENTS_DIR/Resources"
SRC_DIR="$ROOT_DIR/macos/Sources"

echo "Building $APP_NAME.app (native macOS SwiftUI + CoreGraphics, 0 npm packages)..."

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RES_DIR"

CACHE_DIR="/tmp/glitchlab-swift-cache"
mkdir -p "$CACHE_DIR"

swiftc \
  -O \
  -parse-as-library \
  -module-cache-path "$CACHE_DIR" \
  -target "$(uname -m)-apple-macosx14.0" \
  -framework SwiftUI \
  -framework AppKit \
  -framework CoreGraphics \
  -framework ImageIO \
  -framework UniformTypeIdentifiers \
  "$SRC_DIR/Models.swift" \
  "$SRC_DIR/PixelBuffer.swift" \
  "$SRC_DIR/GlitchEngine.swift" \
  "$SRC_DIR/GlitchStore.swift" \
  "$SRC_DIR/InspectorView.swift" \
  "$SRC_DIR/ContentView.swift" \
  "$SRC_DIR/GlitchLabApp.swift" \
  -o "$MACOS_DIR/$APP_NAME"

# Generate procedural glitch-art AppIcon.icns directly in Swift (zero external tools/assets)
swift -module-cache-path "$CACHE_DIR" - "$RES_DIR/AppIcon.icns" <<'SWIFT'
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let outIcnsPath = CommandLine.arguments[1]
let size = 1024
let cs = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

let rect = CGRect(x: 40, y: 40, width: size - 80, height: size - 80)
let path = CGPath(roundedRect: rect, cornerWidth: 210, cornerHeight: 210, transform: nil)
ctx.addPath(path)
ctx.clip()

ctx.setFillColor(red: 0.05, green: 0.06, blue: 0.09, alpha: 1.0)
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

let bands: [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
    (0, 0, 1024, 140, 0.0, 0.95, 1.0),
    (0, 140, 1024, 90, 0.08, 0.08, 0.12),
    (0, 230, 1024, 165, 1.0, 0.08, 0.25),
    (0, 395, 1024, 110, 0.96, 0.96, 0.98),
    (0, 505, 1024, 180, 0.48, 0.08, 1.0),
    (0, 685, 1024, 120, 0.0, 0.95, 0.65),
    (0, 805, 1024, 219, 1.0, 0.82, 0.05)
]
for b in bands {
    ctx.setFillColor(red: b.4, green: b.5, blue: b.6, alpha: 0.92)
    ctx.fill(CGRect(x: b.0, y: b.1, width: b.2, height: b.3))
}

let cuts: [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
    (120, 36, 0.0, 0.0, 0.0),
    (185, 18, 1.0, 1.0, 1.0),
    (260, 62, 0.0, 0.98, 1.0),
    (360, 24, 0.05, 0.05, 0.08),
    (460, 88, 1.0, 0.05, 0.35),
    (590, 42, 0.05, 0.05, 0.08),
    (665, 22, 1.0, 1.0, 1.0),
    (730, 74, 0.2, 1.0, 0.45),
    (840, 34, 0.0, 0.0, 0.0)
]
for c in cuts {
    ctx.setFillColor(red: c.2, green: c.3, blue: c.4, alpha: 0.82)
    ctx.fill(CGRect(x: c.0, y: 0, width: c.1, height: CGFloat(size)))
}

ctx.setFillColor(red: 0.0, green: 1.0, blue: 1.0, alpha: 0.9)
ctx.fill(CGRect(x: 110, y: 470, width: 820, height: 42))
ctx.setFillColor(red: 1.0, green: 0.05, blue: 0.25, alpha: 0.9)
ctx.fill(CGRect(x: 90, y: 512, width: 840, height: 34))

ctx.setStrokeColor(red: 1, green: 1, blue: 1, alpha: 0.25)
ctx.setLineWidth(14)
ctx.addPath(path)
ctx.strokePath()

let master = ctx.makeImage()!

func pngBytes(dim: Int) -> Data {
    let sub = CGContext(data: nil, width: dim, height: dim, bitsPerComponent: 8, bytesPerRow: dim * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    sub.interpolationQuality = .high
    sub.draw(master, in: CGRect(x: 0, y: 0, width: dim, height: dim))
    let scaled = sub.makeImage()!
    let data = NSMutableData()
    let dest = CGImageDestinationCreateWithData(data as CFMutableData, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, scaled, nil)
    CGImageDestinationFinalize(dest)
    return data as Data
}

func appendUInt32BE(_ data: inout Data, _ val: UInt32) {
    var be = val.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

// Standard macOS ICNS PNG-chunk types
let chunks: [(String, Int)] = [
    ("icp4", 16), ("icp5", 32), ("icp6", 64),
    ("ic07", 128), ("ic08", 256), ("ic09", 512), ("ic10", 1024)
]

var body = Data()
for (code, dim) in chunks {
    let png = pngBytes(dim: dim)
    body.append(contentsOf: code.utf8)
    appendUInt32BE(&body, UInt32(8 + png.count))
    body.append(png)
}

var icns = Data("icns".utf8)
appendUInt32BE(&icns, UInt32(8 + body.count))
icns.append(body)
try icns.write(to: URL(fileURLWithPath: outIcnsPath))
SWIFT

cat > "$CONTENTS_DIR/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundleIdentifier</key>
    <string>com.alexlitel.glitchlab</string>
    <key>CFBundleVersion</key>
    <string>2.0.0</string>
    <key>CFBundleShortVersionString</key>
    <string>2.0.0</string>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true

echo "Built successfully: $APP_BUNDLE"
echo "Run with: open \"$APP_BUNDLE\""
