import ApplicationServices
import Foundation
import Synchronization

/// Applies drags to the window under the pointer, off the main thread, so a slow app can't hold up
/// typing. Only the latest position is kept while the app is busy.
nonisolated final class PointerDragWorker: Sendable {
    private struct Job {
        var update: PointerDragState.Update
        var configuration: PointerDragConfiguration
    }

    /// The drag in progress. `window` is `nil` if there was nothing to take hold of.
    private struct Target {
        var session: Int
        var mode: DragMode
        /// One of Doodad's own windows, which may only be touched on the main thread.
        var isOwn = false
        var window: AXUIElement?
        var geometry: DragGeometry?
    }

    private let pending = Mutex<Job?>(nil)
    private let queue = DispatchQueue(label: "dev.zarabi.Doodad.pointer-drag", qos: .userInteractive)
    /// Only touched on `queue`.
    nonisolated(unsafe) private var target: Target?

    func submit(_ update: PointerDragState.Update, _ configuration: PointerDragConfiguration) {
        let isIdle = pending.withLock { job in
            defer { job = Job(update: update, configuration: configuration) }
            return job == nil
        }
        guard isIdle else { return }
        queue.async { [self] in
            let job = pending.withLock { job in
                defer { job = nil }
                return job
            }
            if let job { apply(job) }
        }
    }

    /// Forgets the drag, so that the next one starts afresh.
    func reset() {
        pending.withLock { $0 = nil }
        queue.async { [self] in target = nil }
    }

    private func apply(_ job: Job) {
        let update = job.update
        if target?.session != update.session || target?.mode != update.mode {
            let element = element(at: update.point)
            let isOwn = element.flatMap(pid) == ProcessInfo.processInfo.processIdentifier
            target = onMain(if: isOwn) { take(element, update, job.configuration, isOwn: isOwn) }
        }
        guard let target, let window = target.window, let geometry = target.geometry else { return }
        onMain(if: target.isOwn) { drag(window, geometry, update) }
    }

    /// Accessibility answers for Doodad's own windows on the calling thread, and AppKit needs that
    /// to be the main one. The main thread never waits for this queue, so this can't deadlock.
    private func onMain<T>(if needed: Bool, _ work: () -> T) -> T {
        needed ? DispatchQueue.main.sync(execute: work) : work()
    }

    private func drag(_ window: AXUIElement, _ geometry: DragGeometry, _ update: PointerDragState.Update) {
        switch update.mode {
        case .move:
            AXWindow.setPosition(geometry.moved(to: update.point), of: window)
        case .resize:
            let frame = geometry.resized(to: update.point)
            let movesOrigin = geometry.movesLeft || geometry.movesTop
            if movesOrigin { AXWindow.setPosition(frame.origin, of: window) }
            AXWindow.setSize(frame.size, of: window)
            if movesOrigin, let actual = AXWindow.frame(of: window) {
                AXWindow.setPosition(geometry.origin(for: actual.size), of: window)
            }
        }
    }

    private func take(
        _ element: AXUIElement?, _ update: PointerDragState.Update, _ configuration: PointerDragConfiguration, isOwn: Bool
    ) -> Target {
        var result = Target(session: update.session, mode: update.mode, isOwn: isOwn)
        guard let window = element.flatMap(window(of:)), !AXWindow.isFullScreen(window),
            update.mode == .move || AXWindow.isResizable(window),
            let frame = AXWindow.frame(of: window)
        else { return result }
        result.window = window
        result.geometry = DragGeometry(start: frame, grab: update.point, resizeMode: configuration.resizeMode)
        return result
    }

    private func element(at point: CGPoint) -> AXUIElement? {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, AXWindow.timeout)
        var found: AXUIElement?
        guard AXUIElementCopyElementAtPosition(system, Float(point.x), Float(point.y), &found) == .success else { return nil }
        return found
    }

    private func window(of element: AXUIElement) -> AXUIElement? {
        AXUIElementSetMessagingTimeout(element, AXWindow.timeout)
        if AXWindow.attribute(kAXRoleAttribute, of: element) as? String == kAXWindowRole { return element }
        return AXWindow.element(kAXWindowAttribute, of: element)
    }

    private func pid(of element: AXUIElement) -> pid_t? {
        var pid: pid_t = 0
        return AXUIElementGetPid(element, &pid) == .success ? pid : nil
    }
}
