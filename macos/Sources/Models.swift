import Foundation

enum EffectCategory: String, CaseIterable {
    case generator = "Generators"
    case classic = "Evolved Originals"
    case newEffect = "New Effects"
}

enum EffectKind: String, CaseIterable, Identifiable, Codable {
    case genImage = "genimage"
    case chromaticStatic = "genimage2"
    case randomLines = "randomlines"
    case glitchShapes = "glitchshapes"
    case slitscanShapes = "slitscanshapes"
    case interlace = "interlace"
    case pixelSort = "pixelsort"
    case rgbSplit = "rgbsplit"
    case bitcrush = "bitcrush"
    case waveShear = "waveshear"
    case blockScramble = "blockscramble"
    case databend = "databend"
    case channelAlchemy = "channelshifter"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .genImage: return "Color Grid"
        case .chromaticStatic: return "Chromatic Static"
        case .randomLines: return "Random Scanlines"
        case .glitchShapes: return "Glitch Shapes"
        case .slitscanShapes: return "Slitscan Shapes"
        case .interlace: return "Multi-Image Interlace"
        case .pixelSort: return "Pixel Sort"
        case .rgbSplit: return "RGB Split & Drift"
        case .bitcrush: return "Byte-Phase & Bitcrush"
        case .waveShear: return "Wave Shear"
        case .blockScramble: return "Block Scrambler"
        case .databend: return "Databend Echo"
        case .channelAlchemy: return "Channel Shifter"
        }
    }

    var iconName: String {
        switch self {
        case .genImage: return "square.grid.3x3.fill"
        case .chromaticStatic: return "line.3.horizontal"
        case .randomLines: return "text.alignleft"
        case .glitchShapes: return "barcode"
        case .slitscanShapes: return "rectangle.split.3x1.fill"
        case .interlace: return "square.stack.3d.down.right.fill"
        case .pixelSort: return "arrow.up.arrow.down.square.fill"
        case .rgbSplit: return "camera.filters"
        case .bitcrush: return "cpu.fill"
        case .waveShear: return "waveform.path"
        case .blockScramble: return "checkerboard.rectangle"
        case .databend: return "sparkles.rectangle.stack.fill"
        case .channelAlchemy: return "circle.hexagongrid.fill"
        }
    }

    var category: EffectCategory {
        switch self {
        case .genImage, .chromaticStatic: return .generator
        case .randomLines, .glitchShapes, .slitscanShapes, .interlace: return .classic
        case .pixelSort, .rgbSplit, .bitcrush, .waveShear, .blockScramble, .databend, .channelAlchemy: return .newEffect
        }
    }

    var summary: String {
        switch self {
        case .genImage: return "Gradient color blocks & scanline bands (evolved genimage)"
        case .chromaticStatic: return "Psychedelic color strata & split-band static (evolved genimage2)"
        case .randomLines: return "Jumped, smeared & horizontally mirrored scanline strata"
        case .glitchShapes: return "Iconic RGBA byte-phase cyan/red/white bands & shuffled chunks"
        case .slitscanShapes: return "Vertical slit-scan ribbons, neon unaligned barcodes & tile blocks"
        case .interlace: return "Bands, scanline combs, woven checker & glitch-jump interlace"
        case .pixelSort: return "Thresholded span sorting by brightness, hue, saturation or RGB"
        case .rgbSplit: return "Independent R/G/B plane shifts with VHS horizontal band jitter"
        case .bitcrush: return "Raw RGBA byte rotation, bit-depth crush, XOR masks & byte tears"
        case .waveShear: return "Sine, triangle, square, sawtooth or noise scanline displacement"
        case .blockScramble: return "Grid tile shuffle with per-tile flipping and RGB channel swap"
        case .databend: return "Scanline feedback trails (screen/XOR/diff/max) & freeze smears"
        case .channelAlchemy: return "Photoshop RGB→CMYK(drop K)→RGB wrap offset, 180°/flip/invert, hue & marquee"
        }
    }
}

enum BlendModeKind: String, CaseIterable, Identifiable, Codable {
    case normal, multiply, screen, overlay, difference, exclusion, lighten, darken
    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }
}

enum PaletteKind: String, CaseIterable, Identifiable, Codable {
    case random, neon, pastel, warm, cool, cyber, mono
    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }
}

enum GlitchShapesMode: String, CaseIterable, Identifiable, Codable {
    case channelDrift, lines, shapes
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .channelDrift: return "Byte Drift"
        case .lines: return "Shuffled Lines"
        case .shapes: return "Clean Shapes"
        }
    }
}

enum SlitscanMode: String, CaseIterable, Identifiable, Codable {
    case strips, squares
    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }
}

