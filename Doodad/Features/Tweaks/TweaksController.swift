/// Runs the keyboard tweaks that are switched on.
final class TweaksController {
    private let tap = TweaksTap()
    private let hint = QuitHint()
    private var current: Set<Tweak> = []

    init() {
        tap.onAskToQuit = { [hint] appName in hint.show(appName: appName) }
    }

    func apply(_ enabled: Set<Tweak>) {
        guard enabled != current else { return }
        current = enabled
        tap.enabled = enabled
        guard !enabled.isEmpty else {
            stop()
            return
        }
        // Left off if the tap couldn't start, so the next change tries again.
        if !tap.start() { current = [] }
    }

    func stop() {
        tap.stop()
        hint.dismiss()
    }
}
