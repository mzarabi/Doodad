import Foundation
import IOKit
import IOKit.hid

/// Calls `onConnect` when a keyboard appears. Only watches the registry, so it needs no permission.
final class KeyboardWatcher {
    var onConnect: () -> Void = {}

    private var port: IONotificationPortRef?
    private var iterator: io_iterator_t = 0

    func start() {
        guard port == nil, let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        self.port = port
        IONotificationPortSetDispatchQueue(port, .main)
        let matching = IOServiceMatching(kIOHIDDeviceKey) as NSMutableDictionary
        matching[kIOHIDPrimaryUsagePageKey] = kHIDPage_GenericDesktop
        matching[kIOHIDPrimaryUsageKey] = kHIDUsage_GD_Keyboard
        IOServiceAddMatchingNotification(
            port, kIOFirstMatchNotification, matching, keyboardConnected,
            Unmanaged.passUnretained(self).toOpaque(), &iterator)
        drain(iterator) // arms the notification
    }

    fileprivate func connected(_ iterator: io_iterator_t) {
        drain(iterator)
        onConnect()
    }

    private func drain(_ iterator: io_iterator_t) {
        while case let service = IOIteratorNext(iterator), service != 0 {
            IOObjectRelease(service)
        }
    }
}

nonisolated private func keyboardConnected(context: UnsafeMutableRawPointer?, iterator: io_iterator_t) {
    guard let context else { return }
    let watcher = Unmanaged<KeyboardWatcher>.fromOpaque(context).takeUnretainedValue()
    // The notification port delivers on the main queue.
    MainActor.assumeIsolated { watcher.connected(iterator) }
}
