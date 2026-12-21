import CoreGraphics

nonisolated enum CleaningDuration: String, PreferenceOption {
    case halfMinute, minute, twoMinutes, fiveMinutes

    var title: String {
        switch self {
        case .halfMinute: "30 seconds"
        case .minute: "1 minute"
        case .twoMinutes: "2 minutes"
        case .fiveMinutes: "5 minutes"
        }
    }

    var seconds: Int {
        switch self {
        case .halfMinute: 30
        case .minute: 60
        case .twoMinutes: 120
        case .fiveMinutes: 300
        }
    }
}

/// Which events are thrown away while cleaning.
nonisolated enum CleaningFilter {
    /// `NX_SYSDEFINED`, which `CGEventType` has no case for. Media and brightness keys arrive as this.
    static let systemDefined: UInt32 = 14
    /// The `NX_SYSDEFINED` subtype those keys use. Other subtypes are left alone.
    static let auxiliaryKeys = 8

    private static let keyboard: [CGEventType] = [.keyDown, .flagsChanged]
    private static let pointer: [CGEventType] = [
        .mouseMoved, .scrollWheel,
        .leftMouseDown, .leftMouseUp, .leftMouseDragged,
        .rightMouseDown, .rightMouseUp, .rightMouseDragged,
        .otherMouseDown, .otherMouseUp, .otherMouseDragged,
    ]
    /// Trackpad gestures, also without `CGEventType` cases.
    private static let gestures: [UInt32] = [29, 30, 31]

    static func types(locksPointer: Bool) -> [UInt32] {
        keyboard.map(\.rawValue) + [systemDefined]
            + (locksPointer ? pointer.map(\.rawValue) + gestures : [])
    }

    /// `keyUp` is never swallowed, so a key that was down when cleaning began can't stay stuck.
    static func swallows(type: UInt32, subtype: Int?, locksPointer: Bool) -> Bool {
        guard types(locksPointer: locksPointer).contains(type) else { return false }
        return type != systemDefined || subtype == auxiliaryKeys
    }
}
