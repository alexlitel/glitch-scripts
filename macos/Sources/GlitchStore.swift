import Foundation
import SwiftUI
import AppKit
import ImageIO
import UniformTypeIdentifiers

@MainActor
final class GlitchStore: ObservableObject {
    @Published var primaryURL: URL?
    @Published var primaryCGImage: CGImage?
    @Published var secondaryURL: URL?
    @Published var secondaryCGImage: CGImage?

    @Published var layers: [EffectLayer] = []
    @Published var selectedLayerID: UUID?

    @Published var renderedImage: CGImage?
    @Published var renderedDimensions: String = "—"
    @Published var renderTimeMs: Double = 0
    @Published var isRendering: Bool = false

    @Published var fullResPreview: Bool = false {
        didSet { scheduleRender() }
    }
    @Published var showCompareSplit: Bool = false
    @Published var comparePosition: Double = 0.5
    @Published var zoomScale: Double = 1.0
    @Published var toastMessage: String?

    @Published var repoInputFiles: [URL] = []

    private var primaryPreviewBuf: PixelBuffer?
    private var primaryFullBuf: PixelBuffer?
    private var secondaryPreviewBuf: PixelBuffer?
    private var secondaryFullBuf: PixelBuffer?
    private var renderTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?

    let workspaceRoot: URL

    init() {
        // Locate repo root whether launched from GlitchLab.app inside repo or from native/
        let bundleURL = Bundle.main.bundleURL
        let parentDir = bundleURL.deletingLastPathComponent()
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        if FileManager.default.fileExists(atPath: parentDir.appendingPathComponent("input").path) {
            self.workspaceRoot = parentDir
        } else if FileManager.default.fileExists(atPath: cwd.appendingPathComponent("input").path) {
            self.workspaceRoot = cwd
        } else {
            self.workspaceRoot = parentDir
        }

        discoverRepoInputs()

        // Load a default image if available in input/
        if let demo = repoInputFiles.first(where: { $0.lastPathComponent.lowercased() == "demo.jpg" }) ?? repoInputFiles.first {
            loadImage(from: demo, isSecondary: false, silent: true)
        }
        if let demo2 = repoInputFiles.first(where: { $0.lastPathComponent.lowercased() == "demo2.jpg" }) {
            loadImage(from: demo2, isSecondary: true, silent: true)
        }

        // Start with an iconic evolved effect ready to tweak immediately
        let initialLayer = EffectLayer(kind: .glitchShapes)
        self.layers = [initialLayer]
        self.selectedLayerID = initialLayer.id
        scheduleRender(immediate: true)
    }

    var selectedLayerIndex: Int? {
        guard let id = selectedLayerID else { return nil }
        return layers.firstIndex(where: { $0.id == id })
    }

    var selectedLayer: EffectLayer? {
        guard let idx = selectedLayerIndex else { return nil }
        return layers[idx]
    }

    func discoverRepoInputs() {
        let inputDir = workspaceRoot.appendingPathComponent("input")
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: inputDir,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            repoInputFiles = []
            return
        }
        let exts: Set<String> = ["jpg", "jpeg", "png", "heic", "webp", "tif", "tiff"]
        repoInputFiles = items
            .filter { exts.contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    func showToast(_ msg: String) {
        toastTask?.cancel()
        toastMessage = msg
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            if !Task.isCancelled {
                self.toastMessage = nil
            }
        }
    }

