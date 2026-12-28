import SwiftUI

/// The GUI scene. There is no `@main` here because `main.swift` decides between
/// the command-line interface and this app, then calls `CoverStudioApp.main()`.
struct CoverStudioApp: App {
    @State private var document = CoverStudioDocument()
    @State private var fileURL: URL?

    var body: some Scene {
        WindowGroup("Cover Studio") {
            ContentView(document: $document, currentFileURL: $fileURL)
                .frame(minWidth: 900, minHeight: 680)
        }
        .windowResizability(.contentSize)
        .commands { DocumentCommands() }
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
            Divider()
            Button("New from Template\u{2026}") {
                documentActions?.newFromTemplate()
            }
            .keyboardShortcut("n", modifiers: .command)
            .disabled(documentActions == nil)
        }
    }
}