enum InterlacePattern: String, CaseIterable, Identifiable, Codable {
    case bands, scanlines, checker, glitchJump
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .bands: return "Random Bands"
        case .scanlines: return "Scanline Comb"
        case .checker: return "Woven Checker"
        case .glitchJump: return "Glitch Jump"
        }
    }
}

enum SortMetric: String, CaseIterable, Identifiable, Codable {
    case brightness, hue, saturation, red, green, blue
    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }
}

enum WaveformKind: String, CaseIterable, Identifiable, Codable {
    case sine, triangle, square, sawtooth, noise
    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }
}

enum EdgeMode: String, CaseIterable, Identifiable, Codable {
    case wrap, clamp
    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }
}

enum DatabendMode: String, CaseIterable, Identifiable, Codable {
    case screen, xor, difference, max
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .screen: return "Screen"
        case .xor: return "XOR"
        case .difference: return "Difference"
        case .max: return "Lighten Max"
        }
    }
}

enum AlchemyRegionMode: String, CaseIterable, Identifiable, Codable {
    case full, rect, ellipse, strips, multiRect
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .full: return "Full Image"
        case .rect: return "Marquee Rect"
        case .ellipse: return "Ellipse"
        case .strips: return "Random Strips"
        case .multiRect: return "Multi-Marquee"
        }
    }
}

enum ChannelTransformMode: String, CaseIterable, Identifiable, Codable {
    case none, rotate180, flipH, flipV
    var id: String { rawValue }
    var shortLabel: String {
        switch self {
        case .none: return "None"
        case .rotate180: return "180°"
        case .flipH: return "Flip H"
        case .flipV: return "Flip V"
        }
    }
    var intMode: Int {
        switch self {
        case .none: return 0
        case .rotate180: return 1
        case .flipH: return 2
        case .flipV: return 3
        }
    }
}

struct ChannelOp: Equatable, Codable {
    var dx: Int = 0
    var dy: Int = 0
    var transform: ChannelTransformMode = .none
    var invert: Bool = false
}

struct EffectParams: Equatable, Codable {
    // Generators
    var genWidth: Int = 1200
    var genHeight: Int = 1200
    var bands: Int = 20
    var maxColumns: Int = 25
    var gradientStep: Int = 1
    var brightnessBoost: Bool = false
    var scanlinesMode: Bool = false
    var palette: PaletteKind = .random

    // Chromatic Static
    var stripeHeight: Int = 2
    var vertical: Bool = false
    var colorDrift: Double = 0.0
    var splitShift: Bool = false

    // Scanline / Glitch / Slitscan shared
    var flipInterval: Int = 85
    var jumpInterval: Int = 140
    var smearInterval: Int = 60
    var reverseChance: Double = 1.0
    var divisions: Int = 24
    var glitchMode: GlitchShapesMode = .channelDrift
    var byteShift: Int = 1

    // Slitscan
    var slitscanMode: SlitscanMode = .strips
    var freezeScanline: Bool = false
    var unalignedBytes: Bool = true

    // Interlace
    var interlacePattern: InterlacePattern = .bands
    var bandHeight: Int = 24
    var flipSecond: Bool = false
    var offsetY: Int = 0
    var mixRatio: Double = 0.5

    // Pixel Sort
    var sortMetric: SortMetric = .brightness
    var lowThreshold: Double = 0.22
    var highThreshold: Double = 0.85
    var reverseSort: Bool = false

    // RGB Split
    var redX: Int = 18
    var redY: Int = 0
    var greenX: Int = 0
    var greenY: Int = 0
    var blueX: Int = -18
    var blueY: Int = 0
    var bandJitter: Int = 14
    var bandSize: Int = 28

    // Bitcrush / Byte-Phase
    var bytePhase: Int = 1
    var bitDepth: Int = 4
    var xorMask: Int = 0
    var tearAmount: Double = 0.25

    // Wave Shear
    var waveform: WaveformKind = .sine
    var amplitude: Double = 60
    var frequency: Double = 8
    var phase: Double = 0
    var edgeMode: EdgeMode = .wrap

    // Block Scramble
    var cols: Int = 10
    var rows: Int = 10
    var chaos: Double = 0.65
    var allowFlip: Bool = true
    var channelSwap: Bool = true

    // Databend Echo
    var echoOffsetX: Int = 16
    var echoOffsetY: Int = 6
    var feedback: Double = 0.65
    var databendMode: DatabendMode = .screen
    var smearChance: Double = 0.18

