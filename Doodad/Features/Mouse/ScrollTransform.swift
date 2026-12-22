import CoreGraphics
import Foundation

/// How far one scroll event moves, in the three units macOS reports it in. Apps read different ones,
/// so they all have to change together.
nonisolated struct ScrollDeltas: Equatable, Sendable {
    var lineVertical: Int64
    var lineHorizontal: Int64
    var pointVertical: Int64
    var pointHorizontal: Int64
    var fixedVertical: Double
    var fixedHorizontal: Double

    var negated: ScrollDeltas {
        ScrollDeltas(
            lineVertical: -lineVertical, lineHorizontal: -lineHorizontal,
            pointVertical: -pointVertical, pointHorizontal: -pointHorizontal,
            fixedVertical: -fixedVertical, fixedHorizontal: -fixedHorizontal)
    }
}

/// What a held key does to the scroll wheel.
nonisolated enum ScrollModifier: Equatable, Sendable {
    case precise, swift, zoom

    /// How much one notch is stretched or shrunk. Zoom doesn't scroll, so it has no factor.
    var factor: Double? {
        switch self {
        case .precise: 0.25
        case .swift: 4
        case .zoom: nil
        }
    }

    var key: CGEventFlags {
        switch self {
        case .precise: .maskAlternate
        case .swift: .maskControl
        case .zoom: .maskCommand
        }
    }
}

/// How far one wheel notch moves the page. `system` leaves it to macOS, which speeds up fast spinning.
nonisolated enum ScrollDistance: Equatable, Sendable {
    case system
    case lines(Int)
    case pixels(Int)

    static let linesRange = 1...10
    static let pixelsRange = 10...200
    static let defaultLines = 3
    static let defaultPixels = 60

    /// macOS reports one line of scrolling as this many points.
    static let pointsPerLine = 10

    /// Whether the event should say it carries pixels (so apps scroll that many) or whole lines. `nil`
    /// leaves the event as it came.
    var continuous: Bool? {
        switch self {
        case .system: nil
        case .lines: false
        case .pixels: true
        }
    }
}

/// Which scroll wheel changes are switched on.
nonisolated struct ScrollConfiguration: Equatable, Sendable {
    var reverse = false
    var precise = false
    var swift = false
    var zoom = false
    var distance = ScrollDistance.system

    static let off = ScrollConfiguration()

    var isActive: Bool { reverse || precise || swift || zoom || distance != .system }

    func isOn(_ modifier: ScrollModifier) -> Bool {
        switch modifier {
        case .precise: precise
        case .swift: swift
        case .zoom: zoom
        }
    }
}

nonisolated enum ScrollTransform {
    private static let modifierKeys: CGEventFlags = [.maskCommand, .maskControl, .maskAlternate, .maskShift]

    /// The switched-on action for the one key being held. Nothing when no key, several keys (like a hyper
    /// key combination) or a key with no action is held.
    static func modifier(for flags: CGEventFlags, in configuration: ScrollConfiguration) -> ScrollModifier? {
        let held = flags.intersection(modifierKeys)
        return [ScrollModifier.precise, .swift, .zoom].first { $0.key == held && configuration.isOn($0) }
    }

    /// How many zoom key presses one notch makes: positive to zoom in, negative to zoom out, at most 5 either
    /// way. Read from the wheel's own movement, never from the scroll distance setting.
    static func zoomSteps(_ deltas: ScrollDeltas) -> Int {
        let steps = Int(min(abs(deltas.lineVertical), 5))
        return deltas.lineVertical < 0 ? -steps : steps
    }

    /// Makes every notch move the same distance, keeping each axis's direction. An axis with less than a
    /// whole line of movement is left alone: that's a wheel sending many tiny events per notch, and giving
    /// each of those a full distance would make it scroll far too fast.
    static func fixed(_ deltas: ScrollDeltas, to distance: ScrollDistance) -> ScrollDeltas {
        let points: Int64
        switch distance {
        case .system: return deltas
        case .lines(let count): points = Int64(count * ScrollDistance.pointsPerLine)
        case .pixels(let count): points = Int64(count)
        }
        let lines = max(1, Int64((Double(points) / Double(ScrollDistance.pointsPerLine)).rounded()))

        func axis(line: Int64, point: Int64, fixed: Double) -> (line: Int64, point: Int64, fixed: Double) {
            guard line != 0 else { return (line, point, fixed) }
            let sign: Int64 = line < 0 ? -1 : 1
            return (sign * lines, sign * points, Double(sign * lines))
        }
        let vertical = axis(line: deltas.lineVertical, point: deltas.pointVertical, fixed: deltas.fixedVertical)
        let horizontal = axis(line: deltas.lineHorizontal, point: deltas.pointHorizontal, fixed: deltas.fixedHorizontal)
        return ScrollDeltas(
            lineVertical: vertical.line, lineHorizontal: horizontal.line,
            pointVertical: vertical.point, pointHorizontal: horizontal.point,
            fixedVertical: vertical.fixed, fixedHorizontal: horizontal.fixed)
    }

    /// Stretches or shrinks the movement. A notch that moved at all still moves at least one line, in the
    /// same direction.
    static func scaled(_ deltas: ScrollDeltas, by factor: Double) -> ScrollDeltas {
        func line(_ value: Int64) -> Int64 {
            guard value != 0 else { return 0 }
            let scaled = Int64((Double(abs(value)) * factor).rounded())
            return value < 0 ? -max(1, scaled) : max(1, scaled)
        }
        func point(_ value: Int64) -> Int64 { Int64((Double(value) * factor).rounded()) }
        return ScrollDeltas(
            lineVertical: line(deltas.lineVertical), lineHorizontal: line(deltas.lineHorizontal),
            pointVertical: point(deltas.pointVertical), pointHorizontal: point(deltas.pointHorizontal),
            fixedVertical: deltas.fixedVertical * factor, fixedHorizontal: deltas.fixedHorizontal * factor)
    }

    /// A notched scroll wheel, as opposed to a trackpad or Magic Mouse, which report smooth, continuous
    /// scrolling with phases.
    static func isWheel(continuous: Bool, scrollPhase: Int64, momentumPhase: Int64) -> Bool {
        !continuous && scrollPhase == 0 && momentumPhase == 0
    }
}
