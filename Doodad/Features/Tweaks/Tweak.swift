import Foundation

/// A small keyboard behavior that can be switched on by itself.
nonisolated enum Tweak: String, CaseIterable, Identifiable, Sendable {
    case cutFiles, trashWithDelete, confirmQuit

    var id: String { rawValue }

    enum Group: String, CaseIterable, Identifiable, Sendable {
        case finder = "Finder"
        case apps = "Apps"

        var id: String { rawValue }
    }

    var group: Group {
        switch self {
        case .cutFiles, .trashWithDelete: .finder
        case .confirmQuit: .apps
        }
    }

    static let finderBundleID = "com.apple.finder"
}
