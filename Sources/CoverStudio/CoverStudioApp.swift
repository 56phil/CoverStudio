import SwiftUI

/// The GUI scene. There is no `@main` here because `main.swift` decides between
/// the command-line interface and this app, then calls `CoverStudioApp.main()`.
struct CoverStudioApp: App {
    @State private var document = CoverStudioDocument()
    @State private var fileURL: URL?
    /// Backs the quit path: ⌘Q consults each window's unsaved-changes guard.
    @NSApplicationDelegateAdaptor(CoverStudioAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup("Cover Studio") {
            ContentView(document: $document, currentFileURL: $fileURL)
                .frame(minWidth: 900, minHeight: 680)
        }
        .windowResizability(.contentSize)
        .commands {
            DocumentCommands()
            HelpCommands()
        }

        Window("CoverStudio Help", id: "help") {
            HelpView()
                .frame(minWidth: 520, minHeight: 420)
        }
        .defaultSize(width: 760, height: 680)

        Window("Command-Line Usage", id: "cli-usage") {
            CLIUsageView()
                .frame(minWidth: 480, minHeight: 360)
        }
        .defaultSize(width: 720, height: 720)
    }
}

/// Help ▸ CoverStudio Help and Command-Line Usage.
///
/// The help page ships with the app, so it works offline; the usage window renders
/// `CLI.usageText`, the same string the terminal prints.
private struct HelpCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .help) {
            Button("CoverStudio Help") {
                openWindow(id: "help")
            }
            .keyboardShortcut("?", modifiers: .command)
            Button("Command-Line Usage") {
                openWindow(id: "cli-usage")
            }
        }
    }
}

/// File ▸ Open and New resolve the focused window's actions, so they go through the
/// same load/reset code as the window itself instead of swapping state behind its
/// back (which left the document dirty and the undo stack pointing at the old file).
private struct DocumentCommands: Commands {
    @FocusedValue(\.documentActions) private var documentActions

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("Open\u{2026}") {
                documentActions?.open()
            }
            .keyboardShortcut("o", modifiers: .command)
            .disabled(documentActions == nil)
            Menu("Open Recent") {
                if let actions = documentActions, !actions.recentFiles.isEmpty {
                    ForEach(actions.recentFiles, id: \.self) { path in
                        Button(displayName(for: path)) {
                            actions.openRecent(path)
                        }
                    }
                    Divider()
                    Button("Clear Menu") {
                        actions.clearRecent()
                    }
                } else {
                    Text("No Recent Covers")
                }
            }
            .disabled(documentActions == nil)
            Divider()
            Button("New from Template\u{2026}") {
                documentActions?.newFromTemplate()
            }
            .keyboardShortcut("n", modifiers: .command)
            .disabled(documentActions == nil)
        }
    }

    /// The book folder, which is what the reader recognises; the full path is in the
    /// document title.
    private func displayName(for path: String) -> String {
        ProjectManager.projectRoot(for: URL(fileURLWithPath: path)).lastPathComponent
    }
}
