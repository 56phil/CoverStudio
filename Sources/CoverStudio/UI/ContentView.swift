import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The File-menu actions a window offers. The commands resolve these from the
/// focused window, so Open, Open Recent and New go through the same code as the
/// buttons inside the window: saved state, undo history, and the remembered cover
/// file all reset.
struct DocumentActions {
    let open: () -> Void
    let newFromTemplate: () -> Void
    let openRecent: (String) -> Void
    let clearRecent: () -> Void
    /// Newest first; the File menu renders one item per entry.
    let recentFiles: [String]
}

private struct DocumentActionsKey: FocusedValueKey {
    typealias Value = DocumentActions
}

extension FocusedValues {
    var documentActions: DocumentActions? {
        get { self[DocumentActionsKey.self] }
        set { self[DocumentActionsKey.self] = newValue }
    }
}

struct ContentView: View {
    @Binding var document: CoverStudioDocument
    @Binding var currentFileURL: URL?

    @State private var selectedTab: InspectorTab = .setup
    @AppStorage("showGuides") private var showGuides: Bool = true
    @State private var showExportOptions: Bool = false
    @AppStorage("exportPDF") private var exportPDF: Bool = true
    @AppStorage("exportPNG") private var exportPNG: Bool = false
    @AppStorage("exportJPG") private var exportJPG: Bool = true
    @AppStorage("exportKindle") private var exportKindle: Bool = true
    @AppStorage("exportBaseName") private var exportBaseName: String = "cover"
    @AppStorage("exportPrependBinding") private var exportPrependBinding: Bool = false
    /// Export folder for the running export. Always starts at the project's
    /// `cover` folder; a folder picked in the sheet applies to that export only.
    @State private var exportDirectoryPath: String = ""
    @AppStorage("projectRoot") private var savedProjectRoot: String = ""
    @AppStorage("coverFilePath") private var savedCoverFilePath: String = ""
    @AppStorage("selectedTab") private var savedSelectedTab: String = InspectorTab.setup.rawValue

    @Environment(\.undoManager) private var undoManager
    @StateObject private var undoCoordinator = UndoCoordinator()
    @State private var previewResetID = UUID()
    @State private var savedData: CoverData?
    /// True while an export runs in the background; the button is disabled meanwhile.
    @State private var isExporting = false
    /// Covers opened before this launch, newest first, for File ▸ Open Recent.
    @State private var recentPaths: [String] = []

    private var isDirty: Bool {
        guard let savedData else { return false }
        return savedData != document.data
    }

    /// Nil while the cover has no front image or no geometry to fit against.
    private var fittedImageRequest: FrontImageFitter.Request? {
        FrontImageFitter.Request(data: document.data, relativeTo: currentFileURL)
    }

    /// Project root derived from the opened file
    var projectRoot: String? {
        if let url = currentFileURL {
            return ProjectManager.projectRoot(for: url).path
        }
        return savedProjectRoot.isEmpty ? nil : savedProjectRoot
    }

    private var inspectorIdealWidth: CGFloat {
        max(380, visibleScreenWidth * 0.2)
    }

    private var inspectorMaxWidth: CGFloat {
        max(520, visibleScreenWidth * 0.2)
    }

    private var visibleScreenWidth: CGFloat {
        NSScreen.main?.visibleFrame.width ?? 2400
    }