    // Channel Alchemy (Photoshop RGB <-> CMYK wrap-offset ritual)
    var manualChannels: Bool = false
    var rgbPass: Bool = true
    var cmykPass: Bool = true
    var rgb2Pass: Bool = true
    var rgbShift: Double = 0.18
    var cmykShift: Double = 0.18
    var rgb2Shift: Double = 0.12
    var deleteBlack: Bool = true
    var blackStrength: Double = 0.0
    var rotate180Chance: Double = 0.25
    var flipColorChance: Double = 0.15
    var randomHue: Bool = true
    var hueJitter: Double = 45.0
    var hueShift1: Double = 0.0
    var hueShift2: Double = 0.0
    var hueShift3: Double = 0.0
    var regionMode: AlchemyRegionMode = .full
    var regionX: Double = 0.15
    var regionY: Double = 0.15
    var regionW: Double = 0.70
    var regionH: Double = 0.70
    var regionCount: Int = 4
    var regionFeather: Double = 0.0
    var invertRegion: Bool = false
    // Individual per-channel pixel shift + transform + invert overrides
    var chR: ChannelOp = ChannelOp(dx: 45, dy: -20)
    var chG: ChannelOp = ChannelOp(dx: -30, dy: 25)
    var chB: ChannelOp = ChannelOp(dx: 15, dy: -40)
    var chC: ChannelOp = ChannelOp(dx: -55, dy: 15)
    var chM: ChannelOp = ChannelOp(dx: 40, dy: 35)
    var chY: ChannelOp = ChannelOp(dx: -25, dy: -50)
    var chK: ChannelOp = ChannelOp(dx: 0, dy: 0)
    var chR2: ChannelOp = ChannelOp(dx: 20, dy: 10)
    var chG2: ChannelOp = ChannelOp(dx: -15, dy: -10)
    var chB2: ChannelOp = ChannelOp(dx: 10, dy: 20)

    static func defaults(for kind: EffectKind) -> EffectParams {
        var p = EffectParams()
        switch kind {
        case .genImage:
            p.bands = 20; p.maxColumns = 24; p.gradientStep = 2; p.palette = .random
        case .chromaticStatic:
            p.stripeHeight = 2; p.colorDrift = 0.15; p.splitShift = false; p.palette = .neon
        case .randomLines:
            p.flipInterval = 65; p.jumpInterval = 110; p.smearInterval = 1; p.reverseChance = 1.0
        case .glitchShapes:
            p.glitchMode = .channelDrift; p.flipInterval = 140; p.jumpInterval = 210; p.smearInterval = 90; p.byteShift = 1; p.divisions = 13
        case .slitscanShapes:
            p.slitscanMode = .strips; p.divisions = 40; p.freezeScanline = false; p.unalignedBytes = true; p.jumpInterval = 180; p.smearInterval = 60
        case .interlace:
            p.interlacePattern = .bands; p.bandHeight = 28; p.mixRatio = 0.5; p.flipSecond = false
        case .pixelSort:
            p.sortMetric = .brightness; p.lowThreshold = 0.22; p.highThreshold = 0.85
        case .rgbSplit:
            p.redX = 18; p.blueX = -18; p.bandJitter = 16; p.bandSize = 26
        case .bitcrush:
            p.bytePhase = 1; p.bitDepth = 4; p.xorMask = 0; p.tearAmount = 0.25
        case .waveShear:
            p.waveform = .sine; p.amplitude = 65; p.frequency = 7; p.edgeMode = .wrap
        case .blockScramble:
            p.cols = 10; p.rows = 10; p.chaos = 0.65; p.allowFlip = true; p.channelSwap = true
        case .databend:
            p.echoOffsetX = 18; p.echoOffsetY = 6; p.feedback = 0.65; p.databendMode = .screen; p.smearChance = 0.2
        case .channelAlchemy:
            p.rgbPass = true; p.cmykPass = true; p.rgb2Pass = true
            p.rgbShift = 0.18; p.cmykShift = 0.18; p.rgb2Shift = 0.12
            p.deleteBlack = true; p.blackStrength = 0.0
            p.rotate180Chance = 0.25; p.flipColorChance = 0.15
            p.randomHue = true; p.hueJitter = 45.0
            p.regionMode = .full
        }
        return p
    }

