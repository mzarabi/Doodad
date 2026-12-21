import CoreGraphics

/// A key that can be held to move or resize the window under the pointer.
nonisolated enum DragModifier: String, CaseIterable, Identifiable, Sendable {
    case command, option, control, shift, function

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .command: "⌘"
        case .option: "⌥"
        case .control: "⌃"
        case .shift: "⇧"
        case .function: "fn"
        }
    }

    var flag: CGEventFlags {
        switch self {
        case .command: .maskCommand
        case .option: .maskAlternate
        case .control: .maskControl
        case .shift: .maskShift
        case .function: .maskSecondaryFn
        }
    }

    /// The ones held in `flags`. Caps Lock and the left or right device bits don't count.
    static func held(in flags: CGEventFlags) -> Set<DragModifier> {
        Set(allCases.filter { flags.contains($0.flag) })
    }
}

nonisolated enum DragMode: Sendable {
    case move, resize
}

nonisolated enum ResizeMode: String, PreferenceOption {
    case classic, closestCorner

    var title: String {
        switch self {
        case .classic: "Bottom-right corner"
        case .closestCorner: "Closest corner"
        }
    }
}

nonisolated struct PointerDragConfiguration: Equatable, Sendable {
    var move: Set<DragModifier>
    var resize: Set<DragModifier>
    var resizeMode: ResizeMode

    /// The modifiers have to match exactly, so that the hyper key and longer shortcuts don't count.
    func mode(for flags: CGEventFlags) -> DragMode? {
        let held = DragModifier.held(in: flags)
        if held == move { return .move }
        return held == resize ? .resize : nil
    }
}

/// Decides from the stream of input when a drag is on. Points are in Accessibility's coordinates.
nonisolated struct PointerDragState {
    enum Input { case flags, move, down, key }

    struct Update: Equatable {
        /// Changes whenever a drag ends, so the next one starts from the window as it then is.
        var session: Int
        var mode: DragMode
        var point: CGPoint
    }

    private var session = 0
    private var dragging = false
    /// Set when a key or button shows the modifiers are being used for something else.
    private var blocked = false

    mutating func handle(
        _ input: Input, flags: CGEventFlags, at point: CGPoint, with configuration: PointerDragConfiguration
    ) -> Update? {
        // Any of the keys will do, not an exact match: arrows and the like report fn as held too.
        if DragModifier.held(in: flags).isEmpty {
            blocked = false
        } else if input == .key || input == .down {
            blocked = true
        }
        guard let mode = configuration.mode(for: flags), !blocked else {
            end()
            return nil
        }
        // Holding the keys alone does nothing until the pointer moves. Dragging with a button down
        // isn't watched, since holding these keys partway through often means something to the app.
        return input == .move ? update(mode, point) : nil
    }

    mutating func reset() {
        end()
        blocked = false
    }

    private mutating func update(_ mode: DragMode, _ point: CGPoint) -> Update {
        dragging = true
        return Update(session: session, mode: mode, point: point)
    }

    private mutating func end() {
        if dragging { session += 1 }
        dragging = false
    }
}

/// The window's frame as the pointer travels from where the drag began.
nonisolated struct DragGeometry {
    static let minimumSide: CGFloat = 100

    let start: CGRect
    let grab: CGPoint
    /// Which edges follow the pointer when resizing. The opposite ones stay put.
    let movesLeft: Bool
    let movesTop: Bool

    init(start: CGRect, grab: CGPoint, resizeMode: ResizeMode) {
        self.start = start
        self.grab = grab
        movesLeft = resizeMode == .closestCorner && grab.x < start.midX
        movesTop = resizeMode == .closestCorner && grab.y < start.midY
    }

    func moved(to point: CGPoint) -> CGPoint {
        CGPoint(x: start.minX + point.x - grab.x, y: start.minY + point.y - grab.y)
    }

    func resized(to point: CGPoint) -> CGRect {
        let across = (point.x - grab.x) * (movesLeft ? -1 : 1)
        let down = (point.y - grab.y) * (movesTop ? -1 : 1)
        let size = CGSize(
            width: max(Self.minimumSide, start.width + across), height: max(Self.minimumSide, start.height + down))
        return CGRect(origin: origin(for: size), size: size)
    }

    /// Where the window goes to keep the fixed corner still at this size. Apps may not take the size asked.
    func origin(for size: CGSize) -> CGPoint {
        CGPoint(x: movesLeft ? start.maxX - size.width : start.minX, y: movesTop ? start.maxY - size.height : start.minY)
    }
}
