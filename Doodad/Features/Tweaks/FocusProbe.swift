import ApplicationServices

/// Whether an app's keyboard focus is somewhere text is being typed, such as a file's name while it's
/// being renamed. Keys like ⌫ and ⌘X mean something else there.
nonisolated enum FocusProbe {
    private static let textRoles: Set<String> = [
        kAXTextFieldRole as String, kAXTextAreaRole as String, kAXComboBoxRole as String,
    ]

    /// `true` when it can't tell, so an unexpected app never has its keys changed by mistake.
    static func isEditingText(processID: Int32) -> Bool {
        let app = AXUIElementCreateApplication(processID)
        // This runs inside the event tap, so a stuck app mustn't be allowed to hold up the keyboard.
        AXUIElementSetMessagingTimeout(app, 0.1)
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let focused, CFGetTypeID(focused) == AXUIElementGetTypeID()
        else { return true }
        var role: CFTypeRef?
        guard AXUIElementCopyAttributeValue(unsafeDowncast(focused, to: AXUIElement.self), kAXRoleAttribute as CFString, &role) == .success,
              let role = role as? String
        else { return true }
        return textRoles.contains(role)
    }
}
