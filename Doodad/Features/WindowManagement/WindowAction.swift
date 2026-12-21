import Carbon.HIToolbox

/// What pressing a half or quarter again does.
nonisolated enum RepeatAction: String, PreferenceOption {
    case nothing, cycleThirds, cycleQuarters, nextDisplay

    var title: String {
        switch self {
        case .nothing: "Do nothing"
        case .cycleThirds: "Cycle ½, ⅔, ⅓"
        case .cycleQuarters: "Cycle ½, ⅓, ¼"
        case .nextDisplay: "Move to the next display"
        }
    }

    /// The shares of the screen stepped through, as numerator and denominator.
    var shares: [(of: CGFloat, in: CGFloat)] {
        switch self {
        case .nothing, .nextDisplay: [(1, 2)]
        case .cycleThirds: [(1, 2), (2, 3), (1, 3)]
        case .cycleQuarters: [(1, 2), (1, 3), (1, 4)]
        }
    }
}

/// Somewhere a shortcut can put the frontmost window.
nonisolated enum WindowAction: String, CaseIterable, Identifiable, Sendable {
    case leftHalf, rightHalf, topHalf, bottomHalf
    case topLeft, topRight, bottomLeft, bottomRight
    case maximize, almostMaximize, fullScreen, center, previousDisplay, nextDisplay

    var id: String { rawValue }

    var title: String {
        switch self {
        case .leftHalf: "Left half"
        case .rightHalf: "Right half"
        case .topHalf: "Top half"
        case .bottomHalf: "Bottom half"
        case .topLeft: "Top-left quarter"
        case .topRight: "Top-right quarter"
        case .bottomLeft: "Bottom-left quarter"
        case .bottomRight: "Bottom-right quarter"
        case .maximize: "Maximize"
        case .almostMaximize: "Almost maximize"
        case .fullScreen: "Full screen"
        case .center: "Center"
        case .previousDisplay: "Previous display"
        case .nextDisplay: "Next display"
        }
    }

    var defaultShortcut: Shortcut {
        switch self {
        case .leftHalf: Self.shortcut(kVK_LeftArrow, "←")
        case .rightHalf: Self.shortcut(kVK_RightArrow, "→")
        case .topHalf: Self.shortcut(kVK_UpArrow, "↑")
        case .bottomHalf: Self.shortcut(kVK_DownArrow, "↓")
        case .topLeft: Self.shortcut(kVK_ANSI_U, "U")
        case .topRight: Self.shortcut(kVK_ANSI_I, "I")
        case .bottomLeft: Self.shortcut(kVK_ANSI_J, "J")
        case .bottomRight: Self.shortcut(kVK_ANSI_K, "K")
        case .maximize: Self.shortcut(kVK_Return, "↩")
        case .almostMaximize: .controlOptionCommand(keyCode: UInt32(kVK_Return), label: "↩")
        case .fullScreen: Self.shortcut(kVK_ANSI_F, "F")
        case .center: Self.shortcut(kVK_ANSI_C, "C")
        case .previousDisplay: .controlOptionCommand(keyCode: UInt32(kVK_LeftArrow), label: "←")
        case .nextDisplay: .controlOptionCommand(keyCode: UInt32(kVK_RightArrow), label: "→")
        }
    }

    private static func shortcut(_ keyCode: Int, _ label: String) -> Shortcut {
        Shortcut(keyCode: UInt32(keyCode), modifiers: UInt32(controlKey | optionKey), keyLabel: label)
    }
}
