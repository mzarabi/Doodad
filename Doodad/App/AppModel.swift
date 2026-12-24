import AppKit
import Observation

@Observable
final class AppModel {
    let preferences: Preferences
    let access = AccessMonitor()
    let hyperKey: HyperKeyController
    let colorPicker: ColorPickerController
    let clipboard: ClipboardController
    let keepAwake = KeepAwakeController()
    let linkCleaner = LinkCleanerController()
    let menuBarIcon = KeepAwakeIcon()
    let windows = WindowController()
    let cleaning: CleaningController
    let pointerDrag = PointerDragController()
    let scroll = ScrollController()
    let liveActivity = LiveActivityController()

    @ObservationIgnored private let colorHotkey = GlobalHotkey(id: 1)
    @ObservationIgnored private let clipboardHotkey = GlobalHotkey(id: 2)
    @ObservationIgnored private let keepAwakeHotkey = GlobalHotkey(id: 3)
    @ObservationIgnored private let cleaningHotkey = GlobalHotkey(id: 100)
    /// One per `WindowAction`, numbered after the hotkeys above.
    @ObservationIgnored private let windowHotkeys = WindowAction.allCases.enumerated().map {
        (action: $0.element, hotkey: GlobalHotkey(id: UInt32(4 + $0.offset)))
    }

    @ObservationIgnored private lazy var settingsWindow: SettingsWindowController = {
        let controller = SettingsWindowController(model: self)
        controller.onVisibilityChange = { [weak self] open in
            self?.settingsOpen = open
            self?.applyDockVisibility()
        }
        return controller
    }()
    /// Settings gets a Dock icon while it's open, even when the app is menu-bar only.
    @ObservationIgnored private var settingsOpen = false

    var needsPermission: Bool {
        !access.isTrusted
            && (preferences.hyperEnabled || preferences.windowsEnabled || preferences.pointerDragEnabled
                || preferences.scrollConfiguration.isActive)
    }

    init(preferences: Preferences = Preferences()) {
        self.preferences = preferences
        hyperKey = HyperKeyController()
        colorPicker = ColorPickerController(preferences: preferences)
        clipboard = ClipboardController()
        cleaning = CleaningController(preferences: preferences, access: access)
    }

    func start() {
        colorHotkey.onPress = { [weak self] in self?.colorPicker.pick() }
        clipboardHotkey.onPress = { [weak self] in self?.clipboard.togglePanel() }
        keepAwakeHotkey.onPress = { [weak self] in self?.toggleKeepAwake() }
        cleaningHotkey.onPress = { [weak self] in self?.cleaning.start() }
        for (action, hotkey) in windowHotkeys {
            hotkey.onPress = { [weak self] in
                guard let self else { return }
                self.windows.perform(action, repeats: self.preferences.windowsRepeatAction)
            }
        }
        access.start()
        liveActivity.restoreAccess()
        keepAwake.watchPower()
        observe { [weak self] in self?.applyHyperKey() }
        observe { [weak self] in self?.applyPointerDrag() }
        observe { [weak self] in self?.applyScroll() }
        observe { [weak self] in self?.applyClipboard() }
        observe { [weak self] in self?.applyRetention() }
        observe { [weak self] in self?.applyLinkCleaner() }
        observe { [weak self] in self?.applyHotkeys() }
        observe { [weak self] in self?.applyDockVisibility() }
        observe { [weak self] in self?.applyKeepAwake() }
        observe { [weak self] in self?.applyMenuBarIcon() }
        if preferences.keepAwakeAtLaunch { keepAwake.start(preferences.keepAwakeDuration) }
    }

    func stop() {
        linkCleaner.stop()
        cleaning.stop()
        pointerDrag.apply(nil)
        scroll.apply(.off)
        hyperKey.stop()
        keepAwake.stop()
    }

    func toggleKeepAwake() {
        keepAwake.toggle(preferences.keepAwakeDuration)
    }

    func showSettings(tab: SettingsTab? = nil) {
        settingsWindow.show(tab: tab)
    }

    /// Runs `apply` now, and again whenever an observable value it read changes.
    private func observe(_ apply: @escaping @MainActor () -> Void) {
        withObservationTracking {
            apply()
        } onChange: { [weak self] in
            Task { @MainActor in self?.observe(apply) }
        }
    }

    private func applyHyperKey() {
        let configuration = HyperKeyConfiguration(
            source: preferences.hyperSource,
            modifiers: preferences.hyperModifiers,
            tapAction: preferences.hyperTapAction
        )
        // Without Accessibility the tap can't work, and remapping would leave the key dead.
        hyperKey.apply(preferences.hyperEnabled && access.isTrusted ? configuration : nil)
    }

    private func applyPointerDrag() {
        let configuration = preferences.pointerDragConfiguration
        let allowed = preferences.pointerDragEnabled && access.isTrusted && !cleaning.isLocked
        pointerDrag.apply(allowed ? configuration : nil)
    }

    private func applyScroll() {
        let allowed = access.isTrusted && !cleaning.isLocked
        scroll.apply(allowed ? preferences.scrollConfiguration : .off)
    }

    private func applyClipboard() {
        clipboard.disabledApps = Set(preferences.disabledApps)
        clipboard.setEnabled(preferences.clipboardEnabled)
    }

    private func applyLinkCleaner() {
        if preferences.cleansLinks { linkCleaner.start() } else { linkCleaner.stop() }
    }

    private func applyRetention() {
        clipboard.setRetention(preferences.clipboardRetention)
    }

    private func applyKeepAwake() {
        keepAwake.keepsScreenOn = preferences.keepsScreenOn
        keepAwake.stopsOnLowBattery = preferences.stopsOnLowBattery
    }

    private func applyMenuBarIcon() {
        menuBarIcon.update(
            isOn: keepAwake.isOn, length: keepAwake.length, endsAt: keepAwake.endsAt,
            colored: preferences.colorsMenuBarIcon)
    }

    private func applyHotkeys() {
        let recording = preferences.isRecordingShortcut
        colorHotkey.register(recording ? nil : preferences.colorShortcut)
        keepAwakeHotkey.register(recording ? nil : preferences.keepAwakeShortcut)
        cleaningHotkey.register(recording ? nil : preferences.cleaningShortcut)
        clipboardHotkey.register(recording || !preferences.clipboardEnabled ? nil : preferences.clipboardShortcut)
        let movesWindows = !recording && preferences.windowsEnabled && access.isTrusted
        for (action, hotkey) in windowHotkeys {
            hotkey.register(movesWindows ? preferences[windowShortcut: action] : nil)
        }
    }

    // MARK: Dock

    /// The app is an `LSUIElement`, so it starts without a Dock icon, except while Settings is
    /// open. Switching policy while Settings is open hides the window as the app deactivates, so
    /// bring it back.
    private func applyDockVisibility() {
        let policy: NSApplication.ActivationPolicy = preferences.appVisibility.showsDock || settingsOpen ? .regular : .accessory
        if NSApp.activationPolicy() != policy {
            NSApp.setActivationPolicy(policy)
            if settingsOpen {
                NSApp.activate()
                settingsWindow.window?.makeKeyAndOrderFront(nil)
            }
        }
        NSApp.dockTile.badgeLabel = policy == .regular && needsPermission ? "!" : nil
    }
}