    func loadImage(from url: URL, isSecondary: Bool, silent: Bool = false) {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            if !silent { showToast("Could not decode image: \(url.lastPathComponent)") }
            return
        }
        applyLoadedImage(cg, url: url, isSecondary: isSecondary, silent: silent)
    }

    func applyLoadedImage(_ cg: CGImage, url: URL?, isSecondary: Bool, silent: Bool = false) {
        let preview = PixelBuffer.from(cgImage: cg, maxDimension: 960)
        let full = PixelBuffer.from(cgImage: cg, maxDimension: nil)
        if isSecondary {
            secondaryURL = url
            secondaryCGImage = cg
            secondaryPreviewBuf = preview
            secondaryFullBuf = full
            if !silent { showToast("Loaded Image B: \(url?.lastPathComponent ?? "Clipboard")") }
        } else {
            primaryURL = url
            primaryCGImage = cg
            primaryPreviewBuf = preview
            primaryFullBuf = full
            if !silent { showToast("Loaded \(url?.lastPathComponent ?? "Clipboard") (\(cg.width)×\(cg.height))") }
        }
        scheduleRender(immediate: true)
    }

    func clearImage(isSecondary: Bool) {
        if isSecondary {
            secondaryURL = nil; secondaryCGImage = nil; secondaryPreviewBuf = nil; secondaryFullBuf = nil
        } else {
            primaryURL = nil; primaryCGImage = nil; primaryPreviewBuf = nil; primaryFullBuf = nil
        }
        scheduleRender(immediate: true)
    }

    func swapPrimaryAndSecondary() {
        swap(&primaryURL, &secondaryURL)
        swap(&primaryCGImage, &secondaryCGImage)
        swap(&primaryPreviewBuf, &secondaryPreviewBuf)
        swap(&primaryFullBuf, &secondaryFullBuf)
        scheduleRender(immediate: true)
        showToast("Swapped Image A ↔ Image B")
    }

    func openFilePanel(isSecondary: Bool) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        let inputDir = workspaceRoot.appendingPathComponent("input")
        if FileManager.default.fileExists(atPath: inputDir.path) {
            panel.directoryURL = inputDir
        }
        if panel.runModal() == .OK, let url = panel.url {
            loadImage(from: url, isSecondary: isSecondary)
        }
    }

    func pasteImageFromClipboard() {
        let pb = NSPasteboard.general
        if let nsImg = NSImage(pasteboard: pb),
           let cg = nsImg.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            applyLoadedImage(cg, url: nil, isSecondary: false)
            return
        }
        if let urls = pb.readObjects(forClasses: [NSURL.self]) as? [URL], let first = urls.first {
            loadImage(from: first, isSecondary: false)
            return
        }
        showToast("No image found on clipboard")
    }

    func copyResultToClipboard() {
        guard let cg = renderFullResolutionSync() ?? renderedImage else { return }
        let nsImg = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([nsImg])
        showToast("Copied \(cg.width)×\(cg.height) image to clipboard")
    }

    // MARK: - Layer Management
    func addLayer(_ kind: EffectKind) {
        let layer = EffectLayer(kind: kind)
        layers.append(layer)
        selectedLayerID = layer.id
        scheduleRender(immediate: true)
    }

    func removeLayer(_ id: UUID) {
        layers.removeAll { $0.id == id }
        if selectedLayerID == id {
            selectedLayerID = layers.last?.id
        }
        scheduleRender(immediate: true)
    }

    func duplicateLayer(_ id: UUID) {
        guard let idx = layers.firstIndex(where: { $0.id == id }) else { return }
        var copy = layers[idx]
        copy.id = UUID()
        copy.seed = Int.random(in: 1...5_000_000)
        layers.insert(copy, at: idx + 1)
        selectedLayerID = copy.id
        scheduleRender(immediate: true)
    }

    func moveLayer(_ id: UUID, direction: Int) {
        guard let idx = layers.firstIndex(where: { $0.id == id }) else { return }
        let target = idx + direction
        guard target >= 0 && target < layers.count else { return }
        layers.swapAt(idx, target)
        scheduleRender(immediate: true)
    }

    func toggleLayer(_ id: UUID) {
        guard let idx = layers.firstIndex(where: { $0.id == id }) else { return }
        layers[idx].isEnabled.toggle()
        scheduleRender(immediate: true)
    }

    func applyPreset(_ preset: GlitchPreset) {
        layers = preset.makeLayers()
        selectedLayerID = layers.first?.id
        scheduleRender(immediate: true)
        showToast("Applied preset: \(preset.name)")
    }

    var canvasRefWidth: Int {
        primaryCGImage?.width ?? layers.first(where: { $0.kind.category == .generator })?.params.genWidth ?? 1200
    }

    var canvasRefHeight: Int {
        primaryCGImage?.height ?? layers.first(where: { $0.kind.category == .generator })?.params.genHeight ?? 1200
    }

    func rerollAllSeeds() {
        for i in layers.indices {
            layers[i].seed = Int.random(in: 1...5_000_000)
        }
        scheduleRender(immediate: true)
        showToast("Re-rolled all seeds (params kept)")
    }

    func randomizeAllParamsOnly() {
        for i in layers.indices {
            let kind = layers[i].kind
            let keptManual = layers[i].params.manualChannels
            layers[i].params.randomize(for: kind)
            if kind == .channelAlchemy {
                layers[i].params.manualChannels = keptManual
                layers[i].params.rollManualChannels(refWidth: canvasRefWidth, refHeight: canvasRefHeight)
            }
        }
        scheduleRender(immediate: true)
        showToast("Randomized params for all layers (seeds kept)")
    }

    func randomizeAllLayers() {
        for i in layers.indices {
            let kind = layers[i].kind
            let keptManual = layers[i].params.manualChannels
            layers[i].seed = Int.random(in: 1...5_000_000)
            layers[i].params.randomize(for: kind)
            if kind == .channelAlchemy {
                layers[i].params.manualChannels = keptManual
                layers[i].params.rollManualChannels(refWidth: canvasRefWidth, refHeight: canvasRefHeight)
            }
        }
        scheduleRender(immediate: true)
        showToast("Randomized all params + seeds")
    }

    func rerollSelectedSeed() {
        guard let idx = selectedLayerIndex else { return }
        layers[idx].seed = Int.random(in: 1...5_000_000)
        scheduleRender(immediate: true)
    }

    func randomizeSelectedParamsOnly() {
        guard let idx = selectedLayerIndex else { return }
        let kind = layers[idx].kind
        let keptManual = layers[idx].params.manualChannels
        layers[idx].params.randomize(for: kind)
        if kind == .channelAlchemy {
            layers[idx].params.manualChannels = keptManual
            layers[idx].params.rollManualChannels(refWidth: canvasRefWidth, refHeight: canvasRefHeight)
        }
        scheduleRender(immediate: true)
        showToast("Randomized params (seed #\(layers[idx].seed) kept)")
    }

    func randomizeSelectedLayer() {
        guard let idx = selectedLayerIndex else { return }
        let kind = layers[idx].kind
        let keptManual = layers[idx].params.manualChannels
        layers[idx].seed = Int.random(in: 1...5_000_000)
        layers[idx].params.randomize(for: kind)
        if kind == .channelAlchemy {
            layers[idx].params.manualChannels = keptManual
            layers[idx].params.rollManualChannels(refWidth: canvasRefWidth, refHeight: canvasRefHeight)
        }
        scheduleRender(immediate: true)
        showToast("Randomized params + seed (#\(layers[idx].seed))")
    }

    func rollManualChannelsForSelected() {
        guard let idx = selectedLayerIndex else { return }
        layers[idx].params.manualChannels = true
        layers[idx].params.rollManualChannels(refWidth: canvasRefWidth, refHeight: canvasRefHeight)
        scheduleRender(immediate: true)
        showToast("Rolled fresh per-channel pixel offsets into sliders")
    }

    func resetSelectedLayer() {
        guard let idx = selectedLayerIndex else { return }
        let kind = layers[idx].kind
        layers[idx].params = EffectParams.defaults(for: kind)
        layers[idx].opacity = 1.0
        layers[idx].blendMode = .normal
        scheduleRender(immediate: true)
    }

    func surpriseMe() {
        let count = Int.random(in: 2...3)
        let pool: [EffectKind] = primaryCGImage != nil
            ? [.channelAlchemy, .glitchShapes, .slitscanShapes, .randomLines, .pixelSort, .rgbSplit, .bitcrush, .waveShear, .blockScramble, .databend, .interlace]
            : EffectKind.allCases
        var newLayers: [EffectLayer] = []
        if primaryCGImage == nil {
            let genKind: EffectKind = Bool.random() ? .genImage : .chromaticStatic
            var genParams = EffectParams.defaults(for: genKind)
            genParams.randomize(for: genKind)
            newLayers.append(EffectLayer(kind: genKind, params: genParams))
        }
        for step in 0..<count {
            let kind = pool.randomElement() ?? .glitchShapes
            var params = EffectParams.defaults(for: kind)
            params.randomize(for: kind)
            let blend: BlendModeKind = step == 0 ? .normal : [.normal, .screen, .difference, .overlay, .lighten].randomElement()!
            let opacity = step == 0 ? 1.0 : Double.random(in: 0.55...1.0)
            newLayers.append(EffectLayer(kind: kind, opacity: opacity, blendMode: blend, params: params))
        }
        layers = newLayers
        selectedLayerID = layers.last?.id
        scheduleRender(immediate: true)
        showToast("Generated random \(layers.count)-layer glitch stack")
    }

    // MARK: - Rendering
    func scheduleRender(immediate: Bool = false) {
        renderTask?.cancel()
        let activeLayers = self.layers
        let useFull = self.fullResPreview
        let baseBuf = useFull ? self.primaryFullBuf : self.primaryPreviewBuf
        let secBuf = useFull ? self.secondaryFullBuf : self.secondaryPreviewBuf
        let defaultDim = useFull ? 1600 : 900
        let coordScale: Double
        if let base = baseBuf, let full = self.primaryFullBuf, full.width > 0 {
            coordScale = Double(base.width) / Double(full.width)
        } else {
            coordScale = 1.0
        }

        renderTask = Task {
            if !immediate {
                try? await Task.sleep(nanoseconds: 28_000_000)
                if Task.isCancelled { return }
            }
            self.isRendering = true

            let result: (CGImage?, Int, Int, Double) = await Task.detached(priority: .userInitiated) {
                let t0 = CFAbsoluteTimeGetCurrent()
                let outBuf = GlitchEngine.runPipeline(
                    initial: baseBuf,
                    secondary: secBuf,
                    layers: activeLayers,
                    defaultWidth: defaultDim,
                    defaultHeight: defaultDim,
                    coordScale: coordScale
                )
                let cg = outBuf.toCGImage()
                let elapsedMs = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0
                return (cg, outBuf.width, outBuf.height, elapsedMs)
            }.value

            if Task.isCancelled { return }
            self.renderedImage = result.0
            self.renderedDimensions = "\(result.1)×\(result.2)"
            self.renderTimeMs = result.3
            self.isRendering = false
        }
    }

    func renderFullResolutionSync() -> CGImage? {
        let genW = layers.first(where: { $0.kind.category == .generator })?.params.genWidth ?? 1600
        let genH = layers.first(where: { $0.kind.category == .generator })?.params.genHeight ?? 1600
        let outBuf = GlitchEngine.runPipeline(
            initial: primaryFullBuf,
            secondary: secondaryFullBuf,
            layers: layers,
            defaultWidth: genW,
            defaultHeight: genH
        )
        return outBuf.toCGImage()
    }

    // MARK: - Saving / Exporting
    func quickSaveToOutput() {
        guard let cg = renderFullResolutionSync() else {
            showToast("Nothing to save")
            return
        }
        let outDir = workspaceRoot.appendingPathComponent("output")
        try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        let slug = layers.filter(\.isEnabled).map(\.kind.rawValue).joined(separator: "_")
        let name = "glitchlab_\(slug.isEmpty ? "render" : slug)_\(Int(Date().timeIntervalSince1970)).jpg"
        let url = outDir.appendingPathComponent(name)
        if writeImage(cg, to: url, asPNG: false) {
            showToast("Saved \(cg.width)×\(cg.height) → output/\(name)")
        } else {
            showToast("Failed to save image")
        }
    }

    func exportWithSavePanel() {
        guard let cg = renderFullResolutionSync() else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.jpeg, .png]
        panel.canCreateDirectories = true
        let slug = layers.filter(\.isEnabled).map(\.kind.rawValue).joined(separator: "_")
        panel.nameFieldStringValue = "glitchlab_\(slug.isEmpty ? "render" : slug).png"
        if panel.runModal() == .OK, let url = panel.url {
            let isPNG = url.pathExtension.lowercased() == "png"
            if writeImage(cg, to: url, asPNG: isPNG) {
                showToast("Exported \(cg.width)×\(cg.height) → \(url.lastPathComponent)")
            } else {
                showToast("Export failed")
            }
        }
    }

    private func writeImage(_ cg: CGImage, to url: URL, asPNG: Bool) -> Bool {
        let uti = (asPNG ? UTType.png.identifier : UTType.jpeg.identifier) as CFString
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, uti, 1, nil) else { return false }
        let props: [CFString: Any] = asPNG ? [:] : [kCGImageDestinationLossyCompressionQuality: 0.95]
        CGImageDestinationAddImage(dest, cg, props as CFDictionary)
        return CGImageDestinationFinalize(dest)
    }

    var cliCommandPreview: String {
        let active = layers.filter(\.isEnabled)
        guard !active.isEmpty else { return "node src/app.js --list" }
        var cmd = "node src/app.js"
        if active.count == 1, let only = active.first {
            cmd += " --process=\(only.kind.rawValue)"
            if let primary = primaryURL {
                cmd += " --file=\(primary.lastPathComponent)"
            }
            if only.kind == .interlace, let sec = secondaryURL {
                cmd += " --fileTwo=\(sec.lastPathComponent)"
            }
            cmd += " " + only.params.cliFlags(for: only.kind, seed: only.seed)
        } else {
            let pipe = active.map(\.kind.rawValue).joined(separator: "|")
            cmd += " --pipeline=\"\(pipe)\""
            if let primary = primaryURL {
                cmd += " --file=\(primary.lastPathComponent)"
            }
            if active.contains(where: { $0.kind == .interlace }), let sec = secondaryURL {
                cmd += " --fileTwo=\(sec.lastPathComponent)"
            }
            if let first = active.first {
                cmd += " --seed=\(first.seed)"
            }
        }
        return cmd
    }
}