    var body: some View {
        NavigationSplitView {
            // Left: Inspector sidebar
            InspectorView(
                data: Binding(
                    get: { document.data },
                    set: { newValue in
                        let oldValue = document.data
                        document.data = newValue
                        undoCoordinator.register(old: oldValue, new: newValue)
                    }
                ), selectedTab: $selectedTab, projectRoot: projectRoot, sourceURL: currentFileURL,
                onSelectProjectRoot: selectProjectRoot
            )
            .navigationSplitViewColumnWidth(
                min: 320, ideal: inspectorIdealWidth, max: inspectorMaxWidth)
        } detail: {
            // Right: Live preview — isolated so render-state changes don't re-render InspectorView
            PreviewDetailView(
                data: document.data,
                showGuides: $showGuides,
                sourceURL: currentFileURL,
                projectRoot: projectRoot,
                resetID: previewResetID,
                isExporting: isExporting,
                onLoad: loadDocument,
                onReload: reloadDocument,
                onSave: saveDocument,
                onExport: openExportOptions
            )
        }
        .onAppear {
            recentPaths = RecentCoverFiles.load()
            setupUndoCoordinator()
            if let tab = InspectorTab(rawValue: savedSelectedTab) {
                selectedTab = tab
            }
            if currentFileURL == nil {
                autoLoadSavedCover()
            }
        }
        .task(id: fittedImageRequest) {
            guard let request = fittedImageRequest else { return }
            // Coalesce a burst of edits, then write off the main thread: the copy is
            // an artifact for the Front tab, never something the user waits on.
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            await FittedImageWriter.shared.update(request)
        }
        .focusedSceneValue(
            \.documentActions,
            DocumentActions(
                open: loadDocument,
                newFromTemplate: newDocument,
                openRecent: openRecent,
                clearRecent: clearRecent,
                recentFiles: recentPaths
            )
        )
        .onChange(of: selectedTab) { _, tab in
            savedSelectedTab = tab.rawValue
        }
        .onChange(of: isDirty) { _, dirty in
            NSApp.keyWindow?.isDocumentEdited = dirty
        }
        .onChange(of: currentFileURL) { _, url in
            if let url {
                persistCurrentCoverFile(url)
            }
        }
        .sheet(isPresented: $showExportOptions) {
            ExportOptionsSheet(
                exportPDF: $exportPDF,
                exportPNG: $exportPNG,
                exportJPG: $exportJPG,
                exportKindle: $exportKindle,
                baseName: $exportBaseName,
                prependBinding: $exportPrependBinding,
                bindingPrefix: document.data.bindingType.rawValue,
                directoryPath: $exportDirectoryPath,
                onExport: exportSelectedFormats,
                onCancel: { showExportOptions = false }
            )
        }
        .background(
            KeyboardHandler(
                showGuides: $showGuides,
                selectedTab: $selectedTab,
                saveAction: { saveDocument() },
                exportAction: { openExportOptions() }
            )
        )
        .background(WindowCloseGuard(shouldClose: confirmClose))
    }

