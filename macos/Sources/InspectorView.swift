import SwiftUI
import AppKit

struct InspectorView: View {
    @ObservedObject var store: GlitchStore

    var body: some View {
        VStack(spacing: 0) {
            if let idx = store.selectedLayerIndex {
                let layer = store.layers[idx]
                layerInspector(index: idx, layer: layer)
            } else {
                Spacer()
                VStack(spacing: 10) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 30))
                        .foregroundStyle(.secondary)
                    Text("No Effect Selected")
                        .font(.headline)
                    Text("Add or select an effect layer on the left to tune its parameters.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                Spacer()
            }

            Divider()
            cliFooter
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    @ViewBuilder
    private func layerInspector(index: Int, layer: EffectLayer) -> some View {
        let binding = Binding<EffectLayer>(
            get: {
                guard index < store.layers.count else { return layer }
                return store.layers[index]
            },
            set: { newValue in
                guard index < store.layers.count else { return }
                store.layers[index] = newValue
                store.scheduleRender()
            }
        )

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Header
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Image(systemName: layer.kind.iconName)
                            .foregroundStyle(.cyan)
                            .font(.title3)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(layer.kind.displayName)
                                .font(.headline)
                            Text(layer.kind.category.rawValue)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            store.resetSelectedLayer()
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help("Reset layer parameters")
                    }

                    Text(layer.kind.summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    // Dedicated Randomize Bar: Seed Only | Params Only | Params + Seed
                    HStack(spacing: 6) {
                        Button {
                            store.rerollSelectedSeed()
                        } label: {
                            Label("Seed", systemImage: "shuffle")
                                .font(.caption2.weight(.medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help("Re-roll only the seed (keeps current parameters)")

                        Button {
                            store.randomizeSelectedParamsOnly()
                        } label: {
                            Label("Params", systemImage: "slider.horizontal.3")
                                .font(.caption2.weight(.medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help("Randomize parameters only (keeps current seed) (⌘⌥R)")

                        Button {
                            store.randomizeSelectedLayer()
                        } label: {
                            Label("Both", systemImage: "dice.fill")
                                .font(.caption2.weight(.medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.cyan)
                        .controlSize(.small)
                        .help("Randomize both parameters and seed (⌘⇧R)")
                    }
                    .padding(.top, 2)
                }

                // Seed & Blending Card
                InspectorSection(title: "Layer & Seed") {
                    HStack {
                        Text("Seed")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        TextField("Seed", value: binding.seed, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.caption, design: .monospaced))
                            .frame(width: 105)
                        Button {
                            binding.wrappedValue.seed = Int.random(in: 1...5_000_000)
                        } label: {
                            Image(systemName: "shuffle")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help("New random seed")
                    }

                    SliderRow(
                        label: "Opacity",
                        value: binding.opacity,
                        range: 0...1,
                        format: { "\(Int($0 * 100))%" }
                    )

                    HStack {
                        Text("Blend")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Picker("", selection: binding.blendMode) {
                            ForEach(BlendModeKind.allCases) { m in
                                Text(m.displayName).tag(m)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 145)
                    }
                }

                // Effect-specific controls
                InspectorSection(title: "Parameters") {
                    effectControls(kind: layer.kind, params: binding.params)
                }
            }
            .padding(14)
        }
    }

    @ViewBuilder
    private func effectControls(kind: EffectKind, params: Binding<EffectParams>) -> some View {
        switch kind {
        case .genImage:
            IntSliderRow(label: "Horizontal Bands", value: params.bands, range: 1...80)
            IntSliderRow(label: "Max Columns", value: params.maxColumns, range: 1...80)
            IntSliderRow(label: "Gradient Step", value: params.gradientStep, range: 0...8)
            PalettePickerRow(palette: params.palette)
            Toggle("Scanlines Mode", isOn: params.scanlinesMode).font(.caption)
            Toggle("Brightness Boost", isOn: params.brightnessBoost).font(.caption)
            if store.primaryCGImage == nil {
                Divider()
                IntSliderRow(label: "Canvas Width", value: params.genWidth, range: 400...2500, step: 100)
                IntSliderRow(label: "Canvas Height", value: params.genHeight, range: 400...2500, step: 100)
            }

        case .chromaticStatic:
            IntSliderRow(label: "Stripe Thickness", value: params.stripeHeight, range: 1...40)
            SliderRow(label: "Color Drift", value: params.colorDrift, range: 0...1, format: { "\(Int($0 * 100))%" })
            PalettePickerRow(palette: params.palette)
            Toggle("Vertical Stripes", isOn: params.vertical).font(.caption)
            Toggle("Split-Half Offset", isOn: params.splitShift).font(.caption)

        case .randomLines:
            IntSliderRow(label: "Flip Interval", value: params.flipInterval, range: 5...300)
            IntSliderRow(label: "Jump Interval", value: params.jumpInterval, range: 5...350)
            IntSliderRow(label: "Smear Interval", value: params.smearInterval, range: 1...80)
            SliderRow(label: "Reverse Chance", value: params.reverseChance, range: 0...1, format: { "\(Int($0 * 100))%" })
            Toggle("Vertical Orientation", isOn: params.vertical).font(.caption)

        case .glitchShapes:
            Picker("Mode", selection: params.glitchMode) {
                ForEach(GlitchShapesMode.allCases) { m in
                    Text(m.displayName).tag(m)
                }
            }
            .pickerStyle(.segmented)
            IntSliderRow(label: "Byte Phase Shift", value: params.byteShift, range: 0...3)
            IntSliderRow(label: "Flip Interval", value: params.flipInterval, range: 5...350)
            IntSliderRow(label: "Jump Interval", value: params.jumpInterval, range: 10...400)
            IntSliderRow(label: "Smear Interval", value: params.smearInterval, range: 1...250)
            if params.wrappedValue.glitchMode == .lines {
                IntSliderRow(label: "Divisions", value: params.divisions, range: 2...60)
            }

        case .slitscanShapes:
            Picker("Mode", selection: params.slitscanMode) {
                ForEach(SlitscanMode.allCases) { m in
                    Text(m.displayName).tag(m)
                }
            }
            .pickerStyle(.segmented)
            IntSliderRow(label: "Divisions", value: params.divisions, range: 2...140)
            Toggle("Freeze Barcode (Classic Bug)", isOn: params.freezeScanline).font(.caption)
            Toggle("Unaligned RGBA Neon Shift", isOn: params.unalignedBytes).font(.caption)
            if !params.wrappedValue.freezeScanline {
                IntSliderRow(label: "Jump Interval", value: params.jumpInterval, range: 10...400)
                IntSliderRow(label: "Smear Interval", value: params.smearInterval, range: 1...200)
                IntSliderRow(label: "Flip Interval", value: params.flipInterval, range: 10...300)
            }

        case .interlace:
            Picker("Pattern", selection: params.interlacePattern) {
                ForEach(InterlacePattern.allCases) { m in
                    Text(m.displayName).tag(m)
                }
            }
            .labelsHidden()
            IntSliderRow(label: "Band / Tile Size", value: params.bandHeight, range: 1...140)
            SliderRow(label: "Image B Mix", value: params.mixRatio, range: 0.05...0.95, format: { "\(Int($0 * 100))%" })
            IntSliderRow(label: "Vertical Offset", value: params.offsetY, range: -300...300)
            Toggle("Flip Image B Horizontally", isOn: params.flipSecond).font(.caption)
            if store.secondaryCGImage == nil {
                Text("Tip: Load Image B on the left, or leave empty to self-interlace!")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

        case .pixelSort:
            HStack {
                Text("Sort By").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Picker("", selection: params.sortMetric) {
                    ForEach(SortMetric.allCases) { m in
                        Text(m.displayName).tag(m)
                    }
                }
                .labelsHidden()
                .frame(width: 140)
            }
            SliderRow(label: "Low Threshold", value: params.lowThreshold, range: 0...0.95, format: { String(format: "%.2f", $0) })
            SliderRow(label: "High Threshold", value: params.highThreshold, range: 0.05...1.0, format: { String(format: "%.2f", $0) })
            Toggle("Reverse Order", isOn: params.reverseSort).font(.caption)
            Toggle("Vertical Columns", isOn: params.vertical).font(.caption)

        case .rgbSplit:
            IntSliderRow(label: "Red X", value: params.redX, range: -80...80)
            IntSliderRow(label: "Red Y", value: params.redY, range: -40...40)
            IntSliderRow(label: "Green X", value: params.greenX, range: -80...80)
            IntSliderRow(label: "Green Y", value: params.greenY, range: -40...40)
            IntSliderRow(label: "Blue X", value: params.blueX, range: -80...80)
            IntSliderRow(label: "Blue Y", value: params.blueY, range: -40...40)
            Divider()
            IntSliderRow(label: "VHS Band Jitter", value: params.bandJitter, range: 0...80)
            IntSliderRow(label: "Band Height", value: params.bandSize, range: 2...100)

        case .bitcrush:
            IntSliderRow(label: "RGBA Byte Phase", value: params.bytePhase, range: 0...3)
            IntSliderRow(label: "Color Bit Depth", value: params.bitDepth, range: 1...8)
            IntSliderRow(label: "XOR Byte Mask", value: params.xorMask, range: 0...255)
            SliderRow(label: "Byte Tear Freq", value: params.tearAmount, range: 0...1, format: { "\(Int($0 * 100))%" })

        case .waveShear:
            HStack {
                Text("Wave").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Picker("", selection: params.waveform) {
                    ForEach(WaveformKind.allCases) { m in
                        Text(m.displayName).tag(m)
                    }
                }
                .labelsHidden()
                .frame(width: 140)
            }
            SliderRow(label: "Amplitude", value: params.amplitude, range: 0...260, format: { "\(Int($0)) px" })
            SliderRow(label: "Frequency", value: params.frequency, range: 0.5...40, format: { String(format: "%.1f", $0) })
            SliderRow(label: "Phase", value: params.phase, range: 0...1, format: { String(format: "%.2f", $0) })
            Picker("Edges", selection: params.edgeMode) {
                ForEach(EdgeMode.allCases) { m in
                    Text(m.displayName).tag(m)
                }
            }
            .pickerStyle(.segmented)
            Toggle("Vertical Shear", isOn: params.vertical).font(.caption)

        case .blockScramble:
            IntSliderRow(label: "Columns", value: params.cols, range: 2...36)
            IntSliderRow(label: "Rows", value: params.rows, range: 2...36)
            SliderRow(label: "Chaos", value: params.chaos, range: 0...1, format: { "\(Int($0 * 100))%" })
            Toggle("Mirror Tiles", isOn: params.allowFlip).font(.caption)
            Toggle("Permute RGB Channels", isOn: params.channelSwap).font(.caption)

        case .databend:
            Picker("Echo Mode", selection: params.databendMode) {
                ForEach(DatabendMode.allCases) { m in
                    Text(m.displayName).tag(m)
                }
            }
            .labelsHidden()
            IntSliderRow(label: "Echo Offset X", value: params.echoOffsetX, range: -80...80)
            IntSliderRow(label: "Echo Offset Y", value: params.echoOffsetY, range: 1...60)
            SliderRow(label: "Feedback", value: params.feedback, range: 0...0.95, format: { "\(Int($0 * 100))%" })
            SliderRow(label: "Freeze Smear", value: params.smearChance, range: 0...1, format: { "\(Int($0 * 100))%" })

        case .channelAlchemy:
            let maxX = max(100, store.canvasRefWidth / 2)
            let maxY = max(100, store.canvasRefHeight / 2)
            let activeStages: [String] = {
                var s: [String] = []
                if params.wrappedValue.rgbPass { s.append("RGB") }
                if params.wrappedValue.cmykPass { s.append(params.wrappedValue.deleteBlack ? "CMYK [-K]" : "CMYK") }
                if params.wrappedValue.rgb2Pass { s.append("RGB") }
                return s
            }()

            HStack {
                Text("Pipeline")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(activeStages.isEmpty ? "BYPASS" : activeStages.joined(separator: " » "))
                    .font(.system(.caption2, design: .monospaced).bold())
                    .foregroundStyle(.cyan)
            }

            Picker("Control", selection: params.manualChannels) {
                Text("Auto (Seed)").tag(false)
                Text("Manual Channels").tag(true)
            }
            .pickerStyle(.segmented)

            if params.wrappedValue.manualChannels {
                Button {
                    store.rollManualChannelsForSelected()
                } label: {
                    Label("Roll Random Offsets into Sliders", systemImage: "dice")
                        .font(.caption)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Fill all individual channel X/Y sliders, transforms & hues with random values you can tweak")
            }

            Divider()

            // Stage 1: RGB
            Toggle("1. RGB Wrap Offset Pass", isOn: params.rgbPass).font(.caption.bold())
            if params.wrappedValue.rgbPass {
                if params.wrappedValue.manualChannels {
                    DisclosureGroup("RGB Channel Shifts (px)") {
                        VStack(spacing: 8) {
                            ChannelOpControl(title: "Red", dotColor: .red, op: params.chR, maxX: maxX, maxY: maxY)
                            ChannelOpControl(title: "Green", dotColor: .green, op: params.chG, maxX: maxX, maxY: maxY)
                            ChannelOpControl(title: "Blue", dotColor: .blue, op: params.chB, maxX: maxX, maxY: maxY)
                            SliderRow(label: "Hue Shift #1", value: params.hueShift1, range: -180...180, format: { "\(Int($0))°" })
                        }
                        .padding(.top, 4)
                    }
                    .font(.caption)
                } else {
                    SliderRow(label: "RGB Wrap Amount", value: params.rgbShift, range: 0...0.5, format: { "\(Int($0 * 100))%" })
                }
            }

            Divider()

            // Stage 2: CMYK
            Toggle("2. CMYK Plate Offset Pass", isOn: params.cmykPass).font(.caption.bold())
            if params.wrappedValue.cmykPass {
                Toggle("Delete Black (Drop K Plate)", isOn: params.deleteBlack).font(.caption)
                if !params.wrappedValue.deleteBlack {
                    SliderRow(label: "Black (K) Ink", value: params.blackStrength, range: 0...1.5, format: { "\(Int($0 * 100))%" })
                }
                if params.wrappedValue.manualChannels {
                    DisclosureGroup("CMYK Plate Shifts (px)") {
                        VStack(spacing: 8) {
                            ChannelOpControl(title: "Cyan", dotColor: .cyan, op: params.chC, maxX: maxX, maxY: maxY)
                            ChannelOpControl(title: "Magenta", dotColor: .pink, op: params.chM, maxX: maxX, maxY: maxY)
                            ChannelOpControl(title: "Yellow", dotColor: .yellow, op: params.chY, maxX: maxX, maxY: maxY)
                            if !params.wrappedValue.deleteBlack {
                                ChannelOpControl(title: "Black (K)", dotColor: .gray, op: params.chK, maxX: maxX, maxY: maxY)
                            }
                            SliderRow(label: "Hue Shift #2", value: params.hueShift2, range: -180...180, format: { "\(Int($0))°" })
                        }
                        .padding(.top, 4)
                    }
                    .font(.caption)
                } else {
                    SliderRow(label: "CMYK Wrap Amount", value: params.cmykShift, range: 0...0.5, format: { "\(Int($0 * 100))%" })
                }
            }

            Divider()

            // Stage 3: Return to RGB
            Toggle("3. Return-to-RGB Pass", isOn: params.rgb2Pass).font(.caption.bold())
            if params.wrappedValue.rgb2Pass {
                if params.wrappedValue.manualChannels {
                    DisclosureGroup("RGB #2 Channel Shifts (px)") {
                        VStack(spacing: 8) {
                            ChannelOpControl(title: "Red #2", dotColor: .red, op: params.chR2, maxX: maxX, maxY: maxY)
                            ChannelOpControl(title: "Green #2", dotColor: .green, op: params.chG2, maxX: maxX, maxY: maxY)
                            ChannelOpControl(title: "Blue #2", dotColor: .blue, op: params.chB2, maxX: maxX, maxY: maxY)
                            SliderRow(label: "Hue Shift #3", value: params.hueShift3, range: -180...180, format: { "\(Int($0))°" })
                        }
                        .padding(.top, 4)
                    }
                    .font(.caption)
                } else {
                    SliderRow(label: "RGB #2 Wrap Amount", value: params.rgb2Shift, range: 0...0.5, format: { "\(Int($0 * 100))%" })
                }
            }

            if !params.wrappedValue.manualChannels {
                Divider()
                // Auto-mode Channel Transforms & Hue
                SliderRow(label: "180° / Flip Chance", value: params.rotate180Chance, range: 0...1, format: { "\(Int($0 * 100))%" })
                SliderRow(label: "Flip Color (Invert)", value: params.flipColorChance, range: 0...1, format: { "\(Int($0 * 100))%" })
                Toggle("Random Mid-Pass Hue", isOn: params.randomHue).font(.caption)
                if params.wrappedValue.randomHue {
                    SliderRow(label: "Hue Jitter Range", value: params.hueJitter, range: 0...180, format: { "±\(Int($0))°" })
                } else {
                    SliderRow(label: "Hue Shift #1 (RGB)", value: params.hueShift1, range: -180...180, format: { "\(Int($0))°" })
                    SliderRow(label: "Hue Shift #2 (CMYK)", value: params.hueShift2, range: -180...180, format: { "\(Int($0))°" })
                    SliderRow(label: "Hue Shift #3 (Final)", value: params.hueShift3, range: -180...180, format: { "\(Int($0))°" })
                }
            }

            Divider()
            // Selective Region / Marquee
            HStack {
                Text("Region").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Picker("", selection: params.regionMode) {
                    ForEach(AlchemyRegionMode.allCases) { m in
                        Text(m.displayName).tag(m)
                    }
                }
                .labelsHidden()
                .frame(width: 145)
            }
            if params.wrappedValue.regionMode == .rect || params.wrappedValue.regionMode == .ellipse {
                Text("Tip: Drag directly on the canvas to draw your marquee selection!")
                    .font(.caption2)
                    .foregroundStyle(.cyan)
                SliderRow(label: "X", value: params.regionX, range: 0...0.92, format: { "\(Int($0 * 100))%" })
                SliderRow(label: "Y", value: params.regionY, range: 0...0.92, format: { "\(Int($0 * 100))%" })
                SliderRow(label: "Width", value: params.regionW, range: 0.08...1.0, format: { "\(Int($0 * 100))%" })
                SliderRow(label: "Height", value: params.regionH, range: 0.08...1.0, format: { "\(Int($0 * 100))%" })
            }
            if params.wrappedValue.regionMode == .strips || params.wrappedValue.regionMode == .multiRect {
                IntSliderRow(label: "Region Count", value: params.regionCount, range: 1...12)
            }
            if params.wrappedValue.regionMode != .full {
                SliderRow(label: "Edge Feather", value: params.regionFeather, range: 0...0.25, format: { "\(Int($0 * 100))%" })
                Toggle("Invert Selection", isOn: params.invertRegion).font(.caption)
            }
        }
    }

    private var cliFooter: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("CLI Equivalent", systemImage: "terminal")
                    .font(.caption2.bold())
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Copy") {
                    let pb = NSPasteboard.general
                    pb.clearContents()
                    pb.setString(store.cliCommandPreview, forType: .string)
                    store.showToast("Copied CLI command")
                }
                .buttonStyle(.borderless)
                .font(.caption2)
            }
            Text(store.cliCommandPreview)
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(3)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6)
                .background(Color.black.opacity(0.25))
                .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .padding(12)
    }
}

private struct InspectorSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.caption2.bold())
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 10) {
                content
            }
            .padding(10)
            .background(Color.white.opacity(0.04))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.white.opacity(0.07), lineWidth: 1)
            )
        }
    }
}

