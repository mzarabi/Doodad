import Carbon
import CoreGraphics

/// The keys that type + and − on the current keyboard layout. Key codes are positions on the keyboard, not
/// characters, so the same code is − on a US keyboard and + on a Swedish one.
nonisolated struct ZoomKeys: Equatable, Sendable {
    var zoomIn: CGKeyCode
    var zoomOut: CGKeyCode

    /// The US positions, used when the layout can't be read.
    static let fallback = ZoomKeys(zoomIn: 24, zoomOut: 27)

    /// The main typing keys only, so the number pad is skipped.
    private static let typingKeys: ClosedRange<CGKeyCode> = 0...50

    /// Finds the keys from what each key types without modifiers. Zoom in accepts + or =, since apps bind
    /// both. `nil` if the layout has no − or no + / =.
    static func find(typing character: (CGKeyCode) -> String?) -> ZoomKeys? {
        func key(for candidates: [String]) -> CGKeyCode? {
            for candidate in candidates {
                if let code = typingKeys.first(where: { character($0) == candidate }) { return code }
            }
            return nil
        }
        guard let zoomIn = key(for: ["+", "="]), let zoomOut = key(for: ["-"]) else { return nil }
        return ZoomKeys(zoomIn: zoomIn, zoomOut: zoomOut)
    }

    /// For the keyboard layout in use right now.
    static func current() -> ZoomKeys {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return fallback }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue()
        guard let bytes = CFDataGetBytePtr(data) else { return fallback }
        let layout = UnsafeRawPointer(bytes).assumingMemoryBound(to: UCKeyboardLayout.self)
        let keyboardType = UInt32(LMGetKbdType())
        return find { code in
            var deadKeys: UInt32 = 0
            var length = 0
            var characters = [UniChar](repeating: 0, count: 4)
            let status = UCKeyTranslate(
                layout, UInt16(code), UInt16(kUCKeyActionDown), 0, keyboardType,
                OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeys, characters.count, &length, &characters)
            guard status == noErr, length > 0 else { return nil }
            return String(utf16CodeUnits: characters, count: length)
        } ?? fallback
    }
}
