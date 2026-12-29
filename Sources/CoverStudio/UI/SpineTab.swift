import AppKit
import SwiftUI

struct SpineTab: View {
    @Binding var data: CoverData

    private var isAutoSpineColor: Binding<Bool> {
        Binding(
            get: {
                let v = data.spineColor.trimmingCharacters(in: .whitespaces)
                return v.isEmpty || v.lowercased() == "auto"
            },
            set: { auto in
                data.spineColor = auto ? "auto" : "#122b22"
            }
        )
    }

    var body: some View {
        Form {
            Section("Spine Content") {
                Toggle("Show spine text", isOn: $data.spineText)
                Toggle("Auto color", isOn: isAutoSpineColor)
                if !isAutoSpineColor.wrappedValue {
                    HexColorRow(label: "Color", hex: $data.spineColor)
                }
                TextField("Text offset (in)", value: $data.spineTextOffsetInches, format: .number)
                TextField(
                    "Color extension (in)", value: $data.spineColorExtensionInches, format: .number)
                TextField(
                    "Color extension (% of cover width)", value: $data.spineColorExtensionPercent,
                    format: .number
                )
                .help("Scales the band with the trim. Percent wins over inches when above zero.")
            }
            if data.spineText {
                Section("Spine Title") {
                    TextField(
                        "Title X offset", value: $data.spineTitleOffsetXInches, format: .number)
                    TextField(
                        "Title Y offset", value: $data.spineTitleOffsetYInches, format: .number)
                    ElementStyleRows(
                        resolvedFont: data.resolvedSpineTitleFont(), role: .bold,
                        resolvedColor: data.resolvedSpineTitleColor(),
                        font: $data.spineTitleFont, color: $data.spineTitleColor)
                }
                Section("Spine Author") {
                    TextField(
                        "Author X offset", value: $data.spineAuthorOffsetXInches, format: .number)
                    TextField(
                        "Author Y offset", value: $data.spineAuthorOffsetYInches, format: .number)
                    ElementStyleRows(
                        resolvedFont: data.resolvedSpineAuthorFont(), role: .body,
                        resolvedColor: data.resolvedSpineAuthorColor(),
                        font: $data.spineAuthorFont, color: $data.spineAuthorColor)
                }
            }
        }
    }
}