    /// Asked by the window's close button and by Quit. Saving can be cancelled — a
    /// save panel, or a failed write — in which case the close is refused too.
    private func confirmClose() -> Bool {
        commitPendingFieldEdits()
        guard isDirty else { return true }
        let alert = NSAlert()
        alert.messageText = "Save changes before closing?"
        alert.informativeText = "This cover has edits that are not on disk."
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Don't Save")
        alert.addButton(withTitle: "Cancel")
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            return saveCommittedDocument()
        case .alertSecondButtonReturn:
            return true
        default:
            return false
        }
    }

    private func saveDocument() {
        commitPendingFieldEdits()
        DispatchQueue.main.async {
            saveCommittedDocument()
        }
    }

    private func commitPendingFieldEdits() {
        // An edit already reached the model on every keystroke; record its burst as one
        // undo step and drop focus so the field does not swallow the next command.
        undoCoordinator.flushPendingEdit()
        NSApp.keyWindow?.makeFirstResponder(nil)
    }

    private func loadDocument() {
        commitPendingFieldEdits()
        let panel = NSOpenPanel()
        panel.allowedContentTypes = ProjectManager.coverContentTypes
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if let url = currentFileURL {
            panel.directoryURL = url.deletingLastPathComponent()
        } else if !savedProjectRoot.isEmpty {
            panel.directoryURL = URL(fileURLWithPath: savedProjectRoot).appendingPathComponent(
                "cover", isDirectory: true)
        }

        if panel.runModal() == .OK, let url = panel.url {
            do {
                try loadCoverFile(url)
            } catch {
                let alert = NSAlert()
                alert.messageText = "Could not load file"
                alert.informativeText = error.localizedDescription
                alert.runModal()
            }
        }
    }

    private func reloadDocument() {
        commitPendingFieldEdits()
        let reloadURL: URL?
        if let url = currentFileURL {
            reloadURL = url
        } else if !savedCoverFilePath.isEmpty {
            reloadURL = URL(fileURLWithPath: savedCoverFilePath)
        } else {
            reloadURL = nil
        }

        guard let url = reloadURL else {
            autoLoadSavedCover()
            return
        }

        if undoManager?.canUndo == true {
            let alert = NSAlert()
            alert.messageText = "Reload from disk?"
            alert.informativeText = "Any unsaved changes will be lost."
            alert.addButton(withTitle: "Reload")
            alert.addButton(withTitle: "Cancel")
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }

        do {
            try loadCoverFile(url)
        } catch {
            let alert = NSAlert()
            alert.messageText = "Could not reload file"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    /// Saves the document. Returns false when the save was cancelled or failed, which
    /// is what lets the close guard keep the window open.
    @discardableResult
    private func saveCommittedDocument() -> Bool {
        let targetURL: URL
        if let url = currentFileURL {
            targetURL = url
        } else if let root = projectRoot {
            // Derive cover/ folder from project root
            targetURL = ProjectManager.defaultCoverFile(in: URL(fileURLWithPath: root))
        } else {
            // No file open and no project root — prompt for a save location.
            let panel = NSSavePanel()
            panel.allowedContentTypes = ProjectManager.coverContentTypes
            panel.nameFieldStringValue = "cover.md"
            guard panel.runModal() == .OK, let url = panel.url else { return false }
            targetURL = url
        }

        do {
            try ProjectManager.save(document.data, to: targetURL)
            currentFileURL = targetURL
            persistCurrentCoverFile(targetURL)
            savedData = document.data
            NSApp.keyWindow?.isDocumentEdited = false
            return true
        } catch {
            showAlert(title: "Could not save file", message: error.localizedDescription)
            return false
        }
    }

    private func selectProjectRoot() {
        commitPendingFieldEdits()
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = "Select your book project folder"
        panel.prompt = "Select"
        if panel.runModal() == .OK, let url = panel.url {
            savedProjectRoot = url.path
            savedCoverFilePath = ""
            currentFileURL = nil
            do {
                let coverURL = try ProjectManager.resolveCoverFile(in: url)
                try loadCoverFile(coverURL)
            } catch {
                let alert = NSAlert()
                alert.messageText = "Could not set up cover file"
                alert.informativeText = error.localizedDescription
                alert.runModal()
            }
        }
    }

    private func autoLoadSavedCover() {
        if !savedCoverFilePath.isEmpty {
            let url = URL(fileURLWithPath: savedCoverFilePath)
            if FileManager.default.fileExists(atPath: url.path) {
                do {
                    try loadCoverFile(url)
                    return
                } catch {
                    print("Saved cover load error: \(error)")
                }
            }
        }

        if !savedProjectRoot.isEmpty {
            autoLoadFromProject()
        }
    }

    /// Auto-load the cover file from the project root, when one exists.
    private func autoLoadFromProject() {
        guard let root = projectRoot else { return }
        let loadURL = ProjectManager.preferredCoverFile(in: URL(fileURLWithPath: root))

        if let url = loadURL {
            do {
                try loadCoverFile(url)
            } catch {
                print("Auto-load error: \(error)")
            }
        }
    }

    private func loadCoverFile(_ url: URL) throws {
        document.data = try ProjectManager.load(from: url)
        // A hardcover file without the printer's template still has estimates
        // worth showing: fill them so the preview and export can render.
        document.data.materializeHardcoverTemplate()
        currentFileURL = url
        previewResetID = UUID()
        undoCoordinator.removeAllActions()
        persistCurrentCoverFile(url)
        noteRecent(url)
        savedData = document.data
        NSApp.keyWindow?.isDocumentEdited = false
    }

    /// Remember a cover for File ▸ Open Recent, newest first.
    private func noteRecent(_ url: URL) {
        recentPaths = RecentCoverFiles.adding(url.path, to: recentPaths)
        RecentCoverFiles.save(recentPaths)
    }

    private func openRecent(_ path: String) {
        let url = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: url.path) else {
            recentPaths.removeAll { $0 == path }
            RecentCoverFiles.save(recentPaths)
            showAlert(
                title: "Cover not found",
                message: "\(path) no longer exists. It has been removed from Open Recent.")
            return
        }
        do {
            try loadCoverFile(url)
        } catch {
            showAlert(title: "Could not open cover", message: error.localizedDescription)
        }
    }

    private func clearRecent() {
        recentPaths = []
        RecentCoverFiles.save(recentPaths)
    }

    /// Start a fresh document. Mirrors `loadCoverFile`'s bookkeeping so a new file is
    /// not dirty, cannot undo into the previous document, and does not get reopened
    /// on the next launch.
    private func newDocument() {
        commitPendingFieldEdits()
        document.data = CoverData()
        currentFileURL = nil
        previewResetID = UUID()
        undoCoordinator.removeAllActions()
        savedData = document.data
        savedCoverFilePath = ""
        savedProjectRoot = ""
        NSApp.keyWindow?.isDocumentEdited = false
    }

    private func setupUndoCoordinator() {
        undoCoordinator.undoManager = undoManager
        let binding = $document
        undoCoordinator.apply = { data in
            binding.wrappedValue.data = data
        }
    }

    private func persistCurrentCoverFile(_ url: URL) {
        savedCoverFilePath = url.path
        savedProjectRoot = ProjectManager.projectRoot(for: url).path
    }

    private func openExportOptions() {
        commitPendingFieldEdits()
        exportDirectoryPath = defaultExportDirectory().path
        if exportBaseName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            exportBaseName = "cover"
        }
        showExportOptions = true
    }

    /// Exports land in the project's `cover` folder, created on demand. Falls back
    /// to the opened file's folder when there is no book root, then to home.
    private func defaultExportDirectory() -> URL {
        if let root = projectRoot,
            let coverDirectory = try? ProjectManager.exportDirectory(in: URL(fileURLWithPath: root))
        {
            return coverDirectory
        }
        if let currentFileURL {
            return currentFileURL.deletingLastPathComponent()
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }

    private func exportSelectedFormats() {
        commitPendingFieldEdits()
        guard !isExporting else { return }

        guard exportPDF || exportPNG || exportJPG || exportKindle else {
            showAlert(title: "Choose an export format", message: "Select at least one format.")
            return
        }

        let trimmedBaseName = exportBaseName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBaseName.isEmpty else {
            showAlert(
                title: "Missing filename", message: "Enter a base filename for the exported files.")
            return
        }

        let directory =
            exportDirectoryPath.isEmpty
            ? defaultExportDirectory()
            : URL(fileURLWithPath: exportDirectoryPath)

        let request = ExportRequest(
            data: document.data,
            sourceURL: currentFileURL,
            directory: directory,
            baseName: trimmedBaseName,
            prependBinding: exportPrependBinding,
            binding: document.data.bindingType,
            pdf: exportPDF,
            png: exportPNG,
            jpg: exportJPG,
            kindle: exportKindle
        )

        showExportOptions = false
        isExporting = true
        Task {
            // Rendering and writing the files is not window work; doing it here froze
            // the whole window for the length of the export.
            let result = await Task.detached(priority: .userInitiated) {
                Result { try request.run() }
            }.value
            isExporting = false
            switch result {
            case .success(let files):
                let names = files.map(\.lastPathComponent).joined(separator: "\n")
                showAlert(title: "Export complete", message: names)
            case .failure(let error):
                showAlert(title: "Could not export cover", message: error.localizedDescription)
            }
        }
    }

    private func showAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.runModal()
    }
}

