import Foundation
import IOKit
import IOKit.hid
import IOKit.hidsystem
import os

/// Sets the key mapping on every keyboard, the same property `hidutil` writes. The mapping lasts
/// until reboot, so what was applied is remembered and can be removed even after a crash.
final class KeyRemapper {
    private static let propertyKey = "UserKeyMapping" as CFString
    private static let appliedKey = "hyperAppliedSource"
    private static let log = Logger(subsystem: "dev.zarabi.Doodad", category: "KeyRemapper")

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private var applied: HyperKeySource? {
        defaults.string(forKey: Self.appliedKey).flatMap(HyperKeySource.init(rawValue:))
    }

    /// Maps `source` to F18 and undoes any earlier mapping of ours. `nil` just undoes it.
    func apply(_ source: HyperKeySource?) {
        let old = applied
        guard old != nil || source != nil else { return }
        // Recorded before applying, so a crash in between still gets cleaned up.
        if let source { defaults.set(source.rawValue, forKey: Self.appliedKey) }
        update(removing: old.map(KeyMapping.hyper), adding: source.map(KeyMapping.hyper))
        if source == nil { defaults.removeObject(forKey: Self.appliedKey) }
    }

    private func update(removing old: KeyMapping?, adding new: KeyMapping?) {
        let client = IOHIDEventSystemClientCreateSimpleClient(kCFAllocatorDefault)
        let services = IOHIDEventSystemClientCopyServices(client) as? [IOHIDServiceClient] ?? []
        for service in services where IOHIDServiceClientConformsTo(
            service, UInt32(kHIDPage_GenericDesktop), UInt32(kHIDUsage_GD_Keyboard)) != 0 {
            let current = IOHIDServiceClientCopyProperty(service, Self.propertyKey) as? [[String: Any]] ?? []
            let existing = current.compactMap(KeyMapping.init(dictionary:))
            let merged = KeyMapping.merged(existing, removing: old, adding: new)
            guard merged != existing else { continue }
            if !IOHIDServiceClientSetProperty(service, Self.propertyKey, merged.map(\.dictionary) as CFArray) {
                Self.log.error("A keyboard refused the key mapping")
            }
        }
    }
}
