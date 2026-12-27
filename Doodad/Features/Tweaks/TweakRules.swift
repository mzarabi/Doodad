import CoreGraphics

/// A key press, reduced to what the tweaks care about.
nonisolated struct TweakKey: Equatable, Sendable {
    var keyCode: Int64
    /// What the key types with no modifiers, on the current layout.
    var character: String?
    /// Only ⌘ ⌥ ⌃ ⇧. Caps Lock, fn and the number pad are already removed.
    var flags: CGEventFlags
    var isRepeat = false

    static let relevantFlags: CGEventFlags = [.maskCommand, .maskAlternate, .maskControl, .maskShift]
    static let deleteKeyCode: Int64 = 51

    func isCommand(_ letter: String) -> Bool { flags == .maskCommand && character == letter }
}

/// What the tap should do with a key press.
nonisolated enum TweakAction: Equatable, Sendable {
    case pass
    /// Drop the press.
    case swallow
    /// ⌘X becomes ⌘C, and the files are remembered as cut.
    case cut
    /// ⌘V becomes ⌘⌥V, which moves the cut files instead of copying them.
    case moveHere
    /// ⌫ becomes ⌘⌫.
    case trash
    /// ⌘Q is held back and the person is asked to press it again.
    case askToQuit
}

/// Where the key went, and what it takes to know more.
nonisolated struct TweakContext {
    var isFinder: Bool
    /// The app's process, so a second ⌘Q can't quit a different app than the first one asked about.
    var processID: Int32
    var now: Double
    var pasteboardChangeCount: Int
    /// Asked only when it matters, because it's the slow part. `true` when unsure.
    var isEditingText: () -> Bool
}

/// Decides what the tweaks do, and remembers what they need between key presses.
nonisolated struct TweakRules {
    /// How long a second ⌘Q counts as confirming the first.
    static let quitWindow = 1.5

    private(set) var cut: PendingCut?
    private(set) var quitAskedAt: (processID: Int32, time: Double)?

    struct PendingCut: Equatable {
        /// The clipboard's change count before the copy, and after it has settled.
        var before: Int
        var settled: Int?
    }

    /// Finder copies on its own time, so the count after the copy is only known a moment later.
    mutating func settleCut(at changeCount: Int) {
        cut?.settled = changeCount
    }

    mutating func decide(_ key: TweakKey, in context: TweakContext, enabled: Set<Tweak>) -> TweakAction {
        if enabled.contains(.confirmQuit), let action = decideQuit(key, context) { return action }
        if context.isFinder {
            if enabled.contains(.cutFiles), let action = decideCut(key, context) { return action }
            if enabled.contains(.trashWithDelete), key.flags.isEmpty, key.keyCode == TweakKey.deleteKeyCode,
               !context.isEditingText() {
                return .trash
            }
        }
        return .pass
    }

    private mutating func decideCut(_ key: TweakKey, _ context: TweakContext) -> TweakAction? {
        if key.isCommand("x") {
            if context.isEditingText() { return nil }
            cut = PendingCut(before: context.pasteboardChangeCount)
            return .cut
        }
        guard key.isCommand("v"), let pending = cut else { return nil }
        cut = nil
        // Anything copied since means the cut files are no longer what's on the clipboard.
        let unchanged = if let settled = pending.settled {
            settled > pending.before && context.pasteboardChangeCount == settled
        } else {
            context.pasteboardChangeCount > pending.before
        }
        guard unchanged, !context.isEditingText() else { return nil }
        return .moveHere
    }

    private mutating func decideQuit(_ key: TweakKey, _ context: TweakContext) -> TweakAction? {
        // Finder can't be quit, and its ⌘Q does nothing.
        guard key.isCommand("q"), !context.isFinder else { return nil }
        if let asked = quitAskedAt, asked.processID == context.processID, context.now - asked.time < Self.quitWindow {
            // Holding the key repeats it; that shouldn't count as pressing twice.
            if key.isRepeat { return .swallow }
            quitAskedAt = nil
            return .pass
        }
        if key.isRepeat { return .swallow }
        quitAskedAt = (context.processID, context.now)
        return .askToQuit
    }
}
