import Foundation

/// Ways to rewrite copied text on its way back out.
nonisolated enum ClipboardTransform: CaseIterable, Equatable {
    case uppercase, lowercase, trim, formatJSON, decodeBase64, decodeURL

    var title: String {
        switch self {
        case .uppercase: "UPPERCASE"
        case .lowercase: "lowercase"
        case .trim: "Trim Whitespace"
        case .formatJSON: "Format JSON"
        case .decodeBase64: "Decode Base64"
        case .decodeURL: "Decode URL"
        }
    }

    var symbol: String {
        switch self {
        case .uppercase: "characters.uppercase"
        case .lowercase: "characters.lowercase"
        case .trim: "scissors"
        case .formatJSON: "curlybraces"
        case .decodeBase64: "lock.open"
        case .decodeURL: "link"
        }
    }

    /// `nil` if it doesn't fit the text or would leave it as it is.
    func apply(to text: String) -> String? {
        let result: String? = switch self {
        case .uppercase: text.uppercased()
        case .lowercase: text.lowercased()
        case .trim: text.trimmingCharacters(in: .whitespacesAndNewlines)
        case .formatJSON: Self.formattedJSON(text)
        case .decodeBase64: Self.base64Decoded(text)
        case .decodeURL: text.removingPercentEncoding
        }
        guard let result, !result.isEmpty, !result.utf8.elementsEqual(text.utf8) else { return nil }
        return result
    }

    /// Only the spacing changes. Decoding and encoding again would reorder keys and rewrite numbers.
    private static func formattedJSON(_ text: String) -> String? {
        guard (try? JSONSerialization.jsonObject(with: Data(text.utf8))) != nil else { return nil }
        var output = String.UnicodeScalarView()
        var depth = 0
        var inString = false
        var escaped = false
        var justOpened = false
        func newline() {
            output.append("\n")
            output.append(contentsOf: String(repeating: "  ", count: depth).unicodeScalars)
        }
        for character in text.unicodeScalars {
            if inString {
                output.append(character)
                if escaped {
                    escaped = false
                } else if character == "\\" {
                    escaped = true
                } else if character == "\"" {
                    inString = false
                }
                continue
            }
            if character.properties.isWhitespace { continue }
            let closes = character == "}" || character == "]"
            if closes {
                depth -= 1
                // Empty objects and arrays stay on one line.
                if !justOpened { newline() }
            } else if justOpened {
                newline()
            }
            justOpened = character == "{" || character == "["
            output.append(character)
            switch character {
            case "{", "[": depth += 1
            case ",": newline()
            case ":": output.append(" ")
            case "\"": inString = true
            default: break
            }
        }
        return String(output)
    }

    /// Takes both alphabets, with or without padding. Short strings and anything that doesn't
    /// decode to readable text are left alone, since ordinary words can pass for Base64.
    private static func base64Decoded(_ text: String) -> String? {
        var encoded = text.filter { !$0.isWhitespace }
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        guard encoded.count >= 8 else { return nil }
        encoded += String(repeating: "=", count: (4 - encoded.count % 4) % 4)
        guard let data = Data(base64Encoded: encoded),
              let decoded = String(data: data, encoding: .utf8),
              decoded.unicodeScalars.allSatisfy({ $0.properties.generalCategory != .control || $0.properties.isWhitespace })
        else { return nil }
        return decoded
    }
}
