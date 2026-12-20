import CoreGraphics

/// Where windows go. Everything is in Accessibility's coordinates, with the origin at the top-left
/// of the primary screen and y growing downwards, except the input to `flipped`.
nonisolated enum WindowGeometry {
    /// Where the last shortcut left a window.
    struct Placement {
        let action: WindowAction
        let step: Int
        let frame: CGRect
    }

    /// The share of the screen that a half or quarter takes on each press when cycling.
    private static let shares: [(of: CGFloat, in: CGFloat)] = [(1, 2), (2, 3), (1, 3)]

    /// The next size if the same action is repeated and the window hasn't moved since, otherwise
    /// the first. Going by where the window ended up copes with apps that don't take the exact size.
    static func step(for action: WindowAction, window: CGRect, after last: Placement?) -> Int {
        guard let last, last.action == action, last.frame == window else { return 0 }
        return (last.step + 1) % shares.count
    }

    /// Converts an AppKit rectangle, measured from the bottom-left of the primary screen.
    static func flipped(_ rect: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    /// The screen showing most of the window, or the first if it's on none.
    static func screenIndex(of window: CGRect, in screens: [CGRect]) -> Int {
        let areas = screens.map { screen in
            let overlap = screen.intersection(window)
            return overlap.isNull ? 0 : overlap.width * overlap.height
        }
        guard let largest = areas.max(), largest > 0 else { return 0 }
        return areas.firstIndex(of: largest) ?? 0
    }

    /// The window's new frame, or `nil` if there's nothing to do. `screens` are visible frames.
    static func target(_ action: WindowAction, window: CGRect, screens: [CGRect], step: Int = 0) -> CGRect? {
        guard !screens.isEmpty else { return nil }
        let index = screenIndex(of: window, in: screens)
        let screen = screens[index]
        // Cycling changes the width, except for the top and bottom halves. The far side is measured
        // as what's left over, so that opposite sides meet exactly.
        let share = shares[step % shares.count]
        func near(_ length: CGFloat) -> CGFloat { (length * share.of / share.in).rounded(.down) }
        func far(_ length: CGFloat) -> CGFloat { length - (length * (share.in - share.of) / share.in).rounded(.down) }
        let isTopOrBottom = action == .topHalf || action == .bottomHalf
        let halfHeight = (screen.height / 2).rounded(.down)

        let left = (x: screen.minX, width: near(screen.width))
        let right = (x: screen.maxX - far(screen.width), width: far(screen.width))
        let top = (y: screen.minY, height: isTopOrBottom ? near(screen.height) : halfHeight)
        let bottomHeight = isTopOrBottom ? far(screen.height) : screen.height - halfHeight
        let bottom = (y: screen.maxY - bottomHeight, height: bottomHeight)
        let fullWidth = (x: screen.minX, width: screen.width)
        let fullHeight = (y: screen.minY, height: screen.height)

        func frame(_ across: (x: CGFloat, width: CGFloat), _ down: (y: CGFloat, height: CGFloat)) -> CGRect {
            CGRect(x: across.x, y: down.y, width: across.width, height: down.height)
        }

        switch action {
        case .leftHalf: return frame(left, fullHeight)
        case .rightHalf: return frame(right, fullHeight)
        case .topHalf: return frame(fullWidth, top)
        case .bottomHalf: return frame(fullWidth, bottom)
        case .topLeft: return frame(left, top)
        case .topRight: return frame(right, top)
        case .bottomLeft: return frame(left, bottom)
        case .bottomRight: return frame(right, bottom)
        case .maximize: return screen
        // Not a frame: macOS does this one itself.
        case .fullScreen: return nil
        case .almostMaximize:
            let size = CGSize(width: (screen.width * 0.9).rounded(), height: (screen.height * 0.9).rounded())
            return centered(size, in: screen)
        case .center:
            let size = CGSize(width: min(window.width, screen.width), height: min(window.height, screen.height))
            return centered(size, in: screen)
        case .previousDisplay, .nextDisplay:
            guard screens.count > 1 else { return nil }
            // Left to right, then top to bottom, whatever order macOS lists them in.
            let ordered = screens.sorted { ($0.minX, $0.minY) < ($1.minX, $1.minY) }
            let step = action == .nextDisplay ? 1 : ordered.count - 1
            let position = ordered.firstIndex(of: screen) ?? 0
            return moved(window, from: screen, to: ordered[(position + step) % ordered.count])
        }
    }

    /// Moves the frame back inside the screen, keeping its size. A window too big to fit lines up
    /// with the top or left edge.
    static func nudged(_ frame: CGRect, into screen: CGRect) -> CGRect {
        var result = frame
        result.origin.x = max(screen.minX, min(frame.minX, screen.maxX - frame.width))
        result.origin.y = max(screen.minY, min(frame.minY, screen.maxY - frame.height))
        return result
    }

    private static func centered(_ size: CGSize, in screen: CGRect) -> CGRect {
        CGRect(
            x: (screen.midX - size.width / 2).rounded(), y: (screen.midY - size.height / 2).rounded(),
            width: size.width, height: size.height)
    }

    /// The same place and size in proportion to the screen.
    private static func moved(_ window: CGRect, from source: CGRect, to destination: CGRect) -> CGRect {
        let across = destination.width / source.width
        let down = destination.height / source.height
        let frame = CGRect(
            x: (destination.minX + (window.minX - source.minX) * across).rounded(),
            y: (destination.minY + (window.minY - source.minY) * down).rounded(),
            width: min(destination.width, (window.width * across).rounded()),
            height: min(destination.height, (window.height * down).rounded()))
        return nudged(frame, into: destination)
    }
}