// ── PreviewDetailView ────────────────────────────────────────────────────────
// Isolated child view that owns all render state so that completing a render
// does not re-run ContentView.body and does not disrupt focused TextFields in
// InspectorView.
private struct PreviewDetailView: View {
    let data: CoverData
    @Binding var showGuides: Bool
    let sourceURL: URL?
    let projectRoot: String?
    let resetID: UUID
    let isExporting: Bool
    var onLoad: () -> Void
    var onReload: () -> Void
    var onSave: () -> Void
    var onExport: () -> Void

    @State private var previewImage: CGImage?
    @State private var renderTask: Task<Void, Never>?
    @State private var coverWidthInches: Double = 9.25
    @State private var coverHeightInches: Double = 12.125
    @State private var errorMessage: String?
    @State private var validationIssues: [Validation.Issue] = []
    /// Blocks the last render had to cut, so the status line can say so.
    @State private var clippedBlocks: [String] = []

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Toggle("Guides", isOn: $showGuides)
                Spacer()
                Button("Load", systemImage: "folder") { onLoad() }
                Button("Reload", systemImage: "arrow.clockwise") { onReload() }
                Button("Save", systemImage: "square.and.arrow.down") { onSave() }
                Button("Export\u{2026}", systemImage: "square.and.arrow.up") { onExport() }
                    .disabled(isExporting)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color(white: 0.12))

            PreviewPane(
                image: previewImage, errorMessage: errorMessage,
                widthInches: coverWidthInches, heightInches: coverHeightInches
            )
            .id(resetID)
            StatusLine(
                data: data, projectRoot: projectRoot, validationIssues: validationIssues,
                clippedBlocks: clippedBlocks)
        }
        .onChange(of: data) { _, _ in scheduleRender() }
        // Reload bumps `resetID` even when cover.md is byte-identical, so regenerated
        // front art (make_art.py rewrites base.png) gets a fresh render; relying on
        // `data` alone left the old art on screen.
        .onChange(of: resetID) { _, _ in scheduleRender() }
        .onChange(of: showGuides) { _, _ in scheduleRender() }
        .onAppear { scheduleRender() }
    }

    private func scheduleRender() {
        renderTask?.cancel()
        renderTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await renderCover()
        }
    }

    private func renderCover() async {
        let capturedData = data
        let capturedSourceURL = sourceURL
        let guides = showGuides

        validationIssues = Validation.validate(capturedData, sourceURL: capturedSourceURL)
        do {
            let geometry = try computeGeometry(from: capturedData)
            let renderer = CoverRenderer(
                data: capturedData, geometry: geometry, sourceURL: capturedSourceURL)

            let image: CGImage? = await withCheckedContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    continuation.resume(returning: renderer.renderFullCover(includeGuides: guides))
                }
            }

            guard !Task.isCancelled else { return }
            previewImage = image
            coverWidthInches = geometry.totalWidthInches
            coverHeightInches = geometry.totalHeightInches
            clippedBlocks = renderer.diagnostics.clippedText.map(\.block)
            errorMessage = nil
        } catch {
            clippedBlocks = []
            errorMessage = error.localizedDescription
        }
    }
}

