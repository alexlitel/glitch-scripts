import Foundation

enum GlitchEngine {
    static func runPipeline(
        initial: PixelBuffer?,
        secondary: PixelBuffer?,
        layers: [EffectLayer],
        defaultWidth: Int = 960,
        defaultHeight: Int = 960,
        coordScale: Double = 1.0
    ) -> PixelBuffer {
        var current = initial

        for layer in layers where layer.isEnabled {
            let result = apply(
                layer: layer,
                input: current,
                secondary: secondary,
                defaultWidth: defaultWidth,
                defaultHeight: defaultHeight,
                coordScale: coordScale
            )
            if let base = current {
                current = base.blended(with: result, opacity: layer.opacity, mode: layer.blendMode)
            } else {
                current = result
            }
        }

        if let finalBuf = current {
            return finalBuf
        }
        // Fallback procedural canvas if no image and no active layers
        var rng = SeededRNG(seed: 42)
        return effectGenImage(input: nil, p: EffectParams.defaults(for: .genImage), rng: &rng, fallbackW: defaultWidth, fallbackH: defaultHeight)
    }

    static func apply(
        layer: EffectLayer,
        input: PixelBuffer?,
        secondary: PixelBuffer?,
        defaultWidth: Int,
        defaultHeight: Int,
        coordScale: Double = 1.0
    ) -> PixelBuffer {
        var rng = SeededRNG(seed: layer.seed)
        let p = layer.params

        switch layer.kind {
        case .genImage:
            return effectGenImage(input: input, p: p, rng: &rng, fallbackW: defaultWidth, fallbackH: defaultHeight)
        case .chromaticStatic:
            return effectChromaticStatic(input: input, p: p, rng: &rng, fallbackW: defaultWidth, fallbackH: defaultHeight)
        case .randomLines:
            let src = input ?? effectGenImage(input: nil, p: .defaults(for: .genImage), rng: &rng, fallbackW: defaultWidth, fallbackH: defaultHeight)
            return effectRandomLines(input: src, p: p, rng: &rng)
        case .glitchShapes:
            let src = input ?? effectGenImage(input: nil, p: .defaults(for: .genImage), rng: &rng, fallbackW: defaultWidth, fallbackH: defaultHeight)
            return effectGlitchShapes(input: src, p: p, rng: &rng)
        case .slitscanShapes:
            let src = input ?? effectGenImage(input: nil, p: .defaults(for: .genImage), rng: &rng, fallbackW: defaultWidth, fallbackH: defaultHeight)
            return effectSlitscanShapes(input: src, p: p, rng: &rng)
        case .interlace:
            let src = input ?? effectGenImage(input: nil, p: .defaults(for: .genImage), rng: &rng, fallbackW: defaultWidth, fallbackH: defaultHeight)
            return effectInterlace(input: src, secondary: secondary, p: p, rng: &rng)
        case .pixelSort:
            let src = input ?? effectGenImage(input: nil, p: .defaults(for: .genImage), rng: &rng, fallbackW: defaultWidth, fallbackH: defaultHeight)
            return effectPixelSort(input: src, p: p)
        case .rgbSplit:
            let src = input ?? effectGenImage(input: nil, p: .defaults(for: .genImage), rng: &rng, fallbackW: defaultWidth, fallbackH: defaultHeight)
            return effectRgbSplit(input: src, p: p, rng: &rng)
        case .bitcrush:
            let src = input ?? effectGenImage(input: nil, p: .defaults(for: .genImage), rng: &rng, fallbackW: defaultWidth, fallbackH: defaultHeight)
            return effectBitcrush(input: src, p: p, rng: &rng)
        case .waveShear:
            let src = input ?? effectGenImage(input: nil, p: .defaults(for: .genImage), rng: &rng, fallbackW: defaultWidth, fallbackH: defaultHeight)
            return effectWaveShear(input: src, p: p, rng: &rng)
        case .blockScramble:
            let src = input ?? effectGenImage(input: nil, p: .defaults(for: .genImage), rng: &rng, fallbackW: defaultWidth, fallbackH: defaultHeight)
            return effectBlockScramble(input: src, p: p, rng: &rng)
        case .databend:
            let src = input ?? effectGenImage(input: nil, p: .defaults(for: .genImage), rng: &rng, fallbackW: defaultWidth, fallbackH: defaultHeight)
            return effectDatabend(input: src, p: p, rng: &rng)
        case .channelAlchemy:
            let src = input ?? effectGenImage(input: nil, p: .defaults(for: .genImage), rng: &rng, fallbackW: defaultWidth, fallbackH: defaultHeight)
            return effectChannelAlchemy(input: src, p: p, rng: &rng, coordScale: coordScale)
        }
    }

    // MARK: - Palette Helper
    private static func hsvToRgb(_ h: Double, _ s: Double, _ v: Double) -> (UInt8, UInt8, UInt8) {
        let c = v * s
        let hh = ((h.truncatingRemainder(dividingBy: 360.0) + 360.0).truncatingRemainder(dividingBy: 360.0)) / 60.0
        let x = c * (1.0 - abs(hh.truncatingRemainder(dividingBy: 2.0) - 1.0))
        let r: Double; let g: Double; let b: Double
        if hh < 1 { r = c; g = x; b = 0 }
        else if hh < 2 { r = x; g = c; b = 0 }
        else if hh < 3 { r = 0; g = c; b = x }
        else if hh < 4 { r = 0; g = x; b = c }
        else if hh < 5 { r = x; g = 0; b = c }
        else { r = c; g = 0; b = x }
        let m = v - c
        return (clampU8((r + m) * 255.0), clampU8((g + m) * 255.0), clampU8((b + m) * 255.0))
    }

    private static func generateColor(rng: inout SeededRNG, palette: PaletteKind, boost: Bool) -> (UInt8, UInt8, UInt8) {
        var r: UInt8; var g: UInt8; var b: UInt8
        switch palette {
        case .neon:
            (r, g, b) = hsvToRgb(rng.float(0, 360), rng.float(0.85, 1.0), rng.float(0.85, 1.0))
        case .pastel:
            (r, g, b) = hsvToRgb(rng.float(0, 360), rng.float(0.25, 0.5), rng.float(0.82, 0.98))
        case .warm:
            (r, g, b) = hsvToRgb(rng.float(-30, 65), rng.float(0.65, 1.0), rng.float(0.55, 1.0))
        case .cool:
            (r, g, b) = hsvToRgb(rng.float(165, 275), rng.float(0.6, 1.0), rng.float(0.45, 1.0))
        case .cyber:
            let stops: [(Int, Int, Int)] = [
                (0, 255, 255), (255, 0, 128), (255, 20, 40),
                (160, 255, 0), (90, 0, 255), (255, 255, 255), (15, 15, 25)
            ]
            let base = rng.pick(stops)
            r = clampU8(base.0 + rng.int(-20, 20))
            g = clampU8(base.1 + rng.int(-20, 20))
            b = clampU8(base.2 + rng.int(-20, 20))
        case .mono:
            let l = UInt8(rng.int(0, 255))
            r = l; g = l; b = l
        case .random:
            r = UInt8(rng.int(0, 255))
            g = UInt8(rng.int(0, 255))
            b = UInt8(rng.int(0, 255))
        }

        if boost {
            var arr = [Int(r), Int(g), Int(b)]
            let avg = Double(arr[0] + arr[1] + arr[2]) / 3.0
            let minVal = min(arr[0], min(arr[1], arr[2]))
            let maxVal = max(arr[0], max(arr[1], arr[2]))
            let minIdx = arr.firstIndex(of: minVal) ?? 0
            if avg < 130.0 {
                arr[minIdx] = 180 + rng.int(0, 40)
            }
            if maxVal - minVal < 25 {
                arr[minIdx] = rng.int(0, max(1, 255 - minVal))
            }
            return (clampU8(arr[0]), clampU8(arr[1]), clampU8(arr[2]))
        }
        return (r, g, b)
    }

