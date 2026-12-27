import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var store: GlitchStore
    @State private var showGalleryPopover = false
    @State private var galleryTargetSecondary = false
    @State private var isDropTargeted = false

    var body: some View {
        HStack(spacing: 0) {
            leftSidebar
                .frame(width: 280)

            Divider()

            centerViewport
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()

            InspectorView(store: store)
                .frame(width: 335)
        }
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button {
                    store.openFilePanel(isSecondary: false)
                } label: {
                    Label("Open", systemImage: "photo.badge.plus")
                }
                .help("Open source image (⌘O)")
            }

            ToolbarItemGroup(placement: .principal) {
                Button {
                    store.rerollAllSeeds()
                } label: {
                    Label("Seeds", systemImage: "shuffle")
                }
                .disabled(store.layers.isEmpty)
                .help("Re-roll all layer seeds, keeping params (⌘R)")

                Button {
                    store.randomizeAllParamsOnly()
                } label: {
                    Label("Params", systemImage: "slider.horizontal.3")
                }
                .disabled(store.layers.isEmpty)
                .help("Randomize params for all layers, keeping seeds")

                Button {
                    store.randomizeAllLayers()
                } label: {
                    Label("Both", systemImage: "dice.fill")
                }
                .disabled(store.layers.isEmpty)
                .help("Randomize params and seeds for all layers")

                Button {
                    store.surpriseMe()
                } label: {
                    Label("Surprise Me", systemImage: "sparkles")
                }
                .help("Build a random multi-layer glitch stack")

                Toggle(isOn: $store.showCompareSplit) {
                    Label("Split", systemImage: "rectangle.lefthalf.inset.filled")
                }
                .toggleStyle(.button)
                .disabled(store.primaryCGImage == nil)
                .help("Compare before / after")

                Toggle(isOn: $store.fullResPreview) {
                    Label("Full Res", systemImage: "4k.tv")
                }
                .toggleStyle(.button)
                .help("Toggle full-resolution live preview")
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    store.copyResultToClipboard()
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                }
                .help("Copy full-resolution output to clipboard (⌘C)")

                Button {
                    store.quickSaveToOutput()
                } label: {
                    Label("Quick Save", systemImage: "tray.and.arrow.down.fill")
                }
                .help("Save full-resolution JPEG directly to output/ (⌘S)")

                Button {
                    store.exportWithSavePanel()
                } label: {
                    Label("Export…", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.borderedProminent)
                .tint(.cyan)
                .help("Export PNG or JPEG (⌘⇧S)")
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Left Sidebar
    private var leftSidebar: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Source Images
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("SOURCES")
                                .font(.caption2.bold())
                                .foregroundStyle(.secondary)
                            Spacer()
                            if store.primaryCGImage != nil || store.secondaryCGImage != nil {
                                Button {
                                    store.swapPrimaryAndSecondary()
                                } label: {
                                    Image(systemName: "arrow.left.arrow.right")
                                        .font(.caption2)
                                }
                                .buttonStyle(.borderless)
                                .help("Swap Image A & Image B")
                            }
                        }

                        HStack(spacing: 8) {
                            sourceCard(
                                label: "Image A",
                                cgImage: store.primaryCGImage,
                                filename: store.primaryURL?.lastPathComponent,
                                onOpen: { store.openFilePanel(isSecondary: false) },
                                onClear: { store.clearImage(isSecondary: false) }
                            )
                            sourceCard(
                                label: "Image B",
                                cgImage: store.secondaryCGImage,
                                filename: store.secondaryURL?.lastPathComponent,
                                onOpen: { store.openFilePanel(isSecondary: true) },
                                onClear: { store.clearImage(isSecondary: true) }
                            )
                        }
                    }

                    // Curated Presets
                    VStack(alignment: .leading, spacing: 8) {
                        Text("PRESETS")
                            .font(.caption2.bold())
                            .foregroundStyle(.secondary)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                            ForEach(GlitchPreset.all) { preset in
                                Button {
                                    store.applyPreset(preset)
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: preset.icon)
                                            .font(.caption2)
                                            .foregroundStyle(.cyan)
                                        Text(preset.name)
                                            .font(.caption2.weight(.medium))
                                            .lineLimit(1)
                                        Spacer(minLength: 0)
                                    }
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 6)
                                    .background(Color.white.opacity(0.05))
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
                                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                                .help(preset.subtitle)
                            }
                        }
                    }

                    // Effect Pipeline Stack
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("EFFECT PIPELINE (\(store.layers.count))")
                                .font(.caption2.bold())
                                .foregroundStyle(.secondary)
                            Spacer()
                            Menu {
                                ForEach(EffectCategory.allCases, id: \.self) { cat in
                                    Section(cat.rawValue) {
                                        ForEach(EffectKind.allCases.filter { $0.category == cat }) { kind in
                                            Button {
                                                store.addLayer(kind)
                                            } label: {
                                                Label(kind.displayName, systemImage: kind.iconName)
                                            }
                                        }
                                    }
                                }
                            } label: {
                                Label("Add", systemImage: "plus.circle.fill")
                                    .font(.caption.bold())
                            }
                            .menuStyle(.borderlessButton)
                            .fixedSize()
                        }

                        if store.layers.isEmpty {
                            Text("Empty stack — click + Add or pick a preset above.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .padding(10)
                                .frame(maxWidth: .infinity)
                                .background(Color.white.opacity(0.03))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        } else {
                            VStack(spacing: 6) {
                                ForEach(Array(store.layers.enumerated()), id: \.element.id) { idx, layer in
                                    layerRow(layer: layer, index: idx)
                                }
                            }
                        }
                    }
                }
                .padding(12)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func sourceCard(
        label: String,
        cgImage: CGImage?,
        filename: String?,
        onOpen: @escaping () -> Void,
        onClear: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 4) {
            ZStack(alignment: .topTrailing) {
                Button(action: onOpen) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 7)
                            .fill(Color.black.opacity(0.35))
                        if let cg = cgImage {
                            Image(decorative: cg, scale: 1.0)
                                .resizable()
                                .scaledToFill()
                                .frame(height: 62)
                                .clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 7))
                        } else {
                            VStack(spacing: 3) {
                                Image(systemName: "photo")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(label)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(height: 62)
                    .overlay(
                        RoundedRectangle(cornerRadius: 7)
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)

                if cgImage != nil {
                    Button(action: onClear) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.85))
                            .shadow(radius: 2)
                    }
                    .buttonStyle(.plain)
                    .padding(4)
                }
            }
            Text(filename ?? "\(label) (none)")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private func layerRow(layer: EffectLayer, index: Int) -> some View {
        let isSelected = store.selectedLayerID == layer.id
        return HStack(spacing: 7) {
            Button {
                store.toggleLayer(layer.id)
            } label: {
                Image(systemName: layer.isEnabled ? "eye.fill" : "eye.slash")
                    .font(.caption)
                    .foregroundStyle(layer.isEnabled ? .cyan : .secondary)
            }
            .buttonStyle(.plain)

            Image(systemName: layer.kind.iconName)
                .font(.caption)
                .foregroundStyle(isSelected ? .cyan : .secondary)
                .frame(width: 16)

            VStack(alignment: .leading, spacing: 1) {
                Text(layer.kind.displayName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(layer.isEnabled ? .primary : .secondary)
                    .lineLimit(1)
                Text("\(layer.blendMode.displayName) • \(Int(layer.opacity * 100))%")
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            HStack(spacing: 2) {
                Button { store.moveLayer(layer.id, direction: -1) } label: {
                    Image(systemName: "chevron.up").font(.system(size: 9))
                }
                .buttonStyle(.plain)
                .disabled(index == 0)

                Button { store.moveLayer(layer.id, direction: 1) } label: {
                    Image(systemName: "chevron.down").font(.system(size: 9))
                }
                .buttonStyle(.plain)
                .disabled(index == store.layers.count - 1)

                Button { store.duplicateLayer(layer.id) } label: {
                    Image(systemName: "plus.square.on.square").font(.system(size: 10))
                }
                .buttonStyle(.plain)
                .help("Duplicate layer")

                Button { store.removeLayer(layer.id) } label: {
                    Image(systemName: "trash").font(.system(size: 10)).foregroundStyle(.red.opacity(0.8))
                }
                .buttonStyle(.plain)
                .help("Delete layer")
            }
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(isSelected ? Color.cyan.opacity(0.16) : Color.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .stroke(isSelected ? Color.cyan.opacity(0.7) : Color.white.opacity(0.06), lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            store.selectedLayerID = layer.id
        }
    }

    // MARK: - Center Viewport
    private var centerViewport: some View {
        ZStack {
            Color(red: 0.07, green: 0.075, blue: 0.09)

            if let rendered = store.renderedImage {
                GeometryReader { geo in
                    ScrollView([.horizontal, .vertical]) {
                        ZStack {
                            if store.showCompareSplit, let original = store.primaryCGImage {
                                SplitCompareView(
                                    original: original,
                                    processed: rendered,
                                    split: $store.comparePosition
                                )
                                .frame(
                                    width: max(200, (geo.size.width - 48) * store.zoomScale),
                                    height: max(200, (geo.size.height - 70) * store.zoomScale)
                                )
                            } else {
                                Image(decorative: rendered, scale: 1.0)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .overlay {
                                        if let idx = store.selectedLayerIndex,
                                           store.layers[idx].kind == .channelAlchemy,
                                           (store.layers[idx].params.regionMode == .rect || store.layers[idx].params.regionMode == .ellipse) {
                                            MarqueeOverlayView(
                                                isEllipse: store.layers[idx].params.regionMode == .ellipse,
                                                regionX: Binding(
                                                    get: { idx < store.layers.count ? store.layers[idx].params.regionX : 0.15 },
                                                    set: { if idx < store.layers.count { store.layers[idx].params.regionX = $0; store.scheduleRender() } }
                                                ),
                                                regionY: Binding(
                                                    get: { idx < store.layers.count ? store.layers[idx].params.regionY : 0.15 },
                                                    set: { if idx < store.layers.count { store.layers[idx].params.regionY = $0; store.scheduleRender() } }
                                                ),
                                                regionW: Binding(
                                                    get: { idx < store.layers.count ? store.layers[idx].params.regionW : 0.7 },
                                                    set: { if idx < store.layers.count { store.layers[idx].params.regionW = $0; store.scheduleRender() } }
                                                ),
                                                regionH: Binding(
                                                    get: { idx < store.layers.count ? store.layers[idx].params.regionH : 0.7 },
                                                    set: { if idx < store.layers.count { store.layers[idx].params.regionH = $0; store.scheduleRender() } }
                                                )
                                            )
                                        }
                                    }
                                    .frame(
                                        width: max(200, (geo.size.width - 48) * store.zoomScale),
                                        height: max(200, (geo.size.height - 70) * store.zoomScale)
                                    )
                                    .shadow(color: .black.opacity(0.65), radius: 22, y: 10)
                            }
                        }
                        .frame(
                            minWidth: geo.size.width,
                            minHeight: geo.size.height
                        )
                    }
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 40))
                        .foregroundStyle(.secondary)
                    Text("Drop any image here or add a Generator")
                        .foregroundStyle(.secondary)
                }
            }

            // Drop overlay highlight
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.cyan, style: StrokeStyle(lineWidth: 3, dash: [8]))
                    .background(Color.cyan.opacity(0.12))
                    .padding(16)
                    .overlay(
                        Text("Drop Image to Load")
                            .font(.title3.bold())
                            .foregroundStyle(.cyan)
                    )
            }

            // Bottom HUD bar
            VStack {
                if let toast = store.toastMessage {
                    Text(toast)
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.cyan.opacity(0.4), lineWidth: 1))
                        .padding(.top, 12)
                        .transition(.opacity)
                }
                Spacer()
                HStack(spacing: 12) {
                    if store.isRendering {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Text(String(format: "%.1f ms", store.renderTimeMs))
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.cyan)
                    Text("•")
                        .foregroundStyle(.secondary)
                    Text(store.renderedDimensions)
                        .font(.system(.caption, design: .monospaced))
                    Text("•")
                        .foregroundStyle(.secondary)
                    Text(store.fullResPreview ? "Full Res" : "Fast Preview")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Divider().frame(height: 12)

                    Button { store.zoomScale = max(0.5, store.zoomScale - 0.25) } label: {
                        Image(systemName: "minus.magnifyingglass")
                    }.buttonStyle(.borderless)

                    Button("\(Int(store.zoomScale * 100))%") {
                        store.zoomScale = 1.0
                    }
                    .buttonStyle(.borderless)
                    .font(.system(.caption, design: .monospaced))

                    Button { store.zoomScale = min(4.0, store.zoomScale + 0.25) } label: {
                        Image(systemName: "plus.magnifyingglass")
                    }.buttonStyle(.borderless)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1))
                .padding(.bottom, 12)
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url {
                    Task { @MainActor in
                        store.loadImage(from: url, isSecondary: false)
                    }
                }
            }
            return true
        }
    }

    // MARK: - Repo Input Gallery Popover
    private var inputGalleryPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Repo input/ Images (\(store.repoInputFiles.count))")
                    .font(.headline)
                Spacer()
                Picker("", selection: $galleryTargetSecondary) {
                    Text("Load as A").tag(false)
                    Text("Load as B").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(width: 170)
            }

            if store.repoInputFiles.isEmpty {
                Text("No image files found in input/.")
                    .foregroundStyle(.secondary)
                    .padding()
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(store.repoInputFiles, id: \.self) { fileURL in
                            Button {
                                store.loadImage(from: fileURL, isSecondary: galleryTargetSecondary)
                                showGalleryPopover = false
                            } label: {
                                HStack {
                                    Image(systemName: "photo")
                                        .foregroundStyle(.cyan)
                                    Text(fileURL.lastPathComponent)
                                        .font(.system(.caption, design: .monospaced))
                                    Spacer()
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(Color.white.opacity(0.04))
                                .clipShape(RoundedRectangle(cornerRadius: 5))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(height: 300)
            }
        }
        .padding(14)
        .frame(width: 340)
    }
}

