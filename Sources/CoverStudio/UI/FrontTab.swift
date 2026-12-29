import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct FrontTab: View {
    @Binding var data: CoverData
    let sourceURL: URL?
    @State private var isDropTargeted: Bool = false
    @State private var thumbnail: NSImage?

    var body: some View {
        Form {
            Section("Title & Author Scale") {
                VStack(spacing: 2) {
                    HStack {
                        Slider(
                            value: Binding(
                                get: { data.resolvedTitleScale() },
                                set: { newValue in
                                    setActiveTitleScale(newValue)
                                    setActiveAuthorScale(newValue)
                                }
                            ), in: 0.25...2.0, step: 0.05)
                        Text(String(format: "%.2f×", data.resolvedTitleScale()))
                            .font(.caption.monospacedDigit())
                            .frame(width: 46)
                    }
                    Text(
                        "Sets title and author scale together. Use the individual controls below to adjust separately."
                    )
                    .font(.caption2)
                    .foregroundColor(.secondary)
                }
            }
            Section("Background Image") {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        TextField("Image path (optional)", text: $data.frontCoverImage)
                            .truncationMode(.middle)
                        Button("Choose\u{2026}") { chooseImage() }
                            .buttonStyle(.borderless).controlSize(.small)
                    }
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                            .foregroundColor(
                                isDropTargeted ? .accentColor : .secondary.opacity(0.4)
                            )
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(
                                        isDropTargeted
                                            ? Color.accentColor.opacity(0.08) : Color.clear))
                        if let ns = thumbnail {
                            Image(nsImage: ns).resizable().aspectRatio(contentMode: .fit).frame(
                                height: 80
                            ).cornerRadius(6)
                        } else if data.frontCoverImage.isEmpty {
                            VStack(spacing: 6) {
                                Image(systemName: "photo.on.rectangle").font(.system(size: 24))
                                    .foregroundColor(.secondary.opacity(isDropTargeted ? 0.8 : 0.4))
                                Text("Drop image here").font(.caption).foregroundColor(.secondary)
                            }
                        } else {
                            VStack(spacing: 6) {
                                Image(systemName: "exclamationmark.triangle").font(
                                    .system(size: 24)
                                )
                                .foregroundColor(.orange.opacity(0.8))
                                Text("Image not found").font(.caption).foregroundColor(.secondary)
                            }
                        }
                    }
                    .frame(height: 90)
                    .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) {
                        handleDrop(providers: $0)
                    }
                }
                Toggle("Center image", isOn: $data.frontCoverImageCentered)
                Picker("Fit", selection: $data.frontImageFit) {
                    ForEach(FrontImageFit.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                if data.frontImageFit == .fit {
                    TextField(
                        "Fit inset",
                        value: $data.frontImageFitInsetInches,
                        format: .number
                    )
                    Text(
                        "Fit frames the art to the visible front cover area (what KDP shows). Inset shrinks that frame on all sides; negative values let the art bleed past it."
                    )
                    .font(.caption2)
                    .foregroundColor(.secondary)
                } else {
                    Text(
                        "Auto: cover (scale + crop) when the art aspect is close to the panel, stretch otherwise. Cover/Stretch: a fitted copy is written next to your image when needed."
                    )
                    .font(.caption2)
                    .foregroundColor(.secondary)
                }
                OffsetRow("Offset", ox: activeImageOffsetX, oy: activeImageOffsetY)
                fittedCopyStatus
            }

            Section("Text") {
                Toggle("Draw front text", isOn: $data.frontText)
            }

            Section("Title") {
                TextField(text: $data.title, prompt: Text("Book Title")) { Text("Title") }
                CenterAxisRow(
                    subject: "Title", centerX: activeTitleCenterX, centerY: activeTitleCenterY)
                ScaleRow("Scale", scale: activeTitleScale)
                OffsetRow("Offset", ox: activeTitleOffsetX, oy: activeTitleOffsetY)
                ElementStyleRows(
                    resolvedFont: data.resolvedFrontTitleFont(), role: .title,
                    resolvedColor: data.resolvedFrontTitleColor(),
                    font: $data.frontTitleFont, color: $data.frontTitleColor)
            }

            Section("Subtitle") {
                TextField(text: $data.subtitle, prompt: Text("Subtitle (optional)")) {
                    Text("Subtitle")
                }
                CenterAxisRow(
                    subject: "Subtitle", centerX: activeSubtitleCenterX,
                    centerY: activeSubtitleCenterY)
                HStack {
                    Text("Size").frame(width: 50, alignment: .leading)
                    Slider(value: activeSubtitleScale, in: 0.25...3.0, step: 0.05)
                        .accessibilityLabel("Subtitle scale")
                    TextField("Scale", value: activeSubtitleScale, format: .number)
                        .frame(width: 56)
                        .accessibilityLabel("Subtitle scale value")
                    Text("x")
                        .foregroundColor(.secondary)
                }
                OffsetRow("Offset", ox: activeSubtitleOffsetX, oy: activeSubtitleOffsetY)
                ElementStyleRows(
                    resolvedFont: data.resolvedFrontSubtitleFont(), role: .body,
                    resolvedColor: data.resolvedFrontSubtitleColor(),
                    font: $data.frontSubtitleFont, color: $data.frontSubtitleColor)
            }

            Section("Author") {
                TextField(text: $data.authorName, prompt: Text("Author Name")) { Text("Author") }
                CenterAxisRow(
                    subject: "Author", centerX: activeAuthorCenterX, centerY: activeAuthorCenterY)
                ScaleRow("Scale", scale: activeAuthorScale)
                OffsetRow("Offset", ox: activeAuthorOffsetX, oy: activeAuthorOffsetY)
                ElementStyleRows(
                    resolvedFont: data.resolvedFrontAuthorFont(), role: .bold,
                    resolvedColor: data.resolvedFrontAuthorColor(),
                    font: $data.frontAuthorFont, color: $data.frontAuthorColor)
            }

        }
        .task(id: thumbnailKey) {
            // Decoded once per image, small, off the main thread: the old path
            // re-read the full-size art on every body evaluation.
            thumbnail = nil
            guard let key = thumbnailKey else { return }
            let image = await Task.detached(priority: .utility) {
                ImageThumbnail.load(atPath: key.path, maxPixelSize: 320)
            }.value
            guard !Task.isCancelled else { return }
            thumbnail = image
        }
    }

    /// The resolved art path and its modification date, so replacing the file in
    /// place refreshes the preview without re-reading it on every keystroke.
    private struct ThumbnailKey: Equatable {
        let path: String
        let modified: Date?
    }

    private var thumbnailKey: ThumbnailKey? {
        guard !data.frontCoverImage.isEmpty else { return nil }
        let resolved = ProjectManager.resolveImagePath(data.frontCoverImage, relativeTo: sourceURL)
        let modified =
            (try? FileManager.default.attributesOfItem(atPath: resolved))?[.modificationDate]
            as? Date
        return ThumbnailKey(path: resolved, modified: modified)
    }

    // ── Routed bindings ────────────────────────────────────────────────
    // The model stores front-cover geometry per binding. These map the active binding
    // onto one control in one place, instead of seventeen hand-written copies that a
    // new binding type would silently desynchronise.

    private func routed(
        _ paperback: WritableKeyPath<CoverData, Double>,
        _ hardcover: WritableKeyPath<CoverData, Double>
    ) -> Binding<Double> {
        Binding(
            get: { data[keyPath: data.bindingType == .hc ? hardcover : paperback] },
            set: { data[keyPath: data.bindingType == .hc ? hardcover : paperback] = $0 }
        )
    }

    private func routed(
        _ paperback: WritableKeyPath<CoverData, Bool>,
        _ hardcover: WritableKeyPath<CoverData, Bool>
    ) -> Binding<Bool> {
        Binding(
            get: { data[keyPath: data.bindingType == .hc ? hardcover : paperback] },
            set: { data[keyPath: data.bindingType == .hc ? hardcover : paperback] = $0 }
        )
    }

    private var activeImageOffsetX: Binding<Double> {
        routed(\.frontCoverImageOffsetXInches, \.hcFrontImageOffsetXInches)
    }

    private var activeImageOffsetY: Binding<Double> {
        routed(\.frontCoverImageOffsetYInches, \.hcFrontImageOffsetYInches)
    }

    private var activeTitleOffsetX: Binding<Double> {
        routed(\.frontTitleOffsetXInches, \.hcFrontTitleOffsetXInches)
    }

    private var activeTitleOffsetY: Binding<Double> {
        routed(\.frontTitleOffsetYInches, \.hcFrontTitleOffsetYInches)
    }

    private var activeTitleCenterX: Binding<Bool> {
        routed(\.frontTitleCenterX, \.hcFrontTitleCenterX)
    }

    private var activeTitleCenterY: Binding<Bool> {
        routed(\.frontTitleCenterY, \.hcFrontTitleCenterY)
    }

    private var activeSubtitleOffsetX: Binding<Double> {
        routed(\.frontSubtitleOffsetXInches, \.hcFrontSubtitleOffsetXInches)
    }

    private var activeSubtitleOffsetY: Binding<Double> {
        routed(\.frontSubtitleOffsetYInches, \.hcFrontSubtitleOffsetYInches)
    }

    private var activeSubtitleCenterX: Binding<Bool> {
        routed(\.frontSubtitleCenterX, \.hcFrontSubtitleCenterX)
    }

    private var activeSubtitleCenterY: Binding<Bool> {
        routed(\.frontSubtitleCenterY, \.hcFrontSubtitleCenterY)
    }

    private var activeSubtitleScale: Binding<Double> {
        let base = routed(\.frontSubtitleScale, \.hcFrontSubtitleScale)
        return Binding(get: { base.wrappedValue }, set: { base.wrappedValue = max($0, 0.1) })
    }

    private var activeAuthorCenterX: Binding<Bool> {
        routed(\.frontAuthorCenterX, \.hcFrontAuthorCenterX)
    }

    private var activeAuthorCenterY: Binding<Bool> {
        routed(\.frontAuthorCenterY, \.hcFrontAuthorCenterY)
    }

    private var activeAuthorOffsetX: Binding<Double> {
        routed(\.frontAuthorOffsetXInches, \.hcFrontAuthorOffsetXInches)
    }

    private var activeAuthorOffsetY: Binding<Double> {
        routed(\.frontAuthorOffsetYInches, \.hcFrontAuthorOffsetYInches)
    }

    private var activeTitleScale: Binding<Double> {
        let base = routed(\.frontTitleScale, \.hcFrontTitleScale)
        return Binding(get: { base.wrappedValue }, set: { base.wrappedValue = max($0, 0.1) })
    }

    private var activeAuthorScale: Binding<Double> {
        let base = routed(\.frontAuthorScale, \.hcFrontAuthorScale)
        return Binding(get: { base.wrappedValue }, set: { base.wrappedValue = max($0, 0.1) })
    }

    private func setActiveTitleScale(_ value: Double) {
        let path: WritableKeyPath<CoverData, Double> =
            data.bindingType == .hc ? \.hcFrontTitleScale : \.frontTitleScale
        data[keyPath: path] = value
    }

    private func setActiveAuthorScale(_ value: Double) {
        let path: WritableKeyPath<CoverData, Double> =
            data.bindingType == .hc ? \.hcFrontAuthorScale : \.frontAuthorScale
        data[keyPath: path] = value
    }

    /// Status row: shows when a fitted copy exists for the current image.
    private var fittedCopyStatus: some View {
        Group {
            if let path = FrontImageFitter.relativeFittedPath(
                for: data.frontCoverImage, relativeTo: sourceURL)
            {
                Label(path, systemImage: "checkmark.seal")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(path)
            }
        }
    }

    private func chooseImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .tiff, .bmp, .heic]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            data.frontCoverImage = ProjectManager.makeRelativePath(url, relativeTo: sourceURL)
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard let p = providers.first else { return false }
        p.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            if let d = item as? Data, let url = URL(dataRepresentation: d, relativeTo: nil) {
                let exts = ["png", "jpg", "jpeg", "tiff", "tif", "bmp", "heic", "heif"]
                if exts.contains(url.pathExtension.lowercased()) {
                    DispatchQueue.main.async {
                        self.data.frontCoverImage = ProjectManager.makeRelativePath(
                            url, relativeTo: self.sourceURL)
                    }
                }
            }
        }
        return true
    }
}

