import SwiftUI

/// One block of the help page.
///
/// The page is Markdown, and SwiftUI's `Text` renders an `AttributedString`'s block
/// structure flat — headings and bullets arrive as ordinary lines. Splitting the page
/// into blocks here lets each kind be drawn as its own view, while inline emphasis is
/// still parsed per block.
struct HelpBlock: Equatable {
    enum Kind: Equatable {
        case heading(Int)
        case paragraph
        case bullet
        case code
    }

    let kind: Kind
    let text: String
}

enum HelpDocument {
    static func parse(_ markdown: String) -> [HelpBlock] {
        var blocks: [HelpBlock] = []
        var paragraph: [String] = []
        var code: [String] = []
        var inCode = false

        func flushParagraph() {
            guard !paragraph.isEmpty else { return }
            blocks.append(HelpBlock(kind: .paragraph, text: paragraph.joined(separator: " ")))
            paragraph.removeAll()
        }

        for rawLine in markdown.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)

            if line.hasPrefix("```") {
                if inCode {
                    blocks.append(HelpBlock(kind: .code, text: code.joined(separator: "\n")))
                    code.removeAll()
                    inCode = false
                } else {
                    flushParagraph()
                    inCode = true
                }
                continue
            }
            if inCode {
                code.append(rawLine)
                continue
            }
            if line.isEmpty {
                flushParagraph()
                continue
            }
            if let heading = heading(in: line) {
                flushParagraph()
                blocks.append(HelpBlock(kind: .heading(heading.level), text: heading.text))
                continue
            }
            if line.hasPrefix("- ") || line.hasPrefix("* ") {
                flushParagraph()
                blocks.append(HelpBlock(kind: .bullet, text: String(line.dropFirst(2))))
                continue
            }
            paragraph.append(line)
        }

        if inCode, !code.isEmpty {
            blocks.append(HelpBlock(kind: .code, text: code.joined(separator: "\n")))
        }
        flushParagraph()
        return blocks
    }

    /// The bundled page. The file ships inside `CoverStudio_CoverStudio.bundle` because
    /// the target declares `Resources` as a copied resource.
    static func bundled() -> String? {
        let bundle = Bundle.module
        let url =
            bundle.url(forResource: "HELP", withExtension: "md", subdirectory: "Resources")
            ?? bundle.url(forResource: "HELP", withExtension: "md")
        guard let url else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    static func inline(_ text: String) -> AttributedString {
        (try? AttributedString(
            markdown: text,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
    }

    private static func heading(in line: String) -> (level: Int, text: String)? {
        var level = 0
        for character in line {
            if character == "#" { level += 1 } else { break }
        }
        guard level > 0, level <= 6 else { return nil }
        let text = line.dropFirst(level).trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        return (level, text)
    }
}

struct HelpView: View {
    var body: some View {
        ScrollView {
            HelpContent(blocks: HelpDocument.parse(HelpDocument.bundled() ?? ""))
        }
        .textSelection(.enabled)
    }
}

/// The page itself, without the scroll view — so it can be rendered on its own.
struct HelpContent: View {
    let blocks: [HelpBlock]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if blocks.isEmpty {
                Text(
                    "The help page could not be loaded. Run `CoverStudio help` in a terminal for the full command-line usage."
                )
                .foregroundColor(.secondary)
            } else {
                ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                    HelpBlockView(block: block)
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct HelpBlockView: View {
    let block: HelpBlock

    var body: some View {
        switch block.kind {
        case .heading(let level):
            Text(HelpDocument.inline(block.text))
                .font(level == 1 ? .title2 : level == 2 ? .title3 : .headline)
                .padding(.top, level == 1 ? 0 : 8)
        case .paragraph:
            Text(HelpDocument.inline(block.text))
                .fixedSize(horizontal: false, vertical: true)
        case .bullet:
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\u{2022}").foregroundColor(.secondary)
                Text(HelpDocument.inline(block.text))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, 6)
        case .code:
            Text(block.text)
                .font(.system(.body, design: .monospaced))
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.secondary.opacity(0.12))
                .cornerRadius(6)
        }
    }
}

/// The same usage text the CLI prints, so the window and the terminal cannot drift.
struct CLIUsageView: View {
    var body: some View {
        ScrollView {
            Text(CLI.usageText)
                .font(.system(.body, design: .monospaced))
                .textSelection(.enabled)
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