    mutating func randomize(for kind: EffectKind) {
        switch kind {
        case .genImage:
            bands = Int.random(in: 6...45)
            maxColumns = Int.random(in: 4...45)
            gradientStep = Int.random(in: 0...4)
            brightnessBoost = Bool.random()
            scanlinesMode = Double.random(in: 0...1) < 0.3
            palette = PaletteKind.allCases.randomElement() ?? .random
        case .chromaticStatic:
            stripeHeight = Int.random(in: 1...14)
            vertical = Bool.random()
            colorDrift = Double.random(in: 0...0.85)
            splitShift = Bool.random()
            palette = PaletteKind.allCases.randomElement() ?? .neon
        case .randomLines:
            flipInterval = Int.random(in: 18...160)
            jumpInterval = Int.random(in: 24...220)
            smearInterval = [1, 1, 1, 2, 4, 10, 25].randomElement() ?? 1
            reverseChance = Double.random(in: 0.4...1.0)
            vertical = Bool.random()
        case .glitchShapes:
            glitchMode = GlitchShapesMode.allCases.randomElement() ?? .channelDrift
            divisions = Int.random(in: 4...36)
            flipInterval = Int.random(in: 30...260)
            jumpInterval = Int.random(in: 40...320)
            smearInterval = Int.random(in: 12...200)
            byteShift = Int.random(in: 0...3)
        case .slitscanShapes:
            slitscanMode = SlitscanMode.allCases.randomElement() ?? .strips
            divisions = Int.random(in: 6...90)
            freezeScanline = Bool.random()
            unalignedBytes = Bool.random()
            flipInterval = Int.random(in: 30...180)
            jumpInterval = Int.random(in: 40...260)
            smearInterval = Int.random(in: 10...140)
        case .interlace:
            interlacePattern = InterlacePattern.allCases.randomElement() ?? .bands
            bandHeight = Int.random(in: 4...80)
            flipSecond = Bool.random()
            offsetY = Int.random(in: -120...120)
            mixRatio = Double.random(in: 0.25...0.75)
        case .pixelSort:
            sortMetric = SortMetric.allCases.randomElement() ?? .brightness
            lowThreshold = Double.random(in: 0.05...0.45)
            highThreshold = Double.random(in: (lowThreshold + 0.2)...0.96)
            reverseSort = Bool.random()
            vertical = Bool.random()
        case .rgbSplit:
            redX = Int.random(in: -45...45)
            redY = Int.random(in: -15...15)
            greenX = Int.random(in: -12...12)
            greenY = Int.random(in: -12...12)
            blueX = Int.random(in: -45...45)
            blueY = Int.random(in: -15...15)
            bandJitter = Int.random(in: 0...40)
            bandSize = Int.random(in: 6...60)
        case .bitcrush:
            bytePhase = Int.random(in: 0...3)
            bitDepth = Int.random(in: 2...6)
            xorMask = Bool.random() ? Int.random(in: 0...180) : 0
            tearAmount = Double.random(in: 0...0.65)
        case .waveShear:
            waveform = WaveformKind.allCases.randomElement() ?? .sine
            amplitude = Double.random(in: 15...160)
            frequency = Double.random(in: 1...24)
            phase = Double.random(in: 0...1)
            vertical = Bool.random()
            edgeMode = EdgeMode.allCases.randomElement() ?? .wrap
        case .blockScramble:
            cols = Int.random(in: 4...24)
            rows = Int.random(in: 4...24)
            chaos = Double.random(in: 0.25...1.0)
            allowFlip = Bool.random()
            channelSwap = Bool.random()
        case .databend:
            echoOffsetX = Int.random(in: -45...45)
            echoOffsetY = Int.random(in: 2...28)
            feedback = Double.random(in: 0.3...0.85)
            databendMode = DatabendMode.allCases.randomElement() ?? .screen
            smearChance = Double.random(in: 0...0.5)
        case .channelAlchemy:
            rgbPass = Double.random(in: 0...1) < 0.9
            cmykPass = Double.random(in: 0...1) < 0.95
            rgb2Pass = Double.random(in: 0...1) < 0.75
            if !rgbPass && !cmykPass && !rgb2Pass { cmykPass = true }
            rgbShift = Double.random(in: 0.05...0.38)
            cmykShift = Double.random(in: 0.05...0.38)
            rgb2Shift = Double.random(in: 0.03...0.28)
            deleteBlack = Double.random(in: 0...1) < 0.65
            blackStrength = deleteBlack ? 0.0 : Double.random(in: 0.25...1.25)
            rotate180Chance = Double.random(in: 0.0...0.55)
            flipColorChance = Double.random(in: 0.0...0.35)
            randomHue = Double.random(in: 0...1) < 0.7
            hueJitter = Double.random(in: 15...140)
            hueShift1 = randomHue ? 0 : Double.random(in: -180...180)
            hueShift2 = randomHue ? 0 : Double.random(in: -180...180)
            hueShift3 = randomHue ? 0 : Double.random(in: -180...180)
            rollManualChannels(refWidth: 1000, refHeight: 1000)
        }
    }