private struct SplitCompareView: View {
    let original: CGImage
    let processed: CGImage
    @Binding var split: Double

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Image(decorative: processed, scale: 1.0)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: geo.size.width, height: geo.size.height)

                Image(decorative: original, scale: 1.0)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .mask(
                        HStack(spacing: 0) {
                            Rectangle().frame(width: geo.size.width * split)
                            Spacer(minLength: 0)
                        }
                    )

                // Divider handle
                Rectangle()
                    .fill(Color.cyan)
                    .frame(width: 2)
                    .position(x: geo.size.width * split, y: geo.size.height / 2)

                Circle()
                    .fill(Color.cyan)
                    .frame(width: 24, height: 24)
                    .overlay(
                        Image(systemName: "arrow.left.and.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.black)
                    )
                    .position(x: geo.size.width * split, y: geo.size.height / 2)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { val in
                                split = min(0.98, max(0.02, val.location.x / max(1, geo.size.width)))
                            }
                    )
            }
        }
    }
}

private struct MarqueeOverlayView: View {
    let isEllipse: Bool
    @Binding var regionX: Double
    @Binding var regionY: Double
    @Binding var regionW: Double
    @Binding var regionH: Double

    @State private var dragStart: CGPoint?

    var body: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let h = max(1, geo.size.height)
            let rectX = regionX * w
            let rectY = regionY * h
            let rectW = regionW * w
            let rectH = regionH * h

            ZStack(alignment: .topLeading) {
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 2)
                            .onChanged { value in
                                let start = dragStart ?? value.startLocation
                                dragStart = start
                                let x0 = min(max(0, start.x), max(0, value.location.x)) / w
                                let y0 = min(max(0, start.y), max(0, value.location.y)) / h
                                let x1 = min(w, max(start.x, value.location.x)) / w
                                let y1 = min(h, max(start.y, value.location.y)) / h
                                regionX = min(0.92, max(0.0, x0))
                                regionY = min(0.92, max(0.0, y0))
                                regionW = min(1.0 - regionX, max(0.05, x1 - x0))
                                regionH = min(1.0 - regionY, max(0.05, y1 - y0))
                            }
                            .onEnded { _ in
                                dragStart = nil
                            }
                    )

                Group {
                    if isEllipse {
                        Ellipse()
                            .stroke(Color.cyan.opacity(0.9), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                    } else {
                        Rectangle()
                            .stroke(Color.cyan.opacity(0.9), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                    }
                }
                .frame(width: rectW, height: rectH)
                .offset(x: rectX, y: rectY)
                .allowsHitTesting(false)
            }
        }
    }
}
