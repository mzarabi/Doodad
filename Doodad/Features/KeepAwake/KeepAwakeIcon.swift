import AppKit
import Observation

/// The menu bar icon: a glowing amber mug replaces the Doodad icon while Keep Awake is on,
/// and the coffee drains as a timed run goes by. A menu bar label can't animate its views,
/// so each frame is its own image.
@Observable
final class KeepAwakeIcon {
    private(set) var image = KeepAwakeIcon.draw(isOn: false)

    @ObservationIgnored private var animation: Task<Void, Never>?

    /// `length` and `endsAt` are `nil` for a run with no end.
    func update(isOn: Bool, length: TimeInterval?, endsAt: Date?, swapsIcon: Bool) {
        animation?.cancel()

        let showsMug = isOn && swapsIcon
        let remaining = {
            guard showsMug, let length, let endsAt else { return 1.0 }
            return Self.remaining(until: endsAt, of: length, at: .now)
        }
        image = Self.draw(isOn: showsMug, remaining: remaining())
        guard showsMug, let length else { return }
        animation = Task { [weak self] in
            // The coffee is about 16 pixels tall on a Retina bar, so one redraw per pixel of drain is enough.
            let step = max(length / 16, 1)
            while remaining() > 0 {
                try? await Task.sleep(for: .seconds(step))
                if Task.isCancelled { return }
                self?.image = Self.draw(isOn: true, remaining: remaining())
            }
        }
    }

    nonisolated static func remaining(until end: Date, of length: TimeInterval, at now: Date) -> Double {
        guard length > 0 else { return 0 }
        return min(max(end.timeIntervalSince(now) / length, 0), 1)
    }

    /// `remaining` is the share of the coffee still in the mug.
    static func draw(isOn: Bool, remaining: Double = 1) -> NSImage {
        guard isOn else {
            let plain = NSImage(resource: .menuBarIcon)
            plain.isTemplate = true
            return plain
        }
        // Drawn on the same 18pt square as the Doodad icon, top-left origin, so it lines up with it.
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSGraphicsContext.saveGraphicsState()
            // Scale about the art's own centre so the mug fills the square like its neighbours.
            let fit = NSAffineTransform()
            fit.translateX(by: 9, yBy: 9)
            fit.scale(by: 1.2)
            fit.translateX(by: -artCenter.x, yBy: -artCenter.y)
            fit.concat()
            let glow = NSShadow()
            glow.shadowColor = amber.withAlphaComponent(0.9)
            glow.shadowBlurRadius = 3
            glow.shadowOffset = .zero
            glow.set()
            amber.set()

            line(outline, width: 1.4)
            line(handle, width: 1.4)
            line(steam(at: 6.2), width: 1.2)
            line(steam(at: 9.2), width: 1.2)

            // The coffee sinks from the top: clip to what's left of its height.
            let top = coffeeBottom - (coffeeBottom - coffeeTop) * min(max(remaining, 0), 1)
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(rect: NSRect(x: 0, y: top, width: 18, height: 18 - top)).addClip()
            coffee.fill()
            NSGraphicsContext.restoreGraphicsState()

            NSGraphicsContext.restoreGraphicsState()
            return true
        }
        image.accessibilityDescription = "Keep Awake is on"
        image.isTemplate = false
        return image
    }

    // MARK: Drawing

    private static let artCenter = NSPoint(x: 9.35, y: 9.4)
    private static let coffeeTop: CGFloat = 8.4
    private static let coffeeBottom: CGFloat = 14.4

    private static func line(_ path: NSBezierPath, width: CGFloat) {
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }

    private static let outline: NSBezierPath = {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 3.2, y: 6.4))
        path.line(to: NSPoint(x: 12.2, y: 6.4))
        path.line(to: NSPoint(x: 12.2, y: 12.4))
        path.curve(to: NSPoint(x: 9, y: 15.6), controlPoint1: NSPoint(x: 12.2, y: 14.167), controlPoint2: NSPoint(x: 10.767, y: 15.6))
        path.line(to: NSPoint(x: 6.4, y: 15.6))
        path.curve(to: NSPoint(x: 3.2, y: 12.4), controlPoint1: NSPoint(x: 4.633, y: 15.6), controlPoint2: NSPoint(x: 3.2, y: 14.167))
        path.close()
        return path
    }()

    private static let handle: NSBezierPath = {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 12.2, y: 7.9))
        path.line(to: NSPoint(x: 13.4, y: 7.9))
        path.curve(to: NSPoint(x: 13.4, y: 12.1), controlPoint1: NSPoint(x: 16.2, y: 7.9), controlPoint2: NSPoint(x: 16.2, y: 12.1))
        path.line(to: NSPoint(x: 12.3, y: 12.1))
        return path
    }()

    private static let coffee: NSBezierPath = {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 4.4, y: coffeeTop))
        path.line(to: NSPoint(x: 11, y: coffeeTop))
        path.line(to: NSPoint(x: 11, y: 12.4))
        path.curve(to: NSPoint(x: 9, y: coffeeBottom), controlPoint1: NSPoint(x: 11, y: 13.505), controlPoint2: NSPoint(x: 10.105, y: coffeeBottom))
        path.line(to: NSPoint(x: 6.4, y: coffeeBottom))
        path.curve(to: NSPoint(x: 4.4, y: 12.4), controlPoint1: NSPoint(x: 5.295, y: coffeeBottom), controlPoint2: NSPoint(x: 4.4, y: 13.505))
        path.close()
        return path
    }()

    private static func steam(at x: CGFloat) -> NSBezierPath {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: x, y: 4.4))
        path.curve(to: NSPoint(x: x, y: 1.8), controlPoint1: NSPoint(x: x - 1, y: 3.5), controlPoint2: NSPoint(x: x + 1, y: 2.7))
        return path
    }

    /// Amber that stays visible on both bars: deeper on a light one, brighter on a dark one.
    private static let amber = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 1, green: 0.73, blue: 0.18, alpha: 1)
            : NSColor(srgbRed: 1, green: 0.58, blue: 0, alpha: 1)
    }
}