    mutating func rollManualChannels(refWidth: Int, refHeight: Int) {
        func makeOp(shift: Double) -> ChannelOp {
            let maxDx = max(12, Int((Double(refWidth) * max(0.05, shift)).rounded()))
            let maxDy = max(12, Int((Double(refHeight) * max(0.05, shift)).rounded()))
            var tr: ChannelTransformMode = .none
            if rotate180Chance > 0 && Double.random(in: 0...1) < rotate180Chance {
                let roll = Double.random(in: 0...1)
                tr = roll < 0.6 ? .rotate180 : (roll < 0.8 ? .flipH : .flipV)
            }
            let inv = flipColorChance > 0 && Double.random(in: 0...1) < flipColorChance
            return ChannelOp(
                dx: Int.random(in: -maxDx...maxDx),
                dy: Int.random(in: -maxDy...maxDy),
                transform: tr,
                invert: inv
            )
        }
        chR = makeOp(shift: rgbShift)
        chG = makeOp(shift: rgbShift)
        chB = makeOp(shift: rgbShift)
        chC = makeOp(shift: cmykShift)
        chM = makeOp(shift: cmykShift)
        chY = makeOp(shift: cmykShift)
        chK = makeOp(shift: cmykShift)
        chR2 = makeOp(shift: rgb2Shift)
        chG2 = makeOp(shift: rgb2Shift)
        chB2 = makeOp(shift: rgb2Shift)
        if randomHue {
            let j = max(10.0, hueJitter)
            hueShift1 = Double(Int.random(in: Int(-j)...Int(j)))
            hueShift2 = Double(Int.random(in: Int(-j)...Int(j)))
            hueShift3 = Double(Int.random(in: Int(-j)...Int(j)))
        }
    }

    func cliFlags(for kind: EffectKind, seed: Int) -> String {
        var parts = ["--seed=\(seed)"]
        switch kind {
        case .genImage:
            parts += ["--bands=\(bands)", "--maxColumns=\(maxColumns)", "--gradientStep=\(gradientStep)", "--palette=\(palette.rawValue)"]
            if brightnessBoost { parts.append("--brightness") }
            if scanlinesMode { parts.append("--scanlines") }
        case .chromaticStatic:
            parts += ["--stripeHeight=\(stripeHeight)", "--colorDrift=\(String(format: "%.2f", colorDrift))", "--palette=\(palette.rawValue)"]
            if vertical { parts.append("--vertical") }
            if splitShift { parts.append("--splitShift") }
        case .randomLines:
            parts += ["--flipInterval=\(flipInterval)", "--jumpInterval=\(jumpInterval)", "--smearInterval=\(smearInterval)", "--reverseChance=\(String(format: "%.2f", reverseChance))"]
            if vertical { parts.append("--vertical") }
        case .glitchShapes:
            parts += ["--mode=\(glitchMode.rawValue)", "--divisions=\(divisions)", "--flipInterval=\(flipInterval)", "--jumpInterval=\(jumpInterval)", "--smearInterval=\(smearInterval)", "--byteShift=\(byteShift)"]
        case .slitscanShapes:
            parts += ["--mode=\(slitscanMode.rawValue)", "--divisions=\(divisions)", "--flipInterval=\(flipInterval)", "--jumpInterval=\(jumpInterval)", "--smearInterval=\(smearInterval)"]
            if freezeScanline { parts.append("--freezeScanline") }
            parts.append("--unalignedBytes=\(unalignedBytes)")
        case .interlace:
            parts += ["--pattern=\(interlacePattern.rawValue)", "--bandHeight=\(bandHeight)", "--offsetY=\(offsetY)", "--mixRatio=\(String(format: "%.2f", mixRatio))"]
            if flipSecond { parts.append("--flipSecond") }
        case .pixelSort:
            parts += ["--metric=\(sortMetric.rawValue)", "--lowThreshold=\(String(format: "%.2f", lowThreshold))", "--highThreshold=\(String(format: "%.2f", highThreshold))"]
            if reverseSort { parts.append("--reverse") }
            if vertical { parts.append("--vertical") }
        case .rgbSplit:
            parts += ["--redX=\(redX)", "--redY=\(redY)", "--greenX=\(greenX)", "--greenY=\(greenY)", "--blueX=\(blueX)", "--blueY=\(blueY)", "--bandJitter=\(bandJitter)", "--bandSize=\(bandSize)"]
        case .bitcrush:
            parts += ["--bytePhase=\(bytePhase)", "--bitDepth=\(bitDepth)", "--xorMask=\(xorMask)", "--tearAmount=\(String(format: "%.2f", tearAmount))"]
        case .waveShear:
            parts += ["--waveform=\(waveform.rawValue)", "--amplitude=\(Int(amplitude))", "--frequency=\(String(format: "%.1f", frequency))", "--phase=\(String(format: "%.2f", phase))", "--edgeMode=\(edgeMode.rawValue)"]
            if vertical { parts.append("--vertical") }
        case .blockScramble:
            parts += ["--cols=\(cols)", "--rows=\(rows)", "--chaos=\(String(format: "%.2f", chaos))", "--allowFlip=\(allowFlip)", "--channelSwap=\(channelSwap)"]
        case .databend:
            parts += ["--echoOffsetX=\(echoOffsetX)", "--echoOffsetY=\(echoOffsetY)", "--feedback=\(String(format: "%.2f", feedback))", "--mode=\(databendMode.rawValue)", "--smearChance=\(String(format: "%.2f", smearChance))"]
        case .channelAlchemy:
            parts += [
                "--manualChannels=\(manualChannels)",
                "--rgbPass=\(rgbPass)", "--cmykPass=\(cmykPass)", "--rgb2Pass=\(rgb2Pass)",
                "--deleteBlack=\(deleteBlack)",
                "--regionMode=\(regionMode.rawValue)"
            ]
            if manualChannels {
                let chs: [(String, ChannelOp)] = [
                    ("r", chR), ("g", chG), ("b", chB),
                    ("c", chC), ("m", chM), ("y", chY), ("k", chK),
                    ("r2", chR2), ("g2", chG2), ("b2", chB2)
                ]
                for (prefix, op) in chs {
                    if op.dx != 0 { parts.append("--\(prefix)X=\(op.dx)") }
                    if op.dy != 0 { parts.append("--\(prefix)Y=\(op.dy)") }
                    if op.transform != .none { parts.append("--\(prefix)Transform=\(op.transform.rawValue)") }
                    if op.invert { parts.append("--\(prefix)Invert=true") }
                }
                if Int(hueShift1) != 0 { parts.append("--hueShift1=\(Int(hueShift1))") }
                if Int(hueShift2) != 0 { parts.append("--hueShift2=\(Int(hueShift2))") }
                if Int(hueShift3) != 0 { parts.append("--hueShift3=\(Int(hueShift3))") }
            } else {
                parts += [
                    "--rgbShift=\(String(format: "%.2f", rgbShift))",
                    "--cmykShift=\(String(format: "%.2f", cmykShift))",
                    "--rgb2Shift=\(String(format: "%.2f", rgb2Shift))",
                    "--rotate180Chance=\(String(format: "%.2f", rotate180Chance))",
                    "--flipColorChance=\(String(format: "%.2f", flipColorChance))",
                    "--randomHue=\(randomHue)",
                    "--hueJitter=\(Int(hueJitter))"
                ]
            }
            if regionMode == .rect || regionMode == .ellipse {
                parts += [
                    "--regionX=\(String(format: "%.2f", regionX))",
                    "--regionY=\(String(format: "%.2f", regionY))",
                    "--regionW=\(String(format: "%.2f", regionW))",
                    "--regionH=\(String(format: "%.2f", regionH))"
                ]
            }
            if regionMode == .strips || regionMode == .multiRect {
                parts.append("--regionCount=\(regionCount)")
            }
            if regionFeather > 0.001 { parts.append("--regionFeather=\(String(format: "%.2f", regionFeather))") }
            if invertRegion { parts.append("--invertRegion") }
        }
        return parts.joined(separator: " ")
    }
}