    // MARK: - 1. Color Grid (genimage)
    private static func effectGenImage(input: PixelBuffer?, p: EffectParams, rng: inout SeededRNG, fallbackW: Int, fallbackH: Int) -> PixelBuffer {
        let w = input?.width ?? max(64, min(fallbackW, p.genWidth))
        let h = input?.height ?? max(64, min(fallbackH, p.genHeight))
        let count = max(1, p.bands)
        let maxDiv = max(1, p.maxColumns)
        var out = PixelBuffer(width: w, height: h)

        if p.scanlinesMode {
            var rows = Array(repeating: Array(repeating: (UInt8(0), UInt8(0), UInt8(0)), count: maxDiv), count: count)
            for c in 0..<maxDiv {
                for r in 0..<count {
                    if c == 0 || r % 2 == 0 || c % 5 == 0 || c % 8 == 0 {
                        rows[r][c] = generateColor(rng: &rng, palette: p.palette, boost: p.brightnessBoost)
                    } else {
                        rows[r][c] = r > 0 ? rows[r - 1][c] : rows[r][c - 1]
                    }
                }
            }
            let baseOrder = Array(0..<maxDiv)
            var order = rng.shuffled(baseOrder)
            var val = 0
            var solidMode = false
            var solidColor = generateColor(rng: &rng, palette: p.palette, boost: p.brightnessBoost)
            let bandSwitch = max(1, h / 50)
            let shuffleSwitch = max(1, h / 4)
            let solidSwitch = max(1, h / 100)

            out.bytes.withUnsafeMutableBufferPointer { dst in
                for y in 0..<h {
                    if y > 0 && y % bandSwitch == 0 { val = (val + 1) % count }
                    if y % shuffleSwitch == 0 { order = rng.shuffled(baseOrder) }
                    if y % solidSwitch == 0 {
                        solidMode.toggle()
                        if solidMode { solidColor = generateColor(rng: &rng, palette: p.palette, boost: p.brightnessBoost) }
                    } else if rng.chance(0.03) {
                        solidMode.toggle()
                    }
                    let paletteRow = rows[val]
                    let rowOff = y * w * 4
                    for x in 0..<w {
                        let cell = min(maxDiv - 1, (x * maxDiv) / w)
                        let col = solidMode ? solidColor : paletteRow[order[cell]]
                        let di = rowOff + x * 4
                        dst[di] = col.0
                        dst[di + 1] = col.1
                        dst[di + 2] = col.2
                        dst[di + 3] = 255
                    }
                }
            }
            return out
        }

        let bandHeight = Double(h) / Double(count)
        let step = p.gradientStep
        out.bytes.withUnsafeMutableBufferPointer { dst in
            for b in 0..<count {
                let yStart = Int(Double(b) * bandHeight)
                let yEnd = (b == count - 1) ? h : Int(Double(b + 1) * bandHeight)
                let divCount = max(1, rng.int(1, maxDiv))
                var colors: [(Int, Int, Int)] = []
                var rules: [(Int, Int, Int)] = []
                colors.reserveCapacity(divCount)
                rules.reserveCapacity(divCount)
                for _ in 0..<divCount {
                    let c = generateColor(rng: &rng, palette: p.palette, boost: p.brightnessBoost)
                    colors.append((Int(c.0), Int(c.1), Int(c.2)))
                    func pickStep() -> Int {
                        let n = rng.nextDouble()
                        if n > 0.7 { return step }
                        if n < 0.15 { return -step }
                        return 0
                    }
                    rules.append((pickStep(), pickStep(), pickStep()))
                }
                for y in yStart..<yEnd {
                    let dy = y - yStart
                    let rowOff = y * w * 4
                    for c in 0..<divCount {
                        let xStart = (c * w) / divCount
                        let xEnd = (c == divCount - 1) ? w : ((c + 1) * w) / divCount
                        let r = clampU8(colors[c].0 + rules[c].0 * dy)
                        let g = clampU8(colors[c].1 + rules[c].1 * dy)
                        let bl = clampU8(colors[c].2 + rules[c].2 * dy)
                        for x in xStart..<xEnd {
                            let di = rowOff + x * 4
                            dst[di] = r
                            dst[di + 1] = g
                            dst[di + 2] = bl
                            dst[di + 3] = 255
                        }
                    }
                }
            }
        }
        return out
    }

    // MARK: - 2. Chromatic Static (genimage2)
    private static func effectChromaticStatic(input: PixelBuffer?, p: EffectParams, rng: inout SeededRNG, fallbackW: Int, fallbackH: Int) -> PixelBuffer {
        let w = input?.width ?? max(64, min(fallbackW, p.genWidth))
        let h = input?.height ?? max(64, min(fallbackH, p.genHeight))
        let stripeH = max(1, p.stripeHeight)
        var out = PixelBuffer(width: w, height: h)

        let primaryLen = p.vertical ? w : h
        let secondaryLen = p.vertical ? h : w
        let halfSec = secondaryLen / 2

        var prevA = generateColor(rng: &rng, palette: p.palette, boost: false)
        var prevB = generateColor(rng: &rng, palette: p.palette, boost: false)

        out.bytes.withUnsafeMutableBufferPointer { dst in
            var pos = 0
            while pos < primaryLen {
                let colA: (UInt8, UInt8, UInt8)
                let colB: (UInt8, UInt8, UInt8)
                if p.colorDrift > 0.001 {
                    let delta = Int((1.0 - p.colorDrift) * 200.0 + 12.0)
                    colA = (
                        clampU8(Int(prevA.0) + rng.int(-delta, delta)),
                        clampU8(Int(prevA.1) + rng.int(-delta, delta)),
                        clampU8(Int(prevA.2) + rng.int(-delta, delta))
                    )
                    colB = p.splitShift ? (
                        clampU8(Int(prevB.0) + rng.int(-delta, delta)),
                        clampU8(Int(prevB.1) + rng.int(-delta, delta)),
                        clampU8(Int(prevB.2) + rng.int(-delta, delta))
                    ) : colA
                } else {
                    colA = generateColor(rng: &rng, palette: p.palette, boost: false)
                    colB = p.splitShift ? generateColor(rng: &rng, palette: p.palette, boost: false) : colA
                }
                prevA = colA
                prevB = colB

                let endPos = min(primaryLen, pos + stripeH)
                for pp in pos..<endPos {
                    for s in 0..<secondaryLen {
                        let c = (p.splitShift && s >= halfSec) ? colB : colA
                        let x = p.vertical ? pp : s
                        let y = p.vertical ? s : pp
                        let di = (y * w + x) * 4
                        dst[di] = c.0
                        dst[di + 1] = c.1
                        dst[di + 2] = c.2
                        dst[di + 3] = 255
                    }
                }
                pos += stripeH
            }
        }
        return out
    }

