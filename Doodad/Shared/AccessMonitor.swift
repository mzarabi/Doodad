import AppKit
import ApplicationServices
import Observation

/// Whether Doodad has Accessibility, kept current so features start and stop with it.
@Observable
final class AccessMonitor {
    private(set) var isTrusted = AXIsProcessTrusted()
    @ObservationIgnored private var poll: Task<Void, Never>?

    func start() {
        poll?.cancel()
        poll = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                self.refresh()
                try? await Task.sleep(for: .seconds(self.isTrusted ? 5 : 2))
            }
        }
    }

    func refresh() {
        let trusted = AXIsProcessTrusted()
        if trusted != isTrusted { isTrusted = trusted }
    }

    /// Shows the system prompt (macOS only does so the first time) and opens the settings pane.
    func requestAccess() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