struct EffectLayer: Identifiable, Equatable, Codable {
    var id: UUID = UUID()
    var kind: EffectKind
    var isEnabled: Bool = true
    var opacity: Double = 1.0
    var blendMode: BlendModeKind = .normal
    var seed: Int = Int.random(in: 1...5_000_000)
    var params: EffectParams

    init(
        kind: EffectKind,
        opacity: Double = 1.0,
        blendMode: BlendModeKind = .normal,
        seed: Int = Int.random(in: 1...5_000_000),
        params: EffectParams? = nil
    ) {
        self.kind = kind
        self.opacity = opacity
        self.blendMode = blendMode
        self.seed = seed
        self.params = params ?? EffectParams.defaults(for: kind)
    }
}

struct GlitchPreset: Identifiable {
    let id = UUID()
    let name: String
    let subtitle: String
    let icon: String
    let makeLayers: () -> [EffectLayer]

    static let all: [GlitchPreset] = [
        GlitchPreset(
            name: "CMYK No-Black",
            subtitle: "RGB » CMYK (-K) » RGB wrap + hue",
            icon: "circle.hexagongrid.fill",
            makeLayers: {
                var p = EffectParams.defaults(for: .channelAlchemy)
                p.rgbPass = true; p.cmykPass = true; p.rgb2Pass = true
                p.rgbShift = 0.18; p.cmykShift = 0.22; p.rgb2Shift = 0.10
                p.deleteBlack = true; p.rotate180Chance = 0.25; p.flipColorChance = 0.12
                p.randomHue = true; p.hueJitter = 45; p.regionMode = .full
                return [EffectLayer(kind: .channelAlchemy, params: p)]
            }
        ),
        GlitchPreset(
            name: "Riso Misprint",
            subtitle: "Tight CMY plate misregistration",
            icon: "printer.fill",
            makeLayers: {
                var p = EffectParams.defaults(for: .channelAlchemy)
                p.rgbPass = false; p.cmykPass = true; p.rgb2Pass = false
                p.cmykShift = 0.06; p.deleteBlack = true
                p.rotate180Chance = 0.0; p.flipColorChance = 0.0
                p.randomHue = true; p.hueJitter = 20; p.regionMode = .full
                return [EffectLayer(kind: .channelAlchemy, params: p)]
            }
        ),
        GlitchPreset(
            name: "180° Ghost",
            subtitle: "Flipped ink double exposure",
            icon: "arrow.triangle.2.circlepath",
            makeLayers: {
                var p = EffectParams.defaults(for: .channelAlchemy)
                p.rgbPass = true; p.cmykPass = true; p.rgb2Pass = true
                p.rgbShift = 0.20; p.cmykShift = 0.24; p.rgb2Shift = 0.14
                p.deleteBlack = true; p.rotate180Chance = 0.65; p.flipColorChance = 0.20
                p.randomHue = true; p.hueJitter = 70; p.regionMode = .full
                return [EffectLayer(kind: .channelAlchemy, params: p)]
            }
        ),
        GlitchPreset(
            name: "Acid Offset",
            subtitle: "Wide wrap + invert + wild hue",
            icon: "flame.fill",
            makeLayers: {
                var p = EffectParams.defaults(for: .channelAlchemy)
                p.rgbPass = true; p.cmykPass = true; p.rgb2Pass = true
                p.rgbShift = 0.34; p.cmykShift = 0.36; p.rgb2Shift = 0.22
                p.deleteBlack = true; p.rotate180Chance = 0.35; p.flipColorChance = 0.30
                p.randomHue = true; p.hueJitter = 140; p.regionMode = .full
                return [EffectLayer(kind: .channelAlchemy, params: p)]
            }
        ),
        GlitchPreset(
            name: "Manual Nudge",
            subtitle: "Exact per-channel pixel sliders",
            icon: "slider.horizontal.3",
            makeLayers: {
                var p = EffectParams.defaults(for: .channelAlchemy)
                p.manualChannels = true; p.rgbPass = true; p.cmykPass = true; p.rgb2Pass = false
                p.deleteBlack = true; p.hueShift1 = 0; p.hueShift2 = 18; p.hueShift3 = 0
                p.regionMode = .full
                return [EffectLayer(kind: .channelAlchemy, params: p)]
            }
        ),
        GlitchPreset(
            name: "Solarized K",
            subtitle: "Heavy invert + Black (K) plate kept",
            icon: "sun.max.fill",
            makeLayers: {
                var p = EffectParams.defaults(for: .channelAlchemy)
                p.rgbPass = true; p.cmykPass = true; p.rgb2Pass = true
                p.rgbShift = 0.14; p.cmykShift = 0.18; p.rgb2Shift = 0.08
                p.deleteBlack = false; p.blackStrength = 0.95
                p.rotate180Chance = 0.15; p.flipColorChance = 0.55
                p.randomHue = true; p.hueJitter = 110; p.regionMode = .full
                return [EffectLayer(kind: .channelAlchemy, params: p)]
            }
        ),
        GlitchPreset(
            name: "Ink Portal",
            subtitle: "Selective marquee CMYK shift + 180° flip",
            icon: "selection.pin.in.out",
            makeLayers: {
                var p = EffectParams.defaults(for: .channelAlchemy)
                p.rgbPass = true; p.cmykPass = true; p.rgb2Pass = true
                p.rgbShift = 0.24; p.cmykShift = 0.26; p.rgb2Shift = 0.14
                p.deleteBlack = true; p.rotate180Chance = 0.45; p.flipColorChance = 0.20
                p.randomHue = true; p.hueJitter = 75
                p.regionMode = .multiRect; p.regionCount = 4; p.regionFeather = 0.0
                return [EffectLayer(kind: .channelAlchemy, params: p)]
            }
        ),
        GlitchPreset(
            name: "Neon Barcode",
            subtitle: "Classic unaligned slitscan freeze",
            icon: "barcode",
            makeLayers: {
                var p = EffectParams.defaults(for: .slitscanShapes)
                p.divisions = 48; p.freezeScanline = true; p.unalignedBytes = true
                return [EffectLayer(kind: .slitscanShapes, params: p)]
            }
        ),
        GlitchPreset(
            name: "Cyan/Red Tear",
            subtitle: "Original glitchshapes byte-phase",
            icon: "bolt.horizontal.fill",
            makeLayers: {
                var p = EffectParams.defaults(for: .glitchShapes)
                p.glitchMode = .channelDrift; p.flipInterval = 95; p.jumpInterval = 155; p.smearInterval = 70; p.byteShift = 1
                return [EffectLayer(kind: .glitchShapes, params: p)]
            }
        ),
        GlitchPreset(
            name: "Gradient Quilt",
            subtitle: "Generative color grid + scanline weave",
            icon: "square.grid.3x3.fill",
            makeLayers: {
                var g = EffectParams.defaults(for: .genImage)
                g.bands = 18; g.maxColumns = 20; g.gradientStep = 2; g.palette = .neon; g.brightnessBoost = true
                return [EffectLayer(kind: .genImage, params: g)]
            }
        ),
        GlitchPreset(
            name: "VHS Meltdown",
            subtitle: "Wave shear + RGB drift + databend",
            icon: "tv.fill",
            makeLayers: {
                var w = EffectParams.defaults(for: .waveShear)
                w.waveform = .sine; w.amplitude = 45; w.frequency = 9
                var r = EffectParams.defaults(for: .rgbSplit)
                r.redX = 24; r.blueX = -24; r.bandJitter = 22; r.bandSize = 18
                var d = EffectParams.defaults(for: .databend)
                d.echoOffsetX = 14; d.echoOffsetY = 5; d.feedback = 0.55; d.databendMode = .screen
                return [
                    EffectLayer(kind: .waveShear, params: w),
                    EffectLayer(kind: .rgbSplit, params: r),
                    EffectLayer(kind: .databend, opacity: 0.75, blendMode: .screen, params: d)
                ]
            }
        ),
        GlitchPreset(
            name: "Sorted Strata",
            subtitle: "Pixel sort + random scanline slices",
            icon: "arrow.up.arrow.down.square.fill",
            makeLayers: {
                var ps = EffectParams.defaults(for: .pixelSort)
                ps.sortMetric = .brightness; ps.lowThreshold = 0.2; ps.highThreshold = 0.85; ps.vertical = true
                var rl = EffectParams.defaults(for: .randomLines)
                rl.flipInterval = 55; rl.jumpInterval = 90; rl.smearInterval = 2
                return [
                    EffectLayer(kind: .pixelSort, params: ps),
                    EffectLayer(kind: .randomLines, opacity: 0.85, blendMode: .normal, params: rl)
                ]
            }
        ),
        GlitchPreset(
            name: "Chaos Mosaic",
            subtitle: "Block scrambler + bitcrush XOR",
            icon: "checkerboard.rectangle",
            makeLayers: {
                var bs = EffectParams.defaults(for: .blockScramble)
                bs.cols = 12; bs.rows = 12; bs.chaos = 0.72; bs.allowFlip = true; bs.channelSwap = true
                var bc = EffectParams.defaults(for: .bitcrush)
                bc.bytePhase = 1; bc.bitDepth = 4; bc.xorMask = 24; bc.tearAmount = 0.25
                return [
                    EffectLayer(kind: .blockScramble, params: bs),
                    EffectLayer(kind: .bitcrush, opacity: 0.65, blendMode: .difference, params: bc)
                ]
            }
        ),
        GlitchPreset(
            name: "Op-Art Weave",
            subtitle: "Self/dual interlace + chromatic static",
            icon: "square.stack.3d.down.right.fill",
            makeLayers: {
                var inter = EffectParams.defaults(for: .interlace)
                inter.interlacePattern = .glitchJump; inter.bandHeight = 18; inter.flipSecond = true
                var st = EffectParams.defaults(for: .chromaticStatic)
                st.stripeHeight = 3; st.palette = .cyber; st.colorDrift = 0.2
                return [
                    EffectLayer(kind: .interlace, params: inter),
                    EffectLayer(kind: .chromaticStatic, opacity: 0.35, blendMode: .overlay, params: st)
                ]
            }
        ),
        GlitchPreset(
            name: "Tape Feedback",
            subtitle: "Databend echo + slitscan ribbons",
            icon: "sparkles.rectangle.stack.fill",
            makeLayers: {
                var sl = EffectParams.defaults(for: .slitscanShapes)
                sl.divisions = 18; sl.freezeScanline = false; sl.unalignedBytes = false; sl.jumpInterval = 110; sl.smearInterval = 18
                var db = EffectParams.defaults(for: .databend)
                db.echoOffsetX = 24; db.echoOffsetY = 8; db.feedback = 0.72; db.databendMode = .difference; db.smearChance = 0.35
                return [
                    EffectLayer(kind: .slitscanShapes, params: sl),
                    EffectLayer(kind: .databend, opacity: 0.8, blendMode: .normal, params: db)
                ]
            }
        )
    ]
}