private struct SliderRow: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let format: (Double) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label).font(.caption)
                Spacer()
                Text(format(value))
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.cyan)
            }
            Slider(value: $value, in: range)
                .controlSize(.small)
        }
    }
}

private struct IntSliderRow: View {
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    var step: Int = 1

    var body: some View {
        let doubleBinding = Binding<Double>(
            get: { Double(value) },
            set: {
                let raw = Int($0.rounded())
                let snapped = step > 1 ? (raw / step) * step : raw
                value = min(range.upperBound, max(range.lowerBound, snapped))
            }
        )
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label).font(.caption)
                Spacer()
                Text("\(value)")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.cyan)
            }
            Slider(value: doubleBinding, in: Double(range.lowerBound)...Double(range.upperBound))
                .controlSize(.small)
        }
    }
}

private struct PalettePickerRow: View {
    @Binding var palette: PaletteKind
    var body: some View {
        HStack {
            Text("Palette").font(.caption).foregroundStyle(.secondary)
            Spacer()
            Picker("", selection: $palette) {
                ForEach(PaletteKind.allCases) { p in
                    Text(p.displayName).tag(p)
                }
            }
            .labelsHidden()
            .frame(width: 140)
        }
    }
}

private struct ChannelOpControl: View {
    let title: String
    let dotColor: Color
    @Binding var op: ChannelOp
    let maxX: Int
    let maxY: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 8, height: 8)
                Text(title)
                    .font(.caption.bold())
                Spacer()
                Picker("", selection: $op.transform) {
                    ForEach(ChannelTransformMode.allCases) { mode in
                        Text(mode.shortLabel).tag(mode)
                    }
                }
                .labelsHidden()
                .controlSize(.mini)
                .frame(width: 72)

                Toggle("Inv", isOn: $op.invert)
                    .toggleStyle(.checkbox)
                    .font(.caption2)

                Button {
                    op = ChannelOp()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 9))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Zero out \(title)")
            }

            HStack(spacing: 6) {
                Text("X")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(width: 10)
                Slider(
                    value: Binding(
                        get: { Double(op.dx) },
                        set: { op.dx = Int($0.rounded()) }
                    ),
                    in: Double(-maxX)...Double(maxX)
                )
                .controlSize(.mini)
                Text("\(op.dx)px")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.cyan)
                    .frame(width: 44, alignment: .trailing)
            }

            HStack(spacing: 6) {
                Text("Y")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(width: 10)
                Slider(
                    value: Binding(
                        get: { Double(op.dy) },
                        set: { op.dy = Int($0.rounded()) }
                    ),
                    in: Double(-maxY)...Double(maxY)
                )
                .controlSize(.mini)
                Text("\(op.dy)px")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.cyan)
                    .frame(width: 44, alignment: .trailing)
            }
        }
        .padding(7)
        .background(Color.black.opacity(0.22))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