struct StatusLine: View {
    let data: CoverData
    let projectRoot: String?
    let validationIssues: [Validation.Issue]
    let clippedBlocks: [String]

    private var errorCount: Int { validationIssues.filter { $0.severity == .error }.count }
    private var warningCount: Int { validationIssues.filter { $0.severity == .warning }.count }

    var body: some View {
        HStack(spacing: 14) {
            Label(projectRoot ?? "No project loaded", systemImage: "folder")
                .lineLimit(1)
                .truncationMode(.middle)
                .help(projectRoot ?? "No project loaded")
                .layoutPriority(1)

            Divider().frame(height: 14)
            Text(data.bindingType.label)
            Text(data.trimSize.label)
            Text(data.uiUnits.label)

            if errorCount > 0 {
                Divider().frame(height: 14)
                Label(
                    "\(errorCount) error\(errorCount == 1 ? "" : "s")",
                    systemImage: "exclamationmark.circle.fill"
                )
                .foregroundColor(.red)
                .help(
                    validationIssues.filter { $0.severity == .error }
                        .map { "\($0.field): \($0.message)" }.joined(separator: "\n"))
            }
            if warningCount > 0 {
                Divider().frame(height: 14)
                Label(
                    "\(warningCount) warning\(warningCount == 1 ? "" : "s")",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .foregroundColor(.orange)
                .help(
                    validationIssues.filter { $0.severity == .warning }
                        .map { "\($0.field): \($0.message)" }.joined(separator: "\n"))
            }
            // Copy the renderer had to cut. The headless command prints the same, so
            // the window and a script agree about a cover that lost text.
            if !clippedBlocks.isEmpty {
                Divider().frame(height: 14)
                Label(
                    "\(clippedBlocks.count) clipped",
                    systemImage: "scissors"
                )
                .foregroundColor(.orange)
                .help(
                    "Copy that did not fit: \(clippedBlocks.joined(separator: ", ")). "
                        + "Shorten it, reduce its font size, or move it."
                )
            }
        }
        .font(.caption)
        .foregroundColor(.secondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(white: 0.09))
    }
}

// ── Keyboard Shortcuts ───────────────────────────────────────────

struct KeyboardHandler: NSViewRepresentable {
    @Binding var showGuides: Bool
    @Binding var selectedTab: InspectorTab
    var saveAction: () -> Void
    var exportAction: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        context.coordinator.view = view
        // Weak: AppKit keeps the monitor closure alive for the process, and a strong
        // capture kept the coordinator alive too, so `deinit` never removed it.
        context.coordinator.monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) {
            [weak coordinator = context.coordinator] event in
            guard let coordinator else { return event }
            return coordinator.handle(event)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.showGuides = { showGuides }
        context.coordinator.setGuides = { showGuides = $0 }
        context.coordinator.getTab = { selectedTab }
        context.coordinator.setTab = { selectedTab = $0 }
        context.coordinator.saveAction = saveAction
        context.coordinator.exportAction = exportAction
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.tearDown()
    }

