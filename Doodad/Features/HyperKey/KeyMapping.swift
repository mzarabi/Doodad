import Foundation

/// One entry of a keyboard's `UserKeyMapping` property.
nonisolated struct KeyMapping: Equatable, Sendable {
    static let sourceKey = "HIDKeyboardModifierMappingSrc"
    static let destinationKey = "HIDKeyboardModifierMappingDst"
    static let f18: UInt64 = 0x7_0000_006D

    var source: UInt64
    var destination: UInt64

    static func hyper(_ source: HyperKeySource) -> KeyMapping {
        KeyMapping(source: source.usage, destination: f18)
    }

    init(source: UInt64, destination: UInt64) {
        self.source = source
        self.destination = destination
    }

    init?(dictionary: [String: Any]) {
        guard let source = (dictionary[Self.sourceKey] as? NSNumber)?.uint64Value,
              let destination = (dictionary[Self.destinationKey] as? NSNumber)?.uint64Value else { return nil }
        self.init(source: source, destination: destination)
    }

    var dictionary: [String: NSNumber] {
        [Self.sourceKey: NSNumber(value: source), Self.destinationKey: NSNumber(value: destination)]
    }

    /// `existing` with our `old` entry removed and `new` added. Mappings made by anything else
    /// are kept, except one for the same key as `new`, which would conflict with it.
    static func merged(_ existing: [KeyMapping], removing old: KeyMapping?, adding new: KeyMapping?) -> [KeyMapping] {
        var result = existing.filter { $0 != old && $0.source != new?.source }
        if let new { result.append(new) }
        return result
    }
}
