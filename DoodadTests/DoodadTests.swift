import CoreGraphics
import Foundation
import Testing
@testable import Doodad

struct HyperStateTests {
    @Test func loneTap() {
        var state = HyperState()
        state.press(at: 1, isRepeat: false)
        #expect(state.isHeld)
        let tapped11 = state.release(at: 1.1)
        #expect(tapped11)
        #expect(!state.isHeld)
    }

    @Test func usingAnotherKeyIsNotATap() {
        var state = HyperState()
        state.press(at: 1, isRepeat: false)
        state.use()
        let tapped11 = state.release(at: 1.1)
        #expect(!tapped11)
    }

    @Test func longHoldIsNotATap() {
        var state = HyperState()
        state.press(at: 1, isRepeat: false)
        state.press(at: 1.4, isRepeat: true)
        let tapped20 = state.release(at: 2)
        #expect(!tapped20)
    }

    @Test func releaseWithoutPressIsNotATap() {
        var state = HyperState()
        let tapped10 = state.release(at: 1)
        #expect(!tapped10)
        state.press(at: 2, isRepeat: false)
        state.reset()
        let tapped21 = state.release(at: 2.1)
        #expect(!tapped21)
    }
}

struct KeyMappingTests {
    let other = KeyMapping(source: 0x7_0000_0035, destination: 0x7_0000_0029)

    @Test func addingKeepsOtherMappings() {
        let new = KeyMapping.hyper(.capsLock)
        #expect(KeyMapping.merged([other], removing: nil, adding: new) == [other, new])
    }

    @Test func removingTakesOnlyOurs() {
        let ours = KeyMapping.hyper(.capsLock)
        #expect(KeyMapping.merged([other, ours], removing: ours, adding: nil) == [other])
    }

    @Test func changingKeyReplacesTheOldOne() {
        let old = KeyMapping.hyper(.capsLock), new = KeyMapping.hyper(.rightOption)
        #expect(KeyMapping.merged([old, other], removing: old, adding: new) == [other, new])
    }

    @Test func applyingTwiceDoesNotDuplicate() {
        let ours = KeyMapping.hyper(.function)
        #expect(KeyMapping.merged([ours], removing: ours, adding: ours) == [ours])
    }

    @Test func roundTripsThroughTheProperty() {
        let mapping = KeyMapping.hyper(.function)
        #expect(KeyMapping(dictionary: mapping.dictionary) == mapping)
    }

    @Test func flagsCombineTheChosenModifiers() {
        let configuration = HyperKeyConfiguration(source: .capsLock, modifiers: [.command, .shift], tapAction: .nothing)
        #expect(configuration.flags.contains(.maskCommand))
        #expect(configuration.flags.contains(.maskShift))
        #expect(!configuration.flags.contains(.maskControl))
    }
}

struct ColorFormatTests {
    @Test func formats() {
        let orange = PickedColor(red: 255, green: 122, blue: 61)
        #expect(ColorFormat.hex.string(for: orange) == "#FF7A3D")
        #expect(ColorFormat.rgb.string(for: orange) == "rgb(255, 122, 61)")
        #expect(ColorFormat.hsl.string(for: orange) == "hsl(19, 100%, 62%)")
    }

    @Test func graysHaveNoHue() {
        #expect(ColorFormat.hsl.string(for: PickedColor(red: 255, green: 255, blue: 255)) == "hsl(0, 0%, 100%)")
    }

    @Test func wideGamutValuesAreClipped() {
        #expect(PickedColor(red: 1.2, green: -0.1, blue: 0.5) == PickedColor(red: 255, green: 0, blue: 128))
    }

    @Test func recentsAreUniqueAndLimited() {
        let colors = (0..<10).map { PickedColor(red: $0, green: 0, blue: 0) }
        let again = PickedColor.recents(colors, adding: colors[5])
        #expect(again.first == colors[5])
        #expect(again.count == 10)
        #expect(PickedColor.recents(colors, adding: PickedColor(red: 99, green: 0, blue: 0)).last == colors[8])
    }
}

struct ClipboardTests {
    @Test func newestFirstWithoutDuplicates() {
        var history = ClipboardHistory()
        ["one", "two", "one"].forEach { history.add($0) }
        #expect(history.items.map(\.text) == ["one", "two"])
    }

    @Test func ignoresBlankAndHugeText() {
        var history = ClipboardHistory()
        history.add("  \n")
        history.add(String(repeating: "a", count: ClipboardHistory.maxLength + 1))
        #expect(history.items.isEmpty)
    }

    @Test func keepsAtMostTheLimit() {
        var history = ClipboardHistory()
        (0...ClipboardHistory.limit).forEach { history.add("item \($0)") }
        #expect(history.items.count == ClipboardHistory.limit)
        #expect(history.items.last?.text == "item 1")
    }

    @Test func skipsPasswords() {
        #expect(!ClipboardHistory.shouldRecord(types: ["public.utf8-plain-text", "org.nspasteboard.ConcealedType"]))
        #expect(ClipboardHistory.shouldRecord(types: ["public.utf8-plain-text"]))
    }

    @Test func savesToAPrivateFile() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ClipboardStore(url: folder.appending(path: "clipboard.json"))
        let items = [ClipboardItem(text: "hello")]
        try store.save(items)
        #expect(store.load() == items)
        let permissions = try FileManager.default.attributesOfItem(atPath: store.url.path)[.posixPermissions] as? Int
        #expect(permissions == 0o600)
    }
}

@MainActor
struct SettingsTests {
    @Test func searchFindsTabs() {
        #expect(SettingsTab.hyperKey.matches("caps"))
        #expect(SettingsTab.colorPicker.matches("hex"))
        #expect(!SettingsTab.general.matches("hex"))
    }

    @Test func preferencesPersist() throws {
        let suite = "DoodadTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = Preferences(defaults: defaults)
        #expect(!first.hyperEnabled && !first.clipboardEnabled)
        first.hyperModifiers = [.command]
        first.hyperSource = .rightOption
        first.colorShortcut = .controlOptionCommand(keyCode: 0, label: "A")
        let second = Preferences(defaults: defaults)
        #expect(second.hyperModifiers == [.command])
        #expect(second.hyperSource == .rightOption)
        #expect(second.colorShortcut.displayString == "⌃⌥⌘A")
    }
}
