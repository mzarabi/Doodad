import Foundation

/// Tracks whether the hyper key is held, and whether letting go of it counts as a lone tap.
nonisolated struct HyperState {
    /// Held longer than this, the key was meant as a modifier.
    static let tapLimit: TimeInterval = 0.5

    private(set) var isHeld = false
    private var pressedAt: TimeInterval = 0
    private var wasUsed = false

    mutating func press(at time: TimeInterval, isRepeat: Bool) {
        // A repeat for a press we never saw (the tap just restarted) still means it's held.
        guard !isRepeat || !isHeld else { return }
        isHeld = true
        pressedAt = time
        wasUsed = isRepeat
    }

    /// Another key or a mouse button went down.
    mutating func use() {
        if isHeld { wasUsed = true }
    }

    /// Returns `true` if this was a lone tap.
    mutating func release(at time: TimeInterval) -> Bool {
        let tapped = isHeld && !wasUsed && time - pressedAt < Self.tapLimit
        isHeld = false
        return tapped
    }

    mutating func reset() {
        isHeld = false
    }
}
