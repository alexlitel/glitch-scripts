import SwiftUI

@main
struct GlitchLabApp: App {
    @StateObject private var store = GlitchStore()

    var body: some Scene {
        WindowGroup("GlitchLab") {
            ContentView(store: store)
                .frame(minWidth: 1080, minHeight: 680)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1360, height: 840)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open Image A…") {
                    store.openFilePanel(isSecondary: false)
                }
                .keyboardShortcut("o", modifiers: .command)

                Button("Open Image B…") {
                    store.openFilePanel(isSecondary: true)
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Divider()

                Button("Quick Save to output/") {
                    store.quickSaveToOutput()
                }
                .keyboardShortcut("s", modifiers: .command)

                Button("Export As…") {
                    store.exportWithSavePanel()
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])
            }

            CommandGroup(replacing: .pasteboard) {
                Button("Copy Output Image") {
                    store.copyResultToClipboard()
                }
                .keyboardShortcut("c", modifiers: .command)

                Button("Paste Source Image") {
                    store.pasteImageFromClipboard()
                }
                .keyboardShortcut("v", modifiers: .command)
            }

            CommandMenu("Glitch") {
                Button("Re-Roll All Seeds (Keep Params)") {
                    store.rerollAllSeeds()
                }
                .keyboardShortcut("r", modifiers: .command)

                Button("Randomize Params Only (Keep Seed)") {
                    store.randomizeSelectedParamsOnly()
                }
                .keyboardShortcut("r", modifiers: [.command, .option])

                Button("Randomize Params + Seed") {
                    store.randomizeSelectedLayer()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])

                Button("Surprise Me (Random Stack)") {
                    store.surpriseMe()
                }
                .keyboardShortcut("k", modifiers: .command)

                Divider()

                Button("Toggle Before / After Split") {
                    store.showCompareSplit.toggle()
                }
                .keyboardShortcut("\\", modifiers: .command)
            }
        }
    }
}
