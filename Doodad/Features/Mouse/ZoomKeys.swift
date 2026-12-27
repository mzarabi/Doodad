import CoreGraphics

/// The keys that type + and − on the current keyboard layout. Key codes are positions on the keyboard, not
/// characters, so the same code is − on a US keyboard and + on a Swedish one.
nonisolated struct ZoomKeys: Equatable, Sendable {
    var zoomIn: CGKeyCode
    var zoomOut: CGKeyCode

    /// The US positions, used when the layout can't be read.
    static let fallback = ZoomKeys(zoomIn: 24, zoomOut: 27)

    /// Finds the keys from what each key types without modifiers. Zoom in accepts + or =, since apps bind
    /// both. `nil` if the layout has no − or no + / =.
    static func find(typing character: (CGKeyCode) -> String?) -> ZoomKeys? {
        func key(for candidates: [String]) -> CGKeyCode? {
            for candidate in candidates {
                if let code = KeyboardLayout.typingKeys.first(where: { character($0) == candidate }) { return code }
            }
            return nil
        }
        guard let zoomIn = key(for: ["+", "="]), let zoomOut = key(for: ["-"]) else { return nil }
        return ZoomKeys(zoomIn: zoomIn, zoomOut: zoomOut)
    }

    /// For the keyboard layout in use right now.
    static func current() -> ZoomKeys {
        find(typing: KeyboardLayout.character(for:)) ?? fallback
    }
}
