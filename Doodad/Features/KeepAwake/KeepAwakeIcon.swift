import AppKit
import Observation

/// The menu bar icon: the dial glows amber while Keep Awake is on, and the glow drains as
/// a timed run goes by. A menu bar label can't animate its views, so each frame is its own image.
@Observable
final class KeepAwakeIcon {
    private(set) var image = KeepAwakeIcon.draw(colored: false)

    @ObservationIgnored private var animation: Task<Void, Never>?

    /// `length` and `endsAt` are `nil` for a run with no end.
    func update(isOn: Bool, length: TimeInterval?, endsAt: Date?, colored: Bool) {
        animation?.cancel()

        let colored = isOn && colored
        let remaining = {
            guard colored, let length, let endsAt else { return 1.0 }
            return Self.remaining(until: endsAt, of: length, at: .now)
        }
        image = Self.draw(colored: colored, remaining: remaining())
        guard colored, let length else { return }
        animation = Task { [weak self] in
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

    /// `remaining` is the share of the glow still lit. The body follows the menu bar's own
    /// colour, so it reads on light and dark; only the lit dial is amber.
    static func draw(colored: Bool, remaining: Double = 1) -> NSImage {
        let body = NSImage(resource: .menuBarIcon)
        let dial = NSImage(resource: .menuBarIconDial)
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { bounds in
            let center = NSPoint(x: bounds.midX, y: bounds.midY)
            func drawArt(opacity: CGFloat) {
                if !colored {
                    body.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: opacity)
                    return
                }
                tinted(body, color: .labelColor).draw(
                    in: bounds, from: .zero, operation: .sourceOver, fraction: opacity)
                NSGraphicsContext.saveGraphicsState()
                let glow = NSShadow()
                glow.shadowColor = amber.withAlphaComponent(0.9 * opacity)
                glow.shadowBlurRadius = 3.5
                glow.shadowOffset = .zero
                glow.set()
                tinted(dial, color: amber).draw(in: bounds, from: .zero, operation: .sourceOver, fraction: opacity)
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

    /// Amber that stays visible on both bars: deeper on a light one, brighter on a dark one.
    nonisolated(unsafe) private static let amber = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 1, green: 0.73, blue: 0.18, alpha: 1)
            : NSColor(srgbRed: 1, green: 0.58, blue: 0, alpha: 1)
    }

    /// A template image painted in `color`, resolved each time it is drawn so it follows the
    /// menu bar between light and dark.
    nonisolated private static func tinted(_ art: NSImage, color: NSColor) -> NSImage {
        NSImage(size: art.size, flipped: false) { bounds in
            art.draw(in: bounds)
            color.set()
            bounds.fill(using: .sourceIn)
            return true
        }
    }
}
