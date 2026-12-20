import Foundation
import IOKit.ps
import Observation

nonisolated enum KeepAwakeDuration: String, PreferenceOption {
    case halfHour, hour, twoHours, fourHours, indefinitely

    var title: String {
        switch self {
        case .halfHour: "30 minutes"
        case .hour: "1 hour"
        case .twoHours: "2 hours"
        case .fourHours: "4 hours"
        case .indefinitely: "Until turned off"
        }
    }

    /// `nil` means no end.
    var length: Duration? {
        switch self {
        case .halfHour: .seconds(30 * 60)
        case .hour: .seconds(60 * 60)
        case .twoHours: .seconds(2 * 60 * 60)
        case .fourHours: .seconds(4 * 60 * 60)
        case .indefinitely: nil
        }
    }
}

nonisolated struct BatteryState: Equatable, Sendable {
    var percent: Int
    var isPluggedIn: Bool

    var isLow: Bool { !isPluggedIn && percent <= 20 }

    /// `nil` on a Mac without a battery.
    static func current() -> BatteryState? {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        let sources = IOPSCopyPowerSourcesList(info).takeRetainedValue() as [CFTypeRef]
        for source in sources {
            guard let values = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  values[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current = values[kIOPSCurrentCapacityKey] as? Int,
                  let maximum = values[kIOPSMaxCapacityKey] as? Int, maximum > 0
            else { continue }
            return BatteryState(
                percent: current * 100 / maximum,
                isPluggedIn: values[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue)
        }
        return nil
    }
}

/// Holds off idle sleep. macOS drops the hold by itself if the app quits.
@Observable
final class KeepAwakeController {
    /// The duration that was chosen, or `nil` while off.
    private(set) var active: KeepAwakeDuration?
    private(set) var endsAt: Date?
    /// How long the run lasts in seconds, or `nil` if it has no end.
    private(set) var length: TimeInterval?
    /// Why it was turned off or wouldn't turn on.
    private(set) var message: String?

    var keepsScreenOn = true {
        didSet { if keepsScreenOn != oldValue && isOn { hold() } }
    }
    var stopsOnLowBattery = true {
        didSet { checkBattery() }
    }

    var isOn: Bool { active != nil }

    @ObservationIgnored private let battery: () -> BatteryState?
    @ObservationIgnored private var activity: (any NSObjectProtocol)?
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private var powerSource: CFRunLoopSource?

    init(battery: @escaping () -> BatteryState? = BatteryState.current) {
        self.battery = battery
    }

    /// `length` overrides the duration's own, for tests.
    func start(_ duration: KeepAwakeDuration, length: Duration? = nil) {
        guard !batteryForbids() else { return }
        timer?.cancel()
        timer = nil
        message = nil
        active = duration
        let length = length ?? duration.length
        self.length = length.map { $0 / .seconds(1) }
        endsAt = self.length.map { Date.now.addingTimeInterval($0) }
        hold()
        if let length {
            // The sleep's clock keeps running while the Mac is asleep, so the end time holds.
            timer = Task { [weak self] in
                try? await Task.sleep(for: length)
                if !Task.isCancelled { self?.stop() }
            }
        }
    }

    func stop() {
        timer?.cancel()
        timer = nil
        active = nil
        endsAt = nil
        length = nil
        release()
    }

    func toggle(_ duration: KeepAwakeDuration) {
        if isOn { stop() } else { start(duration) }
    }

    /// Turns off if the battery has run low.
    func checkBattery() {
        guard isOn, batteryForbids() else { return }
        stop()
    }

    /// Checks the battery again whenever the power changes.
    func watchPower() {
        guard powerSource == nil else { return }
        let context = Unmanaged.passUnretained(self).toOpaque()
        powerSource = IOPSNotificationCreateRunLoopSource(powerChanged, context)?.takeRetainedValue()
        if let powerSource { CFRunLoopAddSource(CFRunLoopGetMain(), powerSource, .commonModes) }
    }

    private func batteryForbids() -> Bool {
        guard stopsOnLowBattery, let state = battery(), state.isLow else { return false }
        message = "Off because the battery is at \(state.percent)%."
        return true
    }

    private func hold() {
        release()
        var options: ProcessInfo.ActivityOptions = [.idleSystemSleepDisabled]
        if keepsScreenOn { options.insert(.idleDisplaySleepDisabled) }
        activity = ProcessInfo.processInfo.beginActivity(options: options, reason: "Keep Awake is on")
    }

    private func release() {
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
    }
}

nonisolated private func powerChanged(context: UnsafeMutableRawPointer?) {
    guard let context else { return }
    let controller = Unmanaged<KeepAwakeController>.fromOpaque(context).takeUnretainedValue()
    // The source is on the main run loop.
    MainActor.assumeIsolated { controller.checkBattery() }
}
