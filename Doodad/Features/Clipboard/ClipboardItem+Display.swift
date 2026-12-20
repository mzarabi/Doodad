import SwiftUI

extension ClipboardItem {
    /// One line for the list.
    var title: String {
        switch kind {
        case .files:
            filePaths.map { URL(filePath: $0).lastPathComponent }.joined(separator: ", ")
        case .image:
            // The address a web image came with is for searching, not for the title.
            searchText.components(separatedBy: " http").first ?? searchText
        case .text, .richText, .link, .color:
            searchText.prefix(200).trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "\n", with: " ")
        }
    }

    /// The address of a link, which can be opened in the browser.
    var url: URL? {
        kind == .link ? URL(string: searchText.trimmingCharacters(in: .whitespacesAndNewlines)) : nil
    }

    /// Whether a remembered file has since been moved or deleted.
    var isMissing: Bool {
        filePaths.contains { !FileManager.default.fileExists(atPath: $0) }
    }

    var symbol: String {
        switch kind {
        case .text: "doc.text"
        case .richText: "doc.richtext"
        case .link: "link"
        case .image: "photo"
        case .color: "paintpalette"
        case .files: "doc"
        }
    }

    var typeName: String {
        switch kind {
        case .text: "Text"
        case .richText: "Formatted text"
        case .link: "Link"
        case .image: "Image"
        case .color: "Color"
        case .files: filePaths.count == 1 ? "File" : "Files"
        }
    }
}

extension PickedColor {
    var swiftUI: Color {
        Color(.sRGB, red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255)
    }
}