    final class Coordinator {
        var monitor: Any?
        weak var view: NSView?
        var showGuides: () -> Bool = { false }
        var setGuides: (Bool) -> Void = { _ in }
        var getTab: () -> InspectorTab = { .setup }
        var setTab: (InspectorTab) -> Void = { _ in }
        var saveAction: () -> Void = {}
        var exportAction: () -> Void = {}

        /// Every window installs a monitor; only the one whose window received the key
        /// may act, or a shortcut is handled once per open window.
        func accepts(_ eventWindow: NSWindow?) -> Bool {
            guard let view, let eventWindow else { return false }
            return eventWindow === view.window
        }

        func handle(_ event: NSEvent) -> NSEvent? {
            guard accepts(event.window) else { return event }
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let key = event.charactersIgnoringModifiers
            let cmdOnly = flags == .command

            if cmdOnly && key == "g" {
                setGuides(!showGuides())
                return nil
            } else if cmdOnly && key == "s" {
                saveAction()
                return nil
            } else if cmdOnly && key == "e" {
                exportAction()
                return nil
            } else if cmdOnly && key == "[" {
                setTab(getTab().previous())
                return nil
            } else if cmdOnly && key == "]" {
                setTab(getTab().next())
                return nil
            } else if cmdOnly, let key, let digit = Int(key),
                digit >= 1 && digit <= InspectorTab.allCases.count
            {
                setTab(InspectorTab.allCases[digit - 1])
                return nil
            }
            return event
        }

        func tearDown() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }

        deinit {
            tearDown()
        }
    }
}

// ── Export Options ────────────────────────────────────────────────

