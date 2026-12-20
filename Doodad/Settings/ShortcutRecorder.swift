import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Click-to-record field for a global shortcut, with a reset button.
struct ShortcutRecorder: View {
    let preferences: Preferences
    @Binding var shortcut: Shortcut
    let defaultValue: Shortcut
    /// The other shortcuts, which this one must not duplicate.
    let others: [Shortcut]

    @State private var recording = false
    @State private var message: String?
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 10) {
            if let message {
                Text(message).font(.callout).foregroundStyle(.red)
            }
            Button(action: toggle) {
                Text(recording ? "Press shortcut…" : shortcut.displayString)
                    .font(.system(.body, design: .rounded, weight: .medium))
                    .frame(minWidth: 96)
            }
            .buttonStyle(.bordered)
            .tint(recording ? .accentColor : nil)

            Button {
                stop()
                shortcut = defaultValue
            } label: {
                Image(systemName: "arrow.counterclockwise")
            }
            .buttonStyle(.borderless)
            .help("Reset to \(defaultValue.displayString)")
            .disabled(shortcut == defaultValue)
        }
        .onDisappear(perform: stop)
    }

    private func toggle() {
        if recording { stop() } else { start() }
    }

    private func start() {
        message = nil
        recording = true
        preferences.isRecordingShortcut = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handle(event)
            return nil
        }
    }

    private func stop() {
        guard recording else { return }
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = false
        preferences.isRecordingShortcut = false
    }

    private func handle(_ event: NSEvent) {
        if Int(event.keyCode) == kVK_Escape {
            stop()
            return
        }
        let candidate = Shortcut(
            keyCode: UInt32(event.keyCode),
            modifiers: Shortcut.modifiers(from: event.modifierFlags),
            keyLabel: Self.label(for: event)
        )
        guard candidate.isValid else {
            message = "Hold ⌘, ⌥ or ⌃ too"
            return
        }
        guard !others.contains(where: { $0.keyCode == candidate.keyCode && $0.modifiers == candidate.modifiers }) else {
            message = "Already used by another shortcut"
            return
        }
        shortcut = candidate
        message = nil
        stop()
    }

    private static func label(for event: NSEvent) -> String {
        switch Int(event.keyCode) {
        case kVK_Tab: return "⇥"
        case kVK_Space: return "Space"
        case kVK_Return, kVK_ANSI_KeypadEnter: return "↩"
        case kVK_Delete: return "⌫"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_DownArrow: return "↓"
        case kVK_UpArrow: return "↑"
        default:
            let text = (event.charactersIgnoringModifiers ?? "").uppercased()
            let printable = text.unicodeScalars.allSatisfy { !CharacterSet.controlCharacters.contains($0) }
            return text.isEmpty || !printable ? "Key \(event.keyCode)" : text
        }
    }
}
