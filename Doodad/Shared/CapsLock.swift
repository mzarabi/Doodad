import IOKit
import IOKit.hidsystem

/// Reads and sets the Caps Lock state, which remapping or locking the keyboard can leave stranded.
enum CapsLock {
    static var isOn: Bool {
        get {
            var state = false
            withConnection { _ = IOHIDGetModifierLockState($0, Int32(kIOHIDCapsLockState), &state) }
            return state
        }
        set {
            withConnection { _ = IOHIDSetModifierLockState($0, Int32(kIOHIDCapsLockState), newValue) }
        }
    }

    private static func withConnection(_ body: (io_connect_t) -> Void) {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(kIOHIDSystemClass))
        guard service != 0 else { return }
        defer { IOObjectRelease(service) }
        var connection: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, UInt32(kIOHIDParamConnectType), &connection) == KERN_SUCCESS else { return }
        defer { IOServiceClose(connection) }
        body(connection)
    }
}