struct ExportOptionsSheet: View {
    @Binding var exportPDF: Bool
    @Binding var exportPNG: Bool
    @Binding var exportJPG: Bool
    @Binding var exportKindle: Bool
    @Binding var baseName: String
    @Binding var prependBinding: Bool
    let bindingPrefix: String
    @Binding var directoryPath: String
    var onExport: () -> Void
    var onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Export Cover")
                .font(.headline)

            VStack(alignment: .leading, spacing: 8) {
                Toggle("PDF full cover", isOn: $exportPDF)
                Toggle("PNG full cover", isOn: $exportPNG)
                Toggle("JPG front cover", isOn: $exportJPG)
                Toggle("JPG Kindle cover (1600 × 2400)", isOn: $exportKindle)
            }

            HStack {
                Text("Name").frame(width: 64, alignment: .leading)
                TextField("cover", text: $baseName)
                    .textFieldStyle(.roundedBorder)
            }
            Toggle("Prepend \(bindingPrefix)- to filename", isOn: $prependBinding)

            HStack {
                Text("Folder").frame(width: 64, alignment: .leading)
                TextField("Output folder", text: $directoryPath)
                    .textFieldStyle(.roundedBorder)
                    .truncationMode(.middle)
                Button("Choose\u{2026}") {
                    chooseDirectory()
                }
            }

            Divider()

            HStack {
                Spacer()
                Button("Cancel", action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button("Export", action: onExport)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!exportPDF && !exportPNG && !exportJPG && !exportKindle)
            }
        }
        .padding(18)
        .frame(minWidth: 520)
    }

    private func chooseDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        if !directoryPath.isEmpty {
            panel.directoryURL = URL(fileURLWithPath: directoryPath)
        }
        if panel.runModal() == .OK, let url = panel.url {
            directoryPath = url.path
        }
    }
}

// ── Undo Coordinator ─────────────────────────────────────────────

/// Records one undo step per burst of edits.
///
/// Text fields write to the model on every keystroke so the preview stays live. If each
/// write registered its own undo step, ⌘Z would peel off one letter at a time. Instead
/// consecutive changes fold into one pending step, recorded once the burst goes quiet —
/// or immediately when a command (Save, Export, Reload, Close) asks for it.
///
/// The step is not registered while the burst is still open. UndoManager cannot hold a
/// group across events without breaking ⌘Z, so a timer closes the burst instead.
final class UndoCoordinator: NSObject, ObservableObject {
    weak var undoManager: UndoManager?
    var apply: ((CoverData) -> Void)?

    /// A pause longer than this ends the burst and records its undo step.
    static let coalescingWindow: TimeInterval = 0.75

    private var pendingStart: CoverData?
    private var pendingLatest: CoverData?
    private var flushWork: DispatchWorkItem?

    func register(old: CoverData, new: CoverData) {
        if pendingStart == nil {
            pendingStart = old
        }
        pendingLatest = new
        scheduleFlush()
    }

    /// Records the pending burst as one undo step. Safe to call when nothing is pending.
    func flushPendingEdit() {
        flushWork?.cancel()
        flushWork = nil
        guard let start = pendingStart, let latest = pendingLatest else { return }
        pendingStart = nil
        pendingLatest = nil
        guard start != latest else { return }
        registerStep(old: start, new: latest)
    }

    /// One undo action. Redo is registered in the same event, so it is available at once.
    private func registerStep(old: CoverData, new: CoverData) {
        undoManager?.registerUndo(withTarget: self) { coordinator in
            coordinator.apply?(old)
            coordinator.registerStep(old: new, new: old)
        }
        undoManager?.setActionName("Cover Edit")
    }

    private func scheduleFlush() {
        flushWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.flushPendingEdit() }
        flushWork = work
        DispatchQueue.main.asyncAfter(
            deadline: .now() + Self.coalescingWindow, execute: work)
    }

    /// Drops a pending burst — the document it belonged to is being replaced.
    func removeAllActions() {
        flushWork?.cancel()
        flushWork = nil
        pendingStart = nil
        pendingLatest = nil
        undoManager?.removeAllActions()
    }
}
