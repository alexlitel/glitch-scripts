import Foundation
import CoreGraphics

struct SeededRNG {
    private var state: UInt32

    init(seed: Int) {
        let u = UInt32(truncatingIfNeeded: seed)
        self.state = u == 0 ? 1 : u
    }

    mutating func nextDouble() -> Double {
        state &+= 0x6D2B79F5
        var t = state
        t = (t ^ (t >> 15)) &* (t | 1)
        t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
        let out = t ^ (t >> 14)
        return Double(out) / 4294967296.0
    }

    mutating func int(_ minVal: Int, _ maxVal: Int) -> Int {
        if maxVal <= minVal { return minVal }
        let span = maxVal - minVal + 1
        return minVal + Int(nextDouble() * Double(span))
    }

    mutating func float(_ minVal: Double, _ maxVal: Double) -> Double {
        return minVal + nextDouble() * (maxVal - minVal)
    }

    mutating func chance(_ p: Double) -> Bool {
        return nextDouble() < p
    }

    mutating func pick<T>(_ arr: [T]) -> T {
        return arr[Int(nextDouble() * Double(arr.count)) % arr.count]
    }

    mutating func shuffled(_ arr: [Int]) -> [Int] {
        var out = arr
        if out.count < 2 { return out }
        for i in stride(from: out.count - 1, through: 1, by: -1) {
            let j = Int(nextDouble() * Double(i + 1))
            if i != j { out.swapAt(i, j) }
        }
        return out
    }
}

struct PixelBuffer: Sendable {
    var width: Int
    var height: Int
    var bytes: [UInt8]

    init(width: Int, height: Int) {
        self.width = max(1, width)
        self.height = max(1, height)
        self.bytes = [UInt8](repeating: 0, count: self.width * self.height * 4)
    }

    init(width: Int, height: Int, bytes: [UInt8]) {
        self.width = width
        self.height = height
        self.bytes = bytes
    }

    static func from(cgImage: CGImage, maxDimension: Int? = nil) -> PixelBuffer? {
        var targetW = cgImage.width
        var targetH = cgImage.height
        if let maxDim = maxDimension, max(targetW, targetH) > maxDim {
            let scale = Double(maxDim) / Double(max(targetW, targetH))
            targetW = max(1, Int(Double(targetW) * scale))
            targetH = max(1, Int(Double(targetH) * scale))
        }

        var buffer = [UInt8](repeating: 255, count: targetW * targetH * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue

        let ok = buffer.withUnsafeMutableBytes { rawPtr -> Bool in
            guard let base = rawPtr.baseAddress,
                  let ctx = CGContext(
                    data: base,
                    width: targetW,
                    height: targetH,
                    bitsPerComponent: 8,
                    bytesPerRow: targetW * 4,
                    space: colorSpace,
                    bitmapInfo: bitmapInfo
                  ) else { return false }
            ctx.interpolationQuality = .high
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: targetW, height: targetH))
            return true
        }
        guard ok else { return nil }
        return PixelBuffer(width: targetW, height: targetH, bytes: buffer)
    }

    func toCGImage() -> CGImage? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.noneSkipLast.rawValue
        let data = Data(bytes)
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: bitmapInfo),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }

    func resizeCover(targetW: Int, targetH: Int) -> PixelBuffer {
        if width == targetW && height == targetH { return self }
        var out = PixelBuffer(width: targetW, height: targetH)
        let scale = max(Double(targetW) / Double(width), Double(targetH) / Double(height))
        let offsetX = (Double(width) * scale - Double(targetW)) * 0.5
        let offsetY = (Double(height) * scale - Double(targetH)) * 0.5
        let srcW = width
        let srcH = height

        out.bytes.withUnsafeMutableBufferPointer { dst in
            bytes.withUnsafeBufferPointer { src in
                for y in 0..<targetH {
                    let sy = min(srcH - 1, max(0, Int((Double(y) + offsetY) / scale)))
                    let srcRow = sy * srcW * 4
                    let dstRow = y * targetW * 4
                    for x in 0..<targetW {
                        let sx = min(srcW - 1, max(0, Int((Double(x) + offsetX) / scale)))
                        let si = srcRow + sx * 4
                        let di = dstRow + x * 4
                        dst[di] = src[si]
                        dst[di + 1] = src[si + 1]
                        dst[di + 2] = src[si + 2]
                        dst[di + 3] = 255
                    }
                }
            }
        }
        return out
    }

    func transposed() -> PixelBuffer {
        var out = PixelBuffer(width: height, height: width)
        let w = width
        let h = height
        out.bytes.withUnsafeMutableBufferPointer { dst in
            bytes.withUnsafeBufferPointer { src in
                for y in 0..<h {
                    for x in 0..<w {
                        let si = (y * w + x) * 4
                        let di = (x * h + y) * 4
                        dst[di] = src[si]
                        dst[di + 1] = src[si + 1]
                        dst[di + 2] = src[si + 2]
                        dst[di + 3] = 255
                    }
                }
            }
        }
        return out
    }

    func blended(with top: PixelBuffer, opacity: Double, mode: BlendModeKind) -> PixelBuffer {
        let fitted = top.resizeCover(targetW: width, targetH: height)
        if opacity >= 0.999 && mode == .normal { return fitted }
        var out = PixelBuffer(width: width, height: height)
        let op = min(1.0, max(0.0, opacity))
        let inv = 1.0 - op
        let count = width * height * 4

        out.bytes.withUnsafeMutableBufferPointer { dst in
            bytes.withUnsafeBufferPointer { a in
                fitted.bytes.withUnsafeBufferPointer { b in
                    var i = 0
                    while i < count {
                        let ar = Double(a[i]); let ag = Double(a[i + 1]); let ab = Double(a[i + 2])
                        let br = Double(b[i]); let bg = Double(b[i + 1]); let bb = Double(b[i + 2])
                        let rr = blendCh(ar, br, mode)
                        let gg = blendCh(ag, bg, mode)
                        let bl = blendCh(ab, bb, mode)
                        dst[i] = clampU8(ar * inv + rr * op)
                        dst[i + 1] = clampU8(ag * inv + gg * op)
                        dst[i + 2] = clampU8(ab * inv + bl * op)
                        dst[i + 3] = 255
                        i += 4
                    }
                }
            }
        }
        return out
    }
}

@inline(__always)
func clampU8(_ v: Double) -> UInt8 {
    if v <= 0 { return 0 }
    if v >= 255 { return 255 }
    return UInt8(v)
}

@inline(__always)
func clampU8(_ v: Int) -> UInt8 {
    if v <= 0 { return 0 }
    if v >= 255 { return 255 }
    return UInt8(v)
}

@inline(__always)
func blendCh(_ a: Double, _ b: Double, _ mode: BlendModeKind) -> Double {
    switch mode {
    case .normal: return b
    case .multiply: return (a * b) / 255.0
    case .screen: return 255.0 - ((255.0 - a) * (255.0 - b)) / 255.0
    case .overlay: return a < 128.0 ? (2.0 * a * b) / 255.0 : 255.0 - (2.0 * (255.0 - a) * (255.0 - b)) / 255.0
    case .difference: return abs(a - b)
    case .exclusion: return a + b - (2.0 * a * b) / 255.0
    case .lighten: return max(a, b)
    case .darken: return min(a, b)
    }
}
