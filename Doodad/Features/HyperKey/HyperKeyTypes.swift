import CoreGraphics

/// The physical key that becomes the hyper key.
nonisolated enum HyperKeySource: String, PreferenceOption {
    case capsLock
    case rightCommand, leftCommand
    case rightOption, leftOption
    case rightControl, leftControl
    case rightShift, leftShift
    case function

    var title: String {
        switch self {
        case .capsLock: "Caps Lock"
        case .rightCommand: "Right ⌘"
        case .leftCommand: "Left ⌘"
        case .rightOption: "Right ⌥"
        case .leftOption: "Left ⌥"
        case .rightControl: "Right ⌃"
        case .leftControl: "Left ⌃"
        case .rightShift: "Right ⇧"
        case .leftShift: "Left ⇧"
        case .function: "fn"
        }
    }

    /// HID usage, as `hidutil` writes it: usage page in the high 32 bits.
    var usage: UInt64 {
        switch self {
        case .capsLock: 0x7_0000_0039
        case .leftControl: 0x7_0000_00E0
        case .leftShift: 0x7_0000_00E1
        case .leftOption: 0x7_0000_00E2
        case .leftCommand: 0x7_0000_00E3
        case .rightControl: 0x7_0000_00E4
        case .rightShift: 0x7_0000_00E5
        case .rightOption: 0x7_0000_00E6
        case .rightCommand: 0x7_0000_00E7
        case .function: 0xFF_0000_0003
        }
    }
}

/// A modifier the hyper key can send.
nonisolated enum HyperModifier: String, CaseIterable, Identifiable, Sendable {
    case control, option, shift, command

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .control: "⌃"
        case .option: "⌥"
        case .shift: "⇧"
        case .command: "⌘"
        }
    }

    /// The general flag plus the left-hand device bit, so it looks like a real key.
    var flags: CGEventFlags {
        switch self {
        case .control: CGEventFlags(rawValue: CGEventFlags.maskControl.rawValue | 0x01)
        case .shift: CGEventFlags(rawValue: CGEventFlags.maskShift.rawValue | 0x02)
        case .command: CGEventFlags(rawValue: CGEventFlags.maskCommand.rawValue | 0x08)
        case .option: CGEventFlags(rawValue: CGEventFlags.maskAlternate.rawValue | 0x20)
        }
    }
}

nonisolated enum HyperTapAction: String, PreferenceOption {
    case nothing, escape
}

nonisolated struct HyperKeyConfiguration: Equatable, Sendable {
    var source: HyperKeySource
    var modifiers: Set<HyperModifier>
    var tapAction: HyperTapAction

    var flags: CGEventFlags {
        modifiers.reduce(into: CGEventFlags()) { $0.formUnion($1.flags) }
    }
}
