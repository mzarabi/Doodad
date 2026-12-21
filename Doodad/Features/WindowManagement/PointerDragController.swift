/// Moves and resizes windows while the chosen modifiers are held.
final class PointerDragController {
    private let tap = PointerTap()
    private let worker = PointerDragWorker()
    private var configuration: PointerDragConfiguration?

    /// `nil` turns it off.
    func apply(_ configuration: PointerDragConfiguration?) {
        guard configuration != self.configuration else { return }
        self.configuration = configuration
        tap.stop()
        worker.reset()
        guard let configuration else { return }
        tap.onUpdate = { [worker] in worker.submit($0, configuration) }
        // Left unset if the tap couldn't start, so the next change tries again.
        if !tap.start(configuration) { self.configuration = nil }
    }
}