struct ScaleRow: View {
    let label: String
    @Binding var scale: Double

    init(_ label: String, scale: Binding<Double>) {
        self.label = label
        self._scale = scale
    }

    var body: some View {
        HStack {
            Text(label).frame(width: 50, alignment: .leading)
            Slider(value: $scale, in: 0.25...2.0, step: 0.05)
                .accessibilityLabel("\(label) scale")
            TextField("×", value: $scale, format: .number)
                .frame(width: 56)
                .accessibilityLabel("\(label) scale value")
            Text("×").foregroundColor(.secondary)
        }
    }
}

struct CenterAxisRow: View {
    var subject: String = "Text"
    @Binding var centerX: Bool
    @Binding var centerY: Bool

    var body: some View {
        HStack {
            Text("Center").frame(width: 50, alignment: .leading)
            Toggle("X", isOn: $centerX)
                .accessibilityLabel("\(subject) centered horizontally")
            Toggle("Y", isOn: $centerY)
                .accessibilityLabel("\(subject) centered vertically")
        }
    }
}

/// Reusable offset row: label + X + Y text fields
struct OffsetRow: View {
    let label: String
    @Binding var ox: Double
    @Binding var oy: Double

    init(_ label: String, ox: Binding<Double>, oy: Binding<Double>) {
        self.label = label
        self._ox = ox
        self._oy = oy
    }

    var body: some View {
        HStack {
            Text(label).frame(width: 50, alignment: .leading)
            TextField("X (in)", value: $ox, format: .number)
                .frame(width: 100)
                .accessibilityLabel("\(label) horizontal offset")
            TextField("Y (in)", value: $oy, format: .number)
                .frame(width: 100)
                .accessibilityLabel("\(label) vertical offset")
        }
    }
}
