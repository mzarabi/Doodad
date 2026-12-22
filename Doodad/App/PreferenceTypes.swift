import Foundation

/// A setting with a fixed set of choices, stored by raw value. `title` defaults to the
/// capitalized raw value; enums with friendlier wording override it.
nonisolated protocol PreferenceOption: RawRepresentable, CaseIterable, Identifiable, Sendable where RawValue == String {
    var title: String { get }
}

nonisolated extension PreferenceOption {
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

nonisolated enum ScrollDistanceMode: String, PreferenceOption {
    case system, lines, pixels

    var title: String {
        switch self {
        case .system: "System"
        case .lines: "By lines"
        case .pixels: "By pixels"
        }
    }
}

nonisolated enum AppVisibility: String, PreferenceOption {
    case menuBar, menuBarAndDock, dock, hidden

    var title: String {
        switch self {
        case .menuBar: "Menu bar only"
        case .menuBarAndDock: "Menu bar and Dock"
        case .dock: "Dock only"
        case .hidden: "Neither"
        }
    }

    var showsMenuBar: Bool { self == .menuBar || self == .menuBarAndDock }
    var showsDock: Bool { self == .dock || self == .menuBarAndDock }

    init(menuBar: Bool, dock: Bool) {
        self = switch (menuBar, dock) {
        case (true, true): .menuBarAndDock
        case (true, false): .menuBar
        case (false, true): .dock
        case (false, false): .hidden
        }
    }
}

extension ClosedRange where Bound == Double {
    func clamp(_ value: Double) -> Double { Swift.min(Swift.max(value, lowerBound), upperBound) }
}
