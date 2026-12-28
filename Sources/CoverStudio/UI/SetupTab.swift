import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SetupTab: View {
 @Binding var data: CoverData
 let projectRoot: String?
 let onSelectProjectRoot: () -> Void

 private var bindingType: Binding<BindingType> {
  // Switching to hardcover has to fill the template the renderer needs, from the
  // same estimates the template fields show, in the same undo step as the switch.
  // The binding also decides which papers exist (no groundwood hardcover).
  Binding(
   get: { data.bindingType },
   set: { newValue in
    var updated = data
    updated.bindingType = newValue
    updated.materializeHardcoverTemplate()
    updated.clampPaperTypeToAvailable()
    data = updated
   })
 }

 private var interiorType: Binding<InteriorType> {
  // Colour interiors print on white only. Leaving Cream selected gave the
  // renderer a paper it has no spine width for, and the cover refused to draw.
  Binding(
   get: { data.interiorType },
   set: { newValue in
    var updated = data
    updated.interiorType = newValue
    updated.clampPaperTypeToAvailable()
    data = updated
   })
 }

 private var platformPreset: Binding<Bool> {
  // The toggle moves trim_size, not just whether the picker is on screen: turning it
  // off used to hide every trim control while the preset stayed in effect.
  Binding(
   get: { data.trimSize != .custom },
   set: { enabled in
    var updated = data
    updated.setUsesPresetTrim(enabled)
    data = updated
   })
 }

 private var activePageCount: Binding<Int> {
  Binding(
   get: { data.resolvedPageCount() },
   set: { value in
    let pageCount = max(value, 0)
    if data.bindingType == .hc {
     data.hcPageCount = pageCount
    } else {
     data.pbPageCount = pageCount
    }
    data.pageCount = pageCount
   }
  )
 }

 private func readPageCountFromPDF() {
  let panel = NSOpenPanel()
  panel.allowedContentTypes = [.pdf]
  panel.canChooseFiles = true
  panel.canChooseDirectories = false
  panel.allowsMultipleSelection = false
  panel.prompt = "Use Page Count"
  guard panel.runModal() == .OK, let url = panel.url else { return }
  do {
   var updated = data
   updated.applyPageCount(try PDFPageCount.count(atPath: url.path))
   data = updated
  } catch {
   let alert = NSAlert()
   alert.messageText = "Could not read the PDF"
   alert.informativeText = error.localizedDescription
   alert.runModal()
  }
 }

 private func recomputeTemplate() {
  let alert = NSAlert()
  alert.messageText = "Replace the hardcover template?"
  alert.informativeText =
   "All seven values become KDP estimates for \(data.resolvedPageCount()) pages. Values from your printer's calculator will be overwritten."
  alert.addButton(withTitle: "Replace")
  alert.addButton(withTitle: "Cancel")
  guard alert.runModal() == .alertFirstButtonReturn else { return }
  var updated = data
  updated.recomputeHardcoverTemplate()
  data = updated
 }

 var body: some View {
  Form {
   // ── Project Root ──
   Section {
    HStack {
     Image(systemName: "folder").foregroundColor(.secondary)
     if let root = projectRoot {
      Text(root).font(.caption).foregroundColor(.secondary)
       .lineLimit(1).truncationMode(.middle)
     } else {
      Text("No project selected").font(.caption).foregroundColor(.orange)
     }
     Spacer()
     Button("Choose\u{2026}") { onSelectProjectRoot() }
      .buttonStyle(.borderless).controlSize(.small)
    }
   } header: {
    Text("Project Root")
   }

   // ── Binding ──
   Section("Binding") {
    Picker("Type", selection: bindingType) {
     ForEach(BindingType.allCases, id: \.self) { Text($0.label).tag($0) }
    }
    Picker("Interior", selection: interiorType) {
     ForEach(InteriorType.allCases, id: \.self) { Text($0.label).tag($0) }
    }
    Picker("Paper", selection: $data.paperType) {
     ForEach(data.availablePaperTypes, id: \.self) {
      Text($0.label).tag($0)
     }
    }
   }

   // ── Trim ──
   Section("Trim") {
    Toggle("Use Preset", isOn: platformPreset)
    if data.trimSize != .custom {
     Picker("Size", selection: $data.trimSize) {
      let presets =
       data.bindingType == .pb
       ? TrimPreset.paperbackPresets()
       : TrimPreset.hardcoverPresets()
      ForEach(presets, id: \.self) { preset in Text(preset.label).tag(preset) }
     }
     .onChange(of: data.trimSize) { previous, newValue in
      data.frontCoverImageCentered = true
      // Picking Custom keeps the size the picker was showing.
      if newValue == .custom, previous != .custom {
       data.customTrimWidthInches = previous.dimensions.width
       data.customTrimHeightInches = previous.dimensions.height
      }
     }
    }
    if data.trimSize == .custom {
     HStack {
      TextField("Width", value: $data.customTrimWidthInches, format: .number)
      TextField("Height", value: $data.customTrimHeightInches, format: .number)
     }
     TextField("Spine", value: $data.customSpineWidthInches, format: .number)
     TextField("Bleed", value: $data.customBleedInches, format: .number)
     TextField("Safe margin", value: $data.customSafeMarginInches, format: .number)
    }
   }

   // ── Page ──
   Section("Page") {
    TextField("\(data.bindingType.label) page count", value: activePageCount, format: .number)
    Button("Read Page Count from PDF\u{2026}") { readPageCountFromPDF() }
     .buttonStyle(.borderless).controlSize(.small)
     .help("Count the pages of the typeset interior and use that number for the spine.")
    Picker("Direction", selection: $data.readingDirection) {
     ForEach(ReadingDirection.allCases, id: \.self) { Text($0.label).tag($0) }
    }
    Picker("Units", selection: $data.uiUnits) {
     ForEach(Units.allCases, id: \.self) { Text($0.label).tag($0) }
    }
    TextField("Guide X shift", value: $data.guideXOffsetInches, format: .number)
   }

   Section("Layout") {
    Button("Reset Default Locations", systemImage: "arrow.counterclockwise") {
     data.applyDefaultLocations()
    }
   }

   // ── Hardcover Template — always at the bottom ──
   if data.bindingType == .hc {
    Section {
     Text(
      "Exact values from your printer's template calculator. Defaults shown are KDP estimates — verify with the calculator before submitting."
     )
     .font(.caption).foregroundColor(.secondary)
     Link(
      "Open KDP cover calculator ↗",
      destination: URL(string: "https://kdp.amazon.com/en_US/cover-calculator")!
     )
     .font(.caption)
     Button("Recompute from Page Count") { recomputeTemplate() }
      .help(
       "Replace all seven values with KDP's estimates for the current trim, paper and page count."
      )

     TemplateField(
      "Full cover width",
      value: Binding(
       get: {
        data.templateFullCoverWidth
         ?? data.hardcoverDefaults.fullWidth(
          for: data.resolvedPageCount(), interior: data.interiorType, paper: data.paperType)
       },
       set: { data.templateFullCoverWidth = $0 }))

     TemplateField(
      "Full cover height",
      value: Binding(
       get: { data.templateFullCoverHeight ?? data.hardcoverDefaults.fullHeight },
       set: { data.templateFullCoverHeight = $0 }))

     TemplateField(
      "Front cover width",
      value: Binding(
       get: { data.templateFrontCoverWidth ?? data.hardcoverDefaults.frontWidth },
       set: { data.templateFrontCoverWidth = $0 }))

     TemplateField(
      "Front cover height",
      value: Binding(
       get: { data.templateFrontCoverHeight ?? data.hardcoverDefaults.frontHeight },
       set: { data.templateFrontCoverHeight = $0 }))

     TemplateField(
      "Spine width",
      value: Binding(
       get: {
        data.templateSpineWidth
         ?? data.hardcoverDefaults.spineWidth(
          for: data.resolvedPageCount(), interior: data.interiorType, paper: data.paperType)
       },
       set: { data.templateSpineWidth = $0 }))

     TemplateField(
      "Hinge width",
      value: Binding(
       get: { data.templateHingeWidth ?? data.hardcoverDefaults.hingeWidth },
       set: { data.templateHingeWidth = $0 }))

     TemplateField(
      "Wrap width",
      value: Binding(
       get: { data.templateWrapWidth ?? data.hardcoverDefaults.wrapWidth },
       set: { data.templateWrapWidth = $0 }))
    } header: {
     Label("Hardcover Template", systemImage: "ruler")
    }
   }
  }
 }
}

private struct TemplateField: View {
 let label: String
 @Binding var value: Double

 init(_ label: String, value: Binding<Double>) {
  self.label = label
  self._value = value
 }

 var body: some View {
  HStack {
   Text(label).frame(width: 130, alignment: .leading)
   TextField("", value: $value, format: .number.precision(.fractionLength(3)))
    .multilineTextAlignment(.trailing)
  }
 }
}
