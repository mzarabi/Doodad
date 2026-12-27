import Carbon
import CoreGraphics

/// What keys type on the keyboard layout in use. Key codes are positions on the keyboard, not
/// characters, so the same code is Q on a US keyboard and A on a French one.
nonisolated enum KeyboardLayout {
    /// What the key types with no modifiers held. `nil` if the layout can't be read.
    static func character(for code: CGKeyCode) -> String? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue()
        guard let bytes = CFDataGetBytePtr(data) else { return nil }
        let layout = UnsafeRawPointer(bytes).assumingMemoryBound(to: UCKeyboardLayout.self)
        var deadKeys: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        let status = UCKeyTranslate(
            layout, UInt16(code), UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()),
            OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeys, characters.count, &length, &characters)
        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: characters, count: length)
    }

    /// The main typing keys only, so the number pad is skipped.
    static let typingKeys: ClosedRange<CGKeyCode> = 0...50

    /// The key that types `text`, searching the main typing keys.
    static func keyCode(typing text: String) -> CGKeyCode? {
        typingKeys.first { character(for: $0) == text }
    }
}