    // MARK: - 3. Random Scanlines (randomlines)
    private static func effectRandomLines(input: PixelBuffer, p: EffectParams, rng: inout SeededRNG) -> PixelBuffer {
        let srcImg = p.vertical ? input.transposed() : input
        let w = srcImg.width
        let h = srcImg.height
        var out = PixelBuffer(width: w, height: h)

        let flipInt = max(1, p.flipInterval)
        let jumpInt = max(1, p.jumpInterval)
        let smearInt = max(1, p.smearInterval)
        var reversed = false
        var srcY = 0

        out.bytes.withUnsafeMutableBufferPointer { dst in
            srcImg.bytes.withUnsafeBufferPointer { src in
                for y in 0..<h {
                    let lc = y + 1
                    if lc > 1 && lc % flipInt == 0 {
                        reversed = rng.chance(p.reverseChance) ? !reversed : false
                    }
                    if lc == 1 || lc % jumpInt == 0 {
                        srcY = rng.int(min(50, max(0, h - 1)), max(0, h - 1))
                    } else if srcY + 1 < h && lc % smearInt == 0 {
                        srcY += 1
                    }
                    let srcRow = srcY * w * 4
                    let dstRow = y * w * 4
                    if !reversed {
                        for x in 0..<(w * 4) {
                            dst[dstRow + x] = src[srcRow + x]
                        }
                    } else {
                        for x in 0..<w {
                            let si = srcRow + (w - 1 - x) * 4
                            let di = dstRow + x * 4
                            dst[di] = src[si]
                            dst[di + 1] = src[si + 1]
                            dst[di + 2] = src[si + 2]
                            dst[di + 3] = 255
                        }
                    }
                }
            }
        }
        return p.vertical ? out.transposed() : out
    }

