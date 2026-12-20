import AppKit
import Carbon.HIToolbox

/// A key combination for a system-wide hotkey. `modifiers` uses Carbon's bit values.
nonisolated struct Shortcut: Codable, Equatable, Sendable {
    var keyCode: UInt32
    var modifiers: UInt32
    var keyLabel: String

    /// A shortcut that's been cleared. It's saved like any other, so the default doesn't come back.
    static let none = Shortcut(keyCode: 0, modifiers: 0, keyLabel: "")

    static func controlOptionCommand(keyCode: UInt32, label: String) -> Shortcut {
        Shortcut(keyCode: keyCode, modifiers: UInt32(controlKey | optionKey | cmdKey), keyLabel: label)
    }

    static func modifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var result = 0
        if flags.contains(.control) { result |= controlKey }
        if flags.contains(.option) { result |= optionKey }
        if flags.contains(.shift) { result |= shiftKey }
        if flags.contains(.command) { result |= cmdKey }
        return UInt32(result)
    }

    /// A hotkey without ⌃, ⌥ or ⌘ would swallow ordinary typing.
    var isValid: Bool { modifiers & UInt32(controlKey | optionKey | cmdKey) != 0 }

    var displayString: String {
        if self == .none { return "None" }
        var text = ""
        if modifiers & UInt32(controlKey) != 0 { text += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { text += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { text += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { text += "⌘" }
        return text + keyLabel
    }
}

/// One system-wide hotkey through Carbon, which needs no permission.
final class GlobalHotkey {
    var onPress: () -> Void = {}

    private let id: UInt32
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private static let signature: OSType = 0x444F_4F44 // "DOOD"

    init(id: UInt32) {
        self.id = id
    }

    /// Replaces the current hotkey. `nil`, or a cleared shortcut, releases it.
    func register(_ shortcut: Shortcut?) {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
        guard let shortcut, shortcut.isValid else { return }
        installHandler()
        let hotKeyID = EventHotKeyID(signature: Self.signature, id: id)
        RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, hotKeyID, GetApplicationEventTarget(), 0, &hotKey)
    }

    private func installHandler() {
        guard handler == nil else { return }
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(), hotKeyCallback, 1, &type,
            Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    fileprivate func pressed(_ pressedID: UInt32) -> Bool {
        guard pressedID == id else { return false }
        onPress()
        return true
    }
}

nonisolated private func hotKeyCallback(
    next: EventHandlerCallRef?, event: EventRef?, userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event, let userData else { return OSStatus(eventNotHandledErr) }
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
        MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
    guard status == noErr else { return status }
    let hotkey = Unmanaged<GlobalHotkey>.fromOpaque(userData).takeUnretainedValue()
    let pressedID = hotKeyID.id
    // Carbon delivers application events on the main thread.
    let handled = MainActor.assumeIsolated { hotkey.pressed(pressedID) }
    return handled ? noErr : OSStatus(eventNotHandledErr)
}
