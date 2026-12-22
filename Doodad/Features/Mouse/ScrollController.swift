/// Changes how the scroll wheel behaves while any option is on.
final class ScrollController {
    private let tap = ScrollTap()
    private var current = ScrollConfiguration.off

    func apply(_ configuration: ScrollConfiguration) {
        guard configuration != current else { return }
        current = configuration
        tap.configuration = configuration
        guard configuration.isActive else {
            tap.stop()
            return
        }
        // Left off if the tap couldn't start, so the next change tries again.
        if !tap.start() { current = .off }
    }
}