    // MARK: - 4. Glitch Shapes (glitchshapes)
    private static func effectGlitchShapes(input: PixelBuffer, p: EffectParams, rng: inout SeededRNG) -> PixelBuffer {
        let w = input.width
        let h = input.height
        let lineWidth = w * 4
        var out = PixelBuffer(width: w, height: h)

        let div = max(2, p.divisions)
        let lim1 = max(1, p.flipInterval)
        let lim2 = max(1, p.jumpInterval)
        let lim3 = max(1, p.smearInterval)
        let byteShift = max(0, min(3, p.byteShift))

        var val = false
        var srcY = rng.int(min(50, max(0, h - 1)), max(0, h - 1))
        var order = rng.shuffled(Array(0..<div))

        out.bytes.withUnsafeMutableBufferPointer { dst in
            input.bytes.withUnsafeBufferPointer { src in
                for y in 0..<h {
                    let lc = y + 1
                    if lc > 1 && lc % lim1 == 0 { val.toggle() }
                    if lc == 1 || lc % lim2 == 0 {
                        srcY = rng.int(min(50, max(0, h - 1)), max(0, h - 1))
                        order = rng.shuffled(Array(0..<div))
                    } else if srcY + 1 < h && lc % lim3 == 0 {
                        srcY += 1
                    }
                    let srcRow = srcY * lineWidth
                    let dstRow = y * lineWidth

                    switch p.glitchMode {
                    case .lines:
                        let chunkPx = max(1, w / div)
                        for x in 0..<w {
                            let seg = min(div - 1, x / chunkPx)
                            let mapped = order[seg]
                            let within = x - seg * chunkPx
                            let sx = (mapped * chunkPx + (val ? (chunkPx - 1 - within) : within)) % w
                            let base = sx * 4 + byteShift
                            let di = dstRow + x * 4
                            dst[di] = src[srcRow + (base % lineWidth)]
                            dst[di + 1] = src[srcRow + ((base + 1) % lineWidth)]
                            dst[di + 2] = src[srcRow + ((base + 2) % lineWidth)]
                            dst[di + 3] = 255
                        }
                    case .channelDrift:
                        for x in 0..<w {
                            let di = dstRow + x * 4
                            if !val {
                                let base = x * 4 + byteShift
                                dst[di] = src[srcRow + (base % lineWidth)]
                                dst[di + 1] = src[srcRow + ((base + 1) % lineWidth)]
                                dst[di + 2] = src[srcRow + ((base + 2) % lineWidth)]
                                dst[di + 3] = 255
                            } else {
                                let revBase = (lineWidth - 4 - x * 4 + lineWidth) % lineWidth
                                let phase = (y + byteShift) % 4
                                let b0 = src[srcRow + ((revBase + phase) % lineWidth)]
                                let b1 = src[srcRow + ((revBase + phase + 1) % lineWidth)]
                                let b2 = src[srcRow + ((revBase + phase + 2) % lineWidth)]
                                dst[di] = phase == 1 ? 255 : b0
                                dst[di + 1] = phase == 2 ? 255 : b1
                                dst[di + 2] = phase == 3 ? 255 : b2
                                dst[di + 3] = 255
                            }
                        }
                    case .shapes:
                        for x in 0..<w {
                            let sx = val ? (w - 1 - x) : x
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
        }
        return out
    }

    // MARK: - 5. Slitscan Shapes (slitscanshapes)
    private static func effectSlitscanShapes(input: PixelBuffer, p: EffectParams, rng: inout SeededRNG) -> PixelBuffer {
        let w = input.width
        let h = input.height
        let lineWidth = w * 4
        var out = PixelBuffer(width: w, height: h)

        let div = max(2, p.divisions)
        let exactDiv = p.unalignedBytes ? max(1, lineWidth / div) : max(4, (w / div) * 4)
        let flipInt = max(1, p.flipInterval)
        let jumpInt = max(1, p.jumpInterval)
        let smearInt = max(1, p.smearInterval)

        var srcY = rng.int(min(50, max(0, h - 1)), max(0, h - 1))
        var order = rng.shuffled(Array(0..<div))
        var reversed = false

        out.bytes.withUnsafeMutableBufferPointer { dst in
            input.bytes.withUnsafeBufferPointer { src in
                for y in 0..<h {
                    let lc = y + 1
                    if !p.freezeScanline {
                        if lc > 1 && lc % flipInt == 0 { reversed.toggle() }
                        if lc > 1 && lc % jumpInt == 0 {
                            srcY = rng.int(min(50, max(0, h - 1)), max(0, h - 1))
                            order = rng.shuffled(Array(0..<div))
                        } else if srcY + 1 < h && lc % smearInt == 0 {
                            srcY += 1
                        }
                    }
                    let srcRow = srcY * lineWidth
                    let dstRow = y * lineWidth
                    let tileStart = (order[0] % div) * exactDiv

                    for byteX in 0..<lineWidth {
                        if (byteX & 3) == 3 {
                            dst[dstRow + byteX] = 255
                            continue
                        }
                        let seg = byteX / exactDiv
                        let within = byteX - seg * exactDiv
                        let startByte = (p.slitscanMode == .squares) ? tileStart : (order[seg % order.count] * exactDiv)
                        let readPos = reversed ? (startByte + exactDiv - 1 - within) : (startByte + within)
                        let wrapped = ((readPos % lineWidth) + lineWidth) % lineWidth
                        dst[dstRow + byteX] = src[srcRow + wrapped]
                    }
                }
            }
        }
        return out
    }

    // MARK: - 6. Multi-Image Interlace (interlace)
    private static func effectInterlace(input: PixelBuffer, secondary: PixelBuffer?, p: EffectParams, rng: inout SeededRNG) -> PixelBuffer {
        let w = input.width
        let h = input.height
        let imgB: PixelBuffer
        if let sec = secondary {
            imgB = sec.resizeCover(targetW: w, targetH: h)
        } else {
            var selfCopy = PixelBuffer(width: w, height: h)
            let shiftY = Int(Double(h) * 0.37)
            selfCopy.bytes.withUnsafeMutableBufferPointer { dst in
                input.bytes.withUnsafeBufferPointer { src in
                    for y in 0..<h {
                        let sy = (y + shiftY) % h
                        for x in 0..<w {
                            let si = (sy * w + (w - 1 - x)) * 4
                            let di = (y * w + x) * 4
                            dst[di] = src[si]
                            dst[di + 1] = src[si + 1]
                            dst[di + 2] = src[si + 2]
                            dst[di + 3] = 255
                        }
                    }
                }
            }
            imgB = selfCopy
        }

        let bandH = max(1, p.bandHeight)
        let mix = min(0.95, max(0.05, p.mixRatio))
        var out = PixelBuffer(width: w, height: h)
        var useB = false
        var jumpY = 0
        var nextSwitch = bandH

        out.bytes.withUnsafeMutableBufferPointer { dst in
            input.bytes.withUnsafeBufferPointer { a in
                imgB.bytes.withUnsafeBufferPointer { b in
                    for y in 0..<h {
                        switch p.interlacePattern {
                        case .scanlines:
                            let period = max(2, bandH * 2)
                            let cut = max(1, Int(Double(period) * (1.0 - mix)))
                            useB = (y % period) >= cut
                        case .bands, .glitchJump:
                            if y >= nextSwitch {
                                useB = rng.chance(mix)
                                nextSwitch = y + max(2, rng.int(Int(Double(bandH) * 0.4), Int(Double(bandH) * 2.2)))
                                if p.interlacePattern == .glitchJump {
                                    jumpY = rng.int(0, max(0, h - 1))
                                }
                            } else if p.interlacePattern == .glitchJump {
                                jumpY = (jumpY + 1) % h
                            }
                        case .checker:
                            break
                        }

                        let rowOff = y * w * 4
                        if p.interlacePattern == .checker {
                            let tileY = y / bandH
                            let tileW = max(4, bandH)
                            for x in 0..<w {
                                let tileX = x / tileW
                                let pickB = ((tileX + tileY) & 1) == 1
                                let sy = (((y + (pickB ? p.offsetY : 0)) % h) + h) % h
                                let sx = (pickB && p.flipSecond) ? (w - 1 - x) : x
                                let si = (sy * w + sx) * 4
                                let di = rowOff + x * 4
                                let buf = pickB ? b : a
                                dst[di] = buf[si]
                                dst[di + 1] = buf[si + 1]
                                dst[di + 2] = buf[si + 2]
                                dst[di + 3] = 255
                            }
                        } else {
                            let sy = (p.interlacePattern == .glitchJump) ? jumpY : ((((y + (useB ? p.offsetY : 0)) % h) + h) % h)
                            let srcRow = sy * w * 4
                            let buf = useB ? b : a
                            if useB && p.flipSecond {
                                for x in 0..<w {
                                    let si = srcRow + (w - 1 - x) * 4
                                    let di = rowOff + x * 4
                                    dst[di] = buf[si]
                                    dst[di + 1] = buf[si + 1]
                                    dst[di + 2] = buf[si + 2]
                                    dst[di + 3] = 255
                                }
                            } else {
                                for k in 0..<(w * 4) {
                                    dst[rowOff + k] = buf[srcRow + k]
                                }
                            }
                        }
                    }
                }
            }
        }
        return out
    }

    // MARK: - 7. Pixel Sort (pixelsort)
    @inline(__always)
    private static func metricValue(_ r: UInt8, _ g: UInt8, _ b: UInt8, _ metric: SortMetric) -> Float {
        let rf = Float(r) / 255.0
        let gf = Float(g) / 255.0
        let bf = Float(b) / 255.0
        switch metric {
        case .red: return rf
        case .green: return gf
        case .blue: return bf
        case .brightness: return 0.299 * rf + 0.587 * gf + 0.114 * bf
        case .saturation:
            let mx = max(rf, max(gf, bf))
            let mn = min(rf, min(gf, bf))
            return mx == 0 ? 0 : (mx - mn) / mx
        case .hue:
            let mx = max(rf, max(gf, bf))
            let mn = min(rf, min(gf, bf))
            let d = mx - mn
            if d == 0 { return 0 }
            var h: Float
            if mx == rf { h = ((gf - bf) / d + (gf < bf ? 6 : 0)) / 6 }
            else if mx == gf { h = ((bf - rf) / d + 2) / 6 }
            else { h = ((rf - gf) / d + 4) / 6 }
            return h
        }
    }

    private static func effectPixelSort(input: PixelBuffer, p: EffectParams) -> PixelBuffer {
        var img = p.vertical ? input.transposed() : input
        let w = img.width
        let h = img.height
        let low = Float(min(1.0, max(0.0, p.lowThreshold)))
        let high = Float(min(1.0, max(Double(low), p.highThreshold)))
        let rev = p.reverseSort

        var metrics = [Float](repeating: 0, count: w)
        var span: [(Float, UInt8, UInt8, UInt8)] = []
        span.reserveCapacity(w)

        img.bytes.withUnsafeMutableBufferPointer { data in
            for y in 0..<h {
                let rowOff = y * w * 4
                for x in 0..<w {
                    let i = rowOff + x * 4
                    metrics[x] = metricValue(data[i], data[i + 1], data[i + 2], p.sortMetric)
                }
                var x = 0
                while x < w {
                    while x < w && (metrics[x] < low || metrics[x] > high) { x += 1 }
                    let start = x
                    while x < w && metrics[x] >= low && metrics[x] <= high { x += 1 }
                    let end = x
                    if end - start > 1 {
                        span.removeAll(keepingCapacity: true)
                        for k in start..<end {
                            let i = rowOff + k * 4
                            span.append((metrics[k], data[i], data[i + 1], data[i + 2]))
                        }
                        if rev {
                            span.sort { $0.0 > $1.0 }
                        } else {
                            span.sort { $0.0 < $1.0 }
                        }
                        for j in 0..<span.count {
                            let di = rowOff + (start + j) * 4
                            let px = span[j]
                            data[di] = px.1
                            data[di + 1] = px.2
                            data[di + 2] = px.3
                            data[di + 3] = 255
                        }
                    }
                }
            }
        }
        return p.vertical ? img.transposed() : img
    }

    // MARK: - 8. RGB Split & VHS Drift (rgbsplit)
    private static func effectRgbSplit(input: PixelBuffer, p: EffectParams, rng: inout SeededRNG) -> PixelBuffer {
        let w = input.width
        let h = input.height
        var out = PixelBuffer(width: w, height: h)
        let bandSize = max(2, p.bandSize)
        var bandShift = 0

        out.bytes.withUnsafeMutableBufferPointer { dst in
            input.bytes.withUnsafeBufferPointer { src in
                for y in 0..<h {
                    if y % bandSize == 0 {
                        bandShift = (p.bandJitter > 0 && rng.chance(0.45)) ? rng.int(-p.bandJitter, p.bandJitter) : 0
                    }
                    let rY = (((y + p.redY) % h) + h) % h
                    let gY = (((y + p.greenY) % h) + h) % h
                    let bY = (((y + p.blueY) % h) + h) % h
                    let dstRow = y * w * 4
                    let rRow = rY * w * 4
                    let gRow = gY * w * 4
                    let bRow = bY * w * 4

                    for x in 0..<w {
                        let rX = (((x + p.redX + bandShift) % w) + w) % w
                        let gX = (((x + p.greenX) % w) + w) % w
                        let bX = (((x + p.blueX - bandShift) % w) + w) % w
                        let di = dstRow + x * 4
                        dst[di] = src[rRow + rX * 4]
                        dst[di + 1] = src[gRow + gX * 4 + 1]
                        dst[di + 2] = src[bRow + bX * 4 + 2]
                        dst[di + 3] = 255
                    }
                }
            }
        }
        return out
    }

    // MARK: - 9. Byte-Phase & Bitcrush (bitcrush)
    private static func effectBitcrush(input: PixelBuffer, p: EffectParams, rng: inout SeededRNG) -> PixelBuffer {
        let w = input.width
        let h = input.height
        let lineWidth = w * 4
        var out = PixelBuffer(width: w, height: h)

        let phase = max(0, min(3, p.bytePhase))
        let depth = max(1, min(8, p.bitDepth))
        let shift = 8 - depth
        let xorM = UInt8(max(0, min(255, p.xorMask)))
        var rowByteOffset = 0
        var tearLeft = 0

        out.bytes.withUnsafeMutableBufferPointer { dst in
            input.bytes.withUnsafeBufferPointer { src in
                for y in 0..<h {
                    if tearLeft <= 0 {
                        if p.tearAmount > 0 && rng.chance(p.tearAmount * 0.15) {
                            rowByteOffset = rng.int(1, max(4, lineWidth / 4))
                            tearLeft = rng.int(4, max(8, Int(Double(h) * 0.06)))
                        } else {
                            rowByteOffset = 0
                        }
                    } else {
                        tearLeft -= 1
                    }
                    let srcRow = y * lineWidth
                    let dstRow = y * lineWidth
                    for x in 0..<w {
                        let base = x * 4 + phase + rowByteOffset
                        let di = dstRow + x * 4
                        for c in 0..<3 {
                            var v = src[srcRow + ((base + c) % lineWidth)]
                            if depth < 8 { v = (v >> shift) << shift }
                            if xorM > 0 { v ^= xorM }
                            dst[di + c] = v
                        }
                        dst[di + 3] = 255
                    }
                }
            }
        }
        return out
    }

    // MARK: - 10. Wave Shear (waveshear)
    private static func effectWaveShear(input: PixelBuffer, p: EffectParams, rng: inout SeededRNG) -> PixelBuffer {
        let srcImg = p.vertical ? input.transposed() : input
        let w = srcImg.width
        let h = srcImg.height
        var out = PixelBuffer(width: w, height: h)

        out.bytes.withUnsafeMutableBufferPointer { dst in
            srcImg.bytes.withUnsafeBufferPointer { src in
                for y in 0..<h {
                    let t = (Double(y) / Double(h)) * p.frequency + p.phase
                    let frac = (t.truncatingRemainder(dividingBy: 1.0) + 1.0).truncatingRemainder(dividingBy: 1.0)
                    let wave: Double
                    switch p.waveform {
                    case .sine: wave = sin(t * Double.pi * 2.0)
                    case .triangle: wave = 4.0 * abs(frac - 0.5) - 1.0
                    case .square: wave = sin(t * Double.pi * 2.0) >= 0 ? 1.0 : -1.0
                    case .sawtooth: wave = 2.0 * frac - 1.0
                    case .noise: wave = rng.float(-1.0, 1.0)
                    }
                    let shift = Int((wave * p.amplitude).rounded())
                    let srcRow = y * w * 4
                    let dstRow = y * w * 4
                    for x in 0..<w {
                        var sx = x + shift
                        if p.edgeMode == .clamp {
                            sx = min(w - 1, max(0, sx))
                        } else {
                            sx = ((sx % w) + w) % w
                        }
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
        return p.vertical ? out.transposed() : out
    }

    // MARK: - 11. Block Scrambler (blockscramble)
    private static func effectBlockScramble(input: PixelBuffer, p: EffectParams, rng: inout SeededRNG) -> PixelBuffer {
        let w = input.width
        let h = input.height
        let cols = max(2, p.cols)
        let rows = max(2, p.rows)
        let total = cols * rows
        var map = Array(0..<total)
        for i in 0..<total {
            if rng.chance(p.chaos) {
                let j = rng.int(0, total - 1)
                map.swapAt(i, j)
            }
        }
        let perms = [
            (0, 1, 2), (0, 2, 1), (1, 0, 2),
            (1, 2, 0), (2, 0, 1), (2, 1, 0)
        ]

        var out = PixelBuffer(width: w, height: h)
        out.bytes.withUnsafeMutableBufferPointer { dst in
            input.bytes.withUnsafeBufferPointer { src in
                for r in 0..<rows {
                    let y0 = (r * h) / rows
                    let y1 = (r == rows - 1) ? h : ((r + 1) * h) / rows
                    let tileH = y1 - y0
                    for c in 0..<cols {
                        let x0 = (c * w) / cols
                        let x1 = (c == cols - 1) ? w : ((c + 1) * w) / cols
                        let tileW = x1 - x0

                        let srcIdx = map[r * cols + c]
                        let sr = srcIdx / cols
                        let sc = srcIdx % cols
                        let sy0 = (sr * h) / rows
                        let sx0 = (sc * w) / cols

                        let flipH = p.allowFlip && rng.chance(p.chaos * 0.45)
                        let flipV = p.allowFlip && rng.chance(p.chaos * 0.3)
                        let perm = (p.channelSwap && rng.chance(p.chaos * 0.45)) ? rng.pick(perms) : perms[0]

                        for ty in 0..<tileH {
                            let dy = y0 + ty
                            let sy = min(h - 1, sy0 + (flipV ? (tileH - 1 - ty) : ty))
                            for tx in 0..<tileW {
                                let dx = x0 + tx
                                let sx = min(w - 1, sx0 + (flipH ? (tileW - 1 - tx) : tx))
                                let si = (sy * w + sx) * 4
                                let di = (dy * w + dx) * 4
                                dst[di] = src[si + perm.0]
                                dst[di + 1] = src[si + perm.1]
                                dst[di + 2] = src[si + perm.2]
                                dst[di + 3] = 255
                            }
                        }
                    }
                }
            }
        }
        return out
    }

    // MARK: - 12. Databend Echo (databend)
    private static func effectDatabend(input: PixelBuffer, p: EffectParams, rng: inout SeededRNG) -> PixelBuffer {
        let w = input.width
        let h = input.height
        let offX = p.echoOffsetX
        let offY = max(1, p.echoOffsetY)
        let fb = min(0.95, max(0.0, p.feedback))
        let invFb = 1.0 - fb
        var out = PixelBuffer(width: w, height: h)

        var frozenY = -1
        var freezeLeft = 0

        out.bytes.withUnsafeMutableBufferPointer { dst in
            input.bytes.withUnsafeBufferPointer { src in
                for y in 0..<h {
                    if freezeLeft <= 0 {
                        if p.smearChance > 0 && rng.chance(p.smearChance * 0.12) {
                            frozenY = y
                            freezeLeft = rng.int(6, max(10, Int(Double(h) * 0.05)))
                        } else {
                            frozenY = -1
                        }
                    } else {
                        freezeLeft -= 1
                    }

                    let activeY = frozenY >= 0 ? frozenY : y
                    let srcRow = activeY * w * 4
                    let dstRow = y * w * 4
                    let hasEcho = y >= offY
                    let echoRow = hasEcho ? (y - offY) * w * 4 : srcRow

                    for x in 0..<w {
                        let si = srcRow + x * 4
                        let di = dstRow + x * 4
                        let r = src[si]; let g = src[si + 1]; let b = src[si + 2]

                        if !hasEcho {
                            dst[di] = r; dst[di + 1] = g; dst[di + 2] = b; dst[di + 3] = 255
                        } else {
                            let ex = (((x - offX) % w) + w) % w
                            let ei = echoRow + ex * 4
                            let er = dst[ei]; let eg = dst[ei + 1]; let eb = dst[ei + 2]

                            let rr: Double; let gg: Double; let bb: Double
                            switch p.databendMode {
                            case .xor:
                                rr = Double(r) * invFb + Double(r ^ er) * fb
                                gg = Double(g) * invFb + Double(g ^ eg) * fb
                                bb = Double(b) * invFb + Double(b ^ eb) * fb
                            case .difference:
                                rr = Double(r) * invFb + Double(abs(Int(r) - Int(er))) * fb
                                gg = Double(g) * invFb + Double(abs(Int(g) - Int(eg))) * fb
                                bb = Double(b) * invFb + Double(abs(Int(b) - Int(eb))) * fb
                            case .max:
                                rr = Double(r) * invFb + Double(max(r, er)) * fb
                                gg = Double(g) * invFb + Double(max(g, eg)) * fb
                                bb = Double(b) * invFb + Double(max(b, eb)) * fb
                            case .screen:
                                rr = Double(r) * invFb + (255.0 - (Double(255 - Int(r)) * Double(255 - Int(er))) / 255.0) * fb
                                gg = Double(g) * invFb + (255.0 - (Double(255 - Int(g)) * Double(255 - Int(eg))) / 255.0) * fb
                                bb = Double(b) * invFb + (255.0 - (Double(255 - Int(b)) * Double(255 - Int(eb))) / 255.0) * fb
                            }
                            dst[di] = clampU8(rr)
                            dst[di + 1] = clampU8(gg)
                            dst[di + 2] = clampU8(bb)
                            dst[di + 3] = 255
                        }
                    }
                }
            }
        }
        return out
    }

    // MARK: - 13. Channel Shifter (Fast W3C Hue Matrix + Modulo-Free UInt8 Wrap + LUT CMYK)
    private static let invMaxLut: [Float] = {
        var lut = [Float](repeating: 0, count: 256)
        for i in 1..<256 { lut[i] = 255.0 / Float(i) }
        return lut
    }()

    // Exact W3C 3x3 luminance-preserving Hue Rotation Matrix (1:1 parity with Web & CLI)
    private static func applyHueShift(_ buf: inout [UInt8], count: Int, degrees: Double) {
        let shift = ((degrees.truncatingRemainder(dividingBy: 360.0)) + 360.0).truncatingRemainder(dividingBy: 360.0)
        if shift < 0.5 || shift > 359.5 { return }
        let rad = shift * 0.017453292519943295
        let c = Float(cos(rad))
        let s = Float(sin(rad))

        let m00: Float = 0.213 + 0.787 * c - 0.213 * s
        let m01: Float = 0.715 - 0.715 * c - 0.715 * s
        let m02: Float = 0.072 - 0.072 * c + 0.928 * s

        let m10: Float = 0.213 - 0.213 * c + 0.143 * s
        let m11: Float = 0.715 + 0.285 * c + 0.140 * s
        let m12: Float = 0.072 - 0.072 * c - 0.283 * s

        let m20: Float = 0.213 - 0.213 * c - 0.787 * s
        let m21: Float = 0.715 - 0.715 * c + 0.715 * s
        let m22: Float = 0.072 + 0.928 * c + 0.072 * s

        let total = count * 4
        buf.withUnsafeMutableBufferPointer { ptr in
            var i = 0
            while i < total {
                let r = Float(ptr[i])
                let g = Float(ptr[i + 1])
                let b = Float(ptr[i + 2])
                let nr = r * m00 + g * m01 + b * m02
                let ng = r * m10 + g * m11 + b * m12
                let nb = r * m20 + g * m21 + b * m22
                ptr[i] = nr <= 0 ? 0 : (nr >= 255 ? 255 : UInt8(nr + 0.5))
                ptr[i + 1] = ng <= 0 ? 0 : (ng >= 255 ? 255 : UInt8(ng + 0.5))
                ptr[i + 2] = nb <= 0 ? 0 : (nb >= 255 ? 255 : UInt8(nb + 0.5))
                i += 4
            }
        }
    }

    private static func transformPlaneU8(
        _ src: [UInt8], dst: inout [UInt8], w: Int, h: Int, dx: Int, dy: Int, mode: Int, invert: Bool
    ) {
        let shiftX = ((dx % w) + w) % w
        let shiftY = ((dy % h) + h) % h
        let flipH = (mode == 1 || mode == 2)
        let flipV = (mode == 1 || mode == 3)
        let rightLen = w - shiftX

        dst.withUnsafeMutableBufferPointer { d in
            src.withUnsafeBufferPointer { s in
                if !flipH && !invert {
                    for y in 0..<h {
                        var sy = y - shiftY
                        if sy < 0 { sy += h }
                        if flipV { sy = h - 1 - sy }
                        let sOff = sy * w
                        let dOff = y * w
                        if shiftX > 0 {
                            d.baseAddress!.advanced(by: dOff).update(from: s.baseAddress!.advanced(by: sOff + rightLen), count: shiftX)
                        }
                        if rightLen > 0 {
                            d.baseAddress!.advanced(by: dOff + shiftX).update(from: s.baseAddress!.advanced(by: sOff), count: rightLen)
                        }
                    }
                } else if !flipH && invert {
                    for y in 0..<h {
                        var sy = y - shiftY
                        if sy < 0 { sy += h }
                        if flipV { sy = h - 1 - sy }
                        let sOff = sy * w
                        let dOff = y * w
                        for x in 0..<shiftX { d[dOff + x] = 255 &- s[sOff + rightLen + x] }
                        for x in 0..<rightLen { d[dOff + shiftX + x] = 255 &- s[sOff + x] }
                    }
                } else if !invert {
                    for y in 0..<h {
                        var sy = y - shiftY
                        if sy < 0 { sy += h }
                        if flipV { sy = h - 1 - sy }
                        let sOff = sy * w
                        let dOff = y * w
                        for x in 0..<shiftX { d[dOff + x] = s[sOff + shiftX - 1 - x] }
                        let base = sOff + w - 1
                        for k in 0..<rightLen { d[dOff + shiftX + k] = s[base - k] }
                    }
                } else {
                    for y in 0..<h {
                        var sy = y - shiftY
                        if sy < 0 { sy += h }
                        if flipV { sy = h - 1 - sy }
                        let sOff = sy * w
                        let dOff = y * w
                        for x in 0..<shiftX { d[dOff + x] = 255 &- s[sOff + shiftX - 1 - x] }
                        let base = sOff + w - 1
                        for k in 0..<rightLen { d[dOff + shiftX + k] = 255 &- s[base - k] }
                    }
                }
            }
        }
    }

    private static func pickChannelTransform(rng: inout SeededRNG, rotateChance: Double, flipColorChance: Double) -> (Int, Bool) {
        var mode = 0
        if rotateChance > 0 && rng.chance(rotateChance) {
            let roll = rng.nextDouble()
            mode = roll < 0.6 ? 1 : (roll < 0.8 ? 2 : 3)
        }
        let inv = flipColorChance > 0 && rng.chance(flipColorChance)
        return (mode, inv)
    }

    private static func runAlchemyOnPatch(bytes: [UInt8], w: Int, h: Int, p: EffectParams, rng: inout SeededRNG, coordScale: Double) -> [UInt8] {
        var out = bytes
        let count = w * h
        let rotChance = min(1.0, max(0.0, p.rotate180Chance))
        let flipChance = min(1.0, max(0.0, p.flipColorChance))
        let blackMult = Float(p.deleteBlack ? 0.0 : min(1.5, max(0.0, p.blackStrength)))
        let useAutoHue = !p.manualChannels && p.randomHue
        let h1 = p.hueShift1 + (useAutoHue ? rng.float(-p.hueJitter, p.hueJitter) : 0.0)
        let h2 = p.hueShift2 + (useAutoHue ? rng.float(-p.hueJitter, p.hueJitter) : 0.0)
        let h3 = p.hueShift3 + (useAutoHue ? rng.float(-p.hueJitter, p.hueJitter) : 0.0)

        var p0 = [UInt8](repeating: 0, count: count)
        var p1 = [UInt8](repeating: 0, count: count)
        var p2 = [UInt8](repeating: 0, count: count)
        var p3 = [UInt8](repeating: 0, count: count)
        var d0 = [UInt8](repeating: 0, count: count)
        var d1 = [UInt8](repeating: 0, count: count)
        var d2 = [UInt8](repeating: 0, count: count)
        var d3 = [UInt8](repeating: 0, count: count)

        func scaled(_ px: Int) -> Int {
            Int((Double(px) * coordScale).rounded())
        }

        func runRgbStage(shiftAmt: Double, opR: ChannelOp, opG: ChannelOp, opB: ChannelOp) {
            let maxDx = Int((Double(w) * min(0.5, max(0.0, shiftAmt))).rounded())
            let maxDy = Int((Double(h) * min(0.5, max(0.0, shiftAmt))).rounded())
            out.withUnsafeBufferPointer { src in
                for i in 0..<count {
                    let idx = i * 4
                    p0[i] = src[idx]
                    p1[i] = src[idx + 1]
                    p2[i] = src[idx + 2]
                }
            }
            if p.manualChannels {
                transformPlaneU8(p0, dst: &d0, w: w, h: h, dx: scaled(opR.dx), dy: scaled(opR.dy), mode: opR.transform.intMode, invert: opR.invert)
                transformPlaneU8(p1, dst: &d1, w: w, h: h, dx: scaled(opG.dx), dy: scaled(opG.dy), mode: opG.transform.intMode, invert: opG.invert)
                transformPlaneU8(p2, dst: &d2, w: w, h: h, dx: scaled(opB.dx), dy: scaled(opB.dy), mode: opB.transform.intMode, invert: opB.invert)
            } else {
                let (mR, invR) = pickChannelTransform(rng: &rng, rotateChance: rotChance, flipColorChance: flipChance)
                let (mG, invG) = pickChannelTransform(rng: &rng, rotateChance: rotChance, flipColorChance: flipChance)
                let (mB, invB) = pickChannelTransform(rng: &rng, rotateChance: rotChance, flipColorChance: flipChance)
                transformPlaneU8(p0, dst: &d0, w: w, h: h, dx: rng.int(-maxDx, maxDx), dy: rng.int(-maxDy, maxDy), mode: mR, invert: invR)
                transformPlaneU8(p1, dst: &d1, w: w, h: h, dx: rng.int(-maxDx, maxDx), dy: rng.int(-maxDy, maxDy), mode: mG, invert: invG)
                transformPlaneU8(p2, dst: &d2, w: w, h: h, dx: rng.int(-maxDx, maxDx), dy: rng.int(-maxDy, maxDy), mode: mB, invert: invB)
            }
            out.withUnsafeMutableBufferPointer { dst in
                for i in 0..<count {
                    let idx = i * 4
                    dst[idx] = d0[i]
                    dst[idx + 1] = d1[i]
                    dst[idx + 2] = d2[i]
                    dst[idx + 3] = 255
                }
            }
        }

        if p.rgbPass {
            runRgbStage(shiftAmt: p.rgbShift, opR: p.chR, opG: p.chG, opB: p.chB)
            applyHueShift(&out, count: count, degrees: h1)
        }

        if p.cmykPass {
            let maxDx = Int((Double(w) * min(0.5, max(0.0, p.cmykShift))).rounded())
            let maxDy = Int((Double(h) * min(0.5, max(0.0, p.cmykShift))).rounded())
            let keepK = blackMult > 0.001

            let lut = Self.invMaxLut
            out.withUnsafeBufferPointer { src in
                for i in 0..<count {
                    let idx = i * 4
                    let r = src[idx]
                    let g = src[idx + 1]
                    let b = src[idx + 2]
                    let maxC = max(r, max(g, b))
                    p3[i] = 255 &- maxC
                    if maxC == 0 {
                        p0[i] = 0; p1[i] = 0; p2[i] = 0
                    } else {
                        let inv = lut[Int(maxC)]
                        p0[i] = UInt8(Float(maxC &- r) * inv + 0.5)
                        p1[i] = UInt8(Float(maxC &- g) * inv + 0.5)
                        p2[i] = UInt8(Float(maxC &- b) * inv + 0.5)
                    }
                }
            }

            if p.manualChannels {
                transformPlaneU8(p0, dst: &d0, w: w, h: h, dx: scaled(p.chC.dx), dy: scaled(p.chC.dy), mode: p.chC.transform.intMode, invert: p.chC.invert)
                transformPlaneU8(p1, dst: &d1, w: w, h: h, dx: scaled(p.chM.dx), dy: scaled(p.chM.dy), mode: p.chM.transform.intMode, invert: p.chM.invert)
                transformPlaneU8(p2, dst: &d2, w: w, h: h, dx: scaled(p.chY.dx), dy: scaled(p.chY.dy), mode: p.chY.transform.intMode, invert: p.chY.invert)
                if keepK {
                    transformPlaneU8(p3, dst: &d3, w: w, h: h, dx: scaled(p.chK.dx), dy: scaled(p.chK.dy), mode: p.chK.transform.intMode, invert: p.chK.invert)
                }
            } else {
                let (mC, invC) = pickChannelTransform(rng: &rng, rotateChance: rotChance, flipColorChance: flipChance)
                let (mM, invM) = pickChannelTransform(rng: &rng, rotateChance: rotChance, flipColorChance: flipChance)
                let (mY, invY) = pickChannelTransform(rng: &rng, rotateChance: rotChance, flipColorChance: flipChance)
                let (mK, invK) = pickChannelTransform(rng: &rng, rotateChance: rotChance, flipColorChance: flipChance)
                transformPlaneU8(p0, dst: &d0, w: w, h: h, dx: rng.int(-maxDx, maxDx), dy: rng.int(-maxDy, maxDy), mode: mC, invert: invC)
                transformPlaneU8(p1, dst: &d1, w: w, h: h, dx: rng.int(-maxDx, maxDx), dy: rng.int(-maxDy, maxDy), mode: mM, invert: invM)
                transformPlaneU8(p2, dst: &d2, w: w, h: h, dx: rng.int(-maxDx, maxDx), dy: rng.int(-maxDy, maxDy), mode: mY, invert: invY)
                if keepK {
                    transformPlaneU8(p3, dst: &d3, w: w, h: h, dx: rng.int(-maxDx, maxDx), dy: rng.int(-maxDy, maxDy), mode: mK, invert: invK)
                }
            }

            if !keepK {
                out.withUnsafeMutableBufferPointer { dst in
                    for i in 0..<count {
                        let idx = i * 4
                        dst[idx] = 255 &- d0[i]
                        dst[idx + 1] = 255 &- d1[i]
                        dst[idx + 2] = 255 &- d2[i]
                        dst[idx + 3] = 255
                    }
                }
            } else {
                let inv255: Float = 1.0 / 255.0
                out.withUnsafeMutableBufferPointer { dst in
                    for i in 0..<count {
                        let kv = min(255, Int(Float(d3[i]) * blackMult + 0.5))
                        let omk = Float(255 - kv) * inv255
                        let idx = i * 4
                        dst[idx] = UInt8(Float(255 &- d0[i]) * omk + 0.5)
                        dst[idx + 1] = UInt8(Float(255 &- d1[i]) * omk + 0.5)
                        dst[idx + 2] = UInt8(Float(255 &- d2[i]) * omk + 0.5)
                        dst[idx + 3] = 255
                    }
                }
            }
            applyHueShift(&out, count: count, degrees: h2)
        }

        if p.rgb2Pass {
            runRgbStage(shiftAmt: p.rgb2Shift, opR: p.chR2, opG: p.chG2, opB: p.chB2)
            applyHueShift(&out, count: count, degrees: h3)
        }

        return out
    }

    private static func extractPatch(_ src: [UInt8], imgW: Int, rx: Int, ry: Int, rw: Int, rh: Int) -> [UInt8] {
        var patch = [UInt8](repeating: 255, count: rw * rh * 4)
        patch.withUnsafeMutableBufferPointer { dst in
            src.withUnsafeBufferPointer { s in
                for y in 0..<rh {
                    let srcOff = ((ry + y) * imgW + rx) * 4
                    let dstOff = y * rw * 4
                    for k in 0..<(rw * 4) {
                        dst[dstOff + k] = s[srcOff + k]
                    }
                }
            }
        }
        return patch
    }

    private static func compositePatch(_ dst: inout [UInt8], imgW: Int, patch: [UInt8], rx: Int, ry: Int, rw: Int, rh: Int, featherPx: Double) {
        dst.withUnsafeMutableBufferPointer { d in
            patch.withUnsafeBufferPointer { s in
                for y in 0..<rh {
                    let fy = featherPx > 0.5 ? min(1.0, Double(min(y + 1, rh - y)) / featherPx) : 1.0
                    for x in 0..<rw {
                        let fx = featherPx > 0.5 ? min(1.0, Double(min(x + 1, rw - x)) / featherPx) : 1.0
                        let a = fx * fy
                        let si = (y * rw + x) * 4
                        let di = ((ry + y) * imgW + (rx + x)) * 4
                        if a >= 0.999 {
                            d[di] = s[si]; d[di + 1] = s[si + 1]; d[di + 2] = s[si + 2]; d[di + 3] = 255
                        } else {
                            let inv = 1.0 - a
                            d[di] = clampU8(Double(d[di]) * inv + Double(s[si]) * a)
                            d[di + 1] = clampU8(Double(d[di + 1]) * inv + Double(s[si + 1]) * a)
                            d[di + 2] = clampU8(Double(d[di + 2]) * inv + Double(s[si + 2]) * a)
                            d[di + 3] = 255
                        }
                    }
                }
            }
        }
    }

    private static func effectChannelAlchemy(input: PixelBuffer, p: EffectParams, rng: inout SeededRNG, coordScale: Double) -> PixelBuffer {
        let w = input.width
        let h = input.height
        let feather = min(0.25, max(0.0, p.regionFeather))
        let featherPx = Double(min(w, h)) * feather

        if p.regionMode == .full {
            let bytes = runAlchemyOnPatch(bytes: input.bytes, w: w, h: h, p: p, rng: &rng, coordScale: coordScale)
            return PixelBuffer(width: w, height: h, bytes: bytes)
        }

        if p.regionMode == .rect && !p.invertRegion {
            let rx = max(0, min(w - 2, Int((p.regionX * Double(w)).rounded())))
            let ry = max(0, min(h - 2, Int((p.regionY * Double(h)).rounded())))
            let rw = max(2, min(w - rx, Int((p.regionW * Double(w)).rounded())))
            let rh = max(2, min(h - ry, Int((p.regionH * Double(h)).rounded())))
            var out = input
            let patch = extractPatch(input.bytes, imgW: w, rx: rx, ry: ry, rw: rw, rh: rh)
            let transformed = runAlchemyOnPatch(bytes: patch, w: rw, h: rh, p: p, rng: &rng, coordScale: coordScale)
            compositePatch(&out.bytes, imgW: w, patch: transformed, rx: rx, ry: ry, rw: rw, rh: rh, featherPx: featherPx)
            return out
        }

        if p.regionMode == .multiRect && !p.invertRegion {
            let count = max(1, min(12, p.regionCount))
            var out = input
            for _ in 0..<count {
                let rw = max(16, Int((rng.float(0.18, 0.58) * Double(w)).rounded()))
                let rh = max(16, Int((rng.float(0.18, 0.58) * Double(h)).rounded()))
                let rx = rng.int(0, max(0, w - rw))
                let ry = rng.int(0, max(0, h - rh))
                let patch = extractPatch(out.bytes, imgW: w, rx: rx, ry: ry, rw: rw, rh: rh)
                let transformed = runAlchemyOnPatch(bytes: patch, w: rw, h: rh, p: p, rng: &rng, coordScale: coordScale)
                compositePatch(&out.bytes, imgW: w, patch: transformed, rx: rx, ry: ry, rw: rw, rh: rh, featherPx: featherPx)
            }
            return out
        }

        let fullTransformed = runAlchemyOnPatch(bytes: input.bytes, w: w, h: h, p: p, rng: &rng, coordScale: coordScale)
        var out = input
        let rxN = p.regionX
        let ryN = p.regionY
        let rwN = max(0.05, p.regionW)
        let rhN = max(0.05, p.regionH)
        let cx = (rxN + rwN * 0.5) * Double(w)
        let cy = (ryN + rhN * 0.5) * Double(h)
        let radX = max(1.0, rwN * Double(w) * 0.5)
        let radY = max(1.0, rhN * Double(h) * 0.5)

        var stripRanges: [(Double, Double)] = []
        var boxes: [(Double, Double, Double, Double)] = []
        if p.regionMode == .strips {
            let count = max(1, min(12, p.regionCount))
            for _ in 0..<count {
                let start = rng.float(0.0, 0.85)
                let size = rng.float(0.05, 0.22)
                stripRanges.append((start * Double(h), min(Double(h), (start + size) * Double(h))))
            }
        } else if p.regionMode == .multiRect {
            let count = max(1, min(12, p.regionCount))
            for _ in 0..<count {
                let bw = rng.float(0.18, 0.55) * Double(w)
                let bh = rng.float(0.18, 0.55) * Double(h)
                let bx = rng.float(0.0, max(1.0, Double(w) - bw))
                let by = rng.float(0.0, max(1.0, Double(h) - bh))
                boxes.append((bx, by, bx + bw, by + bh))
            }
        }

        out.bytes.withUnsafeMutableBufferPointer { dst in
            input.bytes.withUnsafeBufferPointer { src in
                fullTransformed.withUnsafeBufferPointer { tr in
                    for y in 0..<h {
                        let yd = Double(y)
                        for x in 0..<w {
                            let xd = Double(x)
                            var mask = 0.0
                            switch p.regionMode {
                            case .ellipse:
                                let dx = (xd - cx) / radX
                                let dy = (yd - cy) / radY
                                let dist = sqrt(dx * dx + dy * dy)
                                if feather > 0.001 {
                                    let edge = max(0.01, feather * 2.0)
                                    mask = min(1.0, max(0.0, (1.0 - dist) / edge + 0.5))
                                } else {
                                    mask = dist <= 1.0 ? 1.0 : 0.0
                                }
                            case .rect:
                                let x0 = rxN * Double(w); let y0 = ryN * Double(h)
                                let x1 = (rxN + rwN) * Double(w); let y1 = (ryN + rhN) * Double(h)
                                mask = (xd >= x0 && xd <= x1 && yd >= y0 && yd <= y1) ? 1.0 : 0.0
                            case .strips:
                                for (s0, s1) in stripRanges where yd >= s0 && yd <= s1 {
                                    mask = 1.0; break
                                }
                            case .multiRect:
                                for (x0, y0, x1, y1) in boxes where xd >= x0 && xd <= x1 && yd >= y0 && yd <= y1 {
                                    mask = 1.0; break
                                }
                            case .full:
                                mask = 1.0
                            }
                            if p.invertRegion { mask = 1.0 - mask }
                            if mask > 0.001 {
                                let i = (y * w + x) * 4
                                let inv = 1.0 - mask
                                dst[i] = clampU8(Double(src[i]) * inv + Double(tr[i]) * mask)
                                dst[i + 1] = clampU8(Double(src[i + 1]) * inv + Double(tr[i + 1]) * mask)
                                dst[i + 2] = clampU8(Double(src[i + 2]) * inv + Double(tr[i + 2]) * mask)
                                dst[i + 3] = 255
                            }
                        }
                    }
                }
            }
        }
        return out
    }
}
