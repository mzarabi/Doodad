import AppKit
import Observation

/// The menu bar icon: the nut twists when Keep Awake is switched, and its colour drains as a
/// timed run goes by. A menu bar label can't animate its views, so each frame is its own image.
@Observable
final class KeepAwakeIcon {
    private(set) var image = KeepAwakeIcon.draw(colored: false)

    @ObservationIgnored private var wasOn = false
    @ObservationIgnored private var animation: Task<Void, Never>?

    /// `length` and `endsAt` are `nil` for a run with no end.
    func update(isOn: Bool, length: TimeInterval?, endsAt: Date?, colored: Bool) {
        let twists = isOn != wasOn && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        wasOn = isOn
        animation?.cancel()

        let colored = isOn && colored
        let remaining = {
            guard colored, let length, let endsAt else { return 1.0 }
            return Self.remaining(until: endsAt, of: length, at: .now)
        }
        // A hexagon looks the same every sixth of a turn, so it lands where it started.
        let turn: Double = isOn ? -60 : 60
        animation = Task { [weak self] in
            if twists {
                for frame in 1..<Self.frames {
                    let progress = Double(frame) / Double(Self.frames)
                    let eased = progress * progress * (3 - 2 * progress)
                    self?.image = Self.draw(colored: colored, remaining: remaining(), angle: turn * eased)
                    try? await Task.sleep(for: .milliseconds(30))
                    if Task.isCancelled { return }
                }
            }
            self?.image = Self.draw(colored: colored, remaining: remaining())
            guard colored, let length else { return }
            // Often enough to look smooth on short runs, and at least once a minute on long ones.
            let step = min(max(length / 72, 1), 60)
            while remaining() > 0 {
                try? await Task.sleep(for: .seconds(step))
                if Task.isCancelled { return }
                self?.image = Self.draw(colored: colored, remaining: remaining())
            }
        }
    }

    nonisolated static func remaining(until end: Date, of length: TimeInterval, at now: Date) -> Double {
        guard length > 0 else { return 0 }
        return min(max(end.timeIntervalSince(now) / length, 0), 1)
    }

    /// `remaining` is the share still in full colour, and `angle` is in degrees, anticlockwise.
    static func draw(colored: Bool, remaining: Double = 1, angle: Double = 0) -> NSImage {
        let art = NSImage(resource: colored ? .menuBarIconAwake : .menuBarIcon)
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { bounds in
            let center = NSPoint(x: bounds.midX, y: bounds.midY)
            let turn = NSAffineTransform()
            turn.translateX(by: center.x, yBy: center.y)
            turn.rotate(byDegrees: angle)
            turn.translateX(by: -center.x, yBy: -center.y)
            func drawArt(opacity: CGFloat) {
                NSGraphicsContext.saveGraphicsState()
                turn.concat()
                art.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: opacity)
                NSGraphicsContext.restoreGraphicsState()
            }
            guard remaining < 1 else {
                drawArt(opacity: 1)
                return true
            }
            // What's used up fades, clockwise from twelve o'clock.
            let left = NSBezierPath()
            left.move(to: center)
            left.appendArc(withCenter: center, radius: bounds.width, startAngle: 90, endAngle: 90 + 360 * remaining)
            left.close()
            let used = NSBezierPath(rect: bounds)
            used.append(left)
            used.windingRule = .evenOdd
            for (part, opacity) in [(used, 0.3), (left, 1)] {
                NSGraphicsContext.saveGraphicsState()
                part.addClip()
                drawArt(opacity: opacity)
                NSGraphicsContext.restoreGraphicsState()
            }
            return true
        }
        image.isTemplate = !colored
        return image
    }

    private static let frames = 10
}
