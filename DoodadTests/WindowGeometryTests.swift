import CoreGraphics
import Foundation
import Testing
@testable import Doodad

struct WindowGeometryTests {
    /// A primary screen's visible area: odd-sized, below a menu bar.
    let screen = CGRect(x: 0, y: 25, width: 1001, height: 775)
    let window = CGRect(x: 100, y: 100, width: 400, height: 300)

    @Test(arguments: [
        (WindowAction.leftHalf, CGRect(x: 0, y: 25, width: 500, height: 775)),
        (.rightHalf, CGRect(x: 500, y: 25, width: 501, height: 775)),
        (.topHalf, CGRect(x: 0, y: 25, width: 1001, height: 387)),
        (.bottomHalf, CGRect(x: 0, y: 412, width: 1001, height: 388)),
        (.topLeft, CGRect(x: 0, y: 25, width: 500, height: 387)),
        (.topRight, CGRect(x: 500, y: 25, width: 501, height: 387)),
        (.bottomLeft, CGRect(x: 0, y: 412, width: 500, height: 388)),
        (.bottomRight, CGRect(x: 500, y: 412, width: 501, height: 388)),
        (.maximize, CGRect(x: 0, y: 25, width: 1001, height: 775)),
        (.almostMaximize, CGRect(x: 50, y: 64, width: 901, height: 698)),
        (.center, CGRect(x: 301, y: 263, width: 400, height: 300)),
    ])
    func places(action: WindowAction, expected: CGRect) {
        #expect(WindowGeometry.target(action, window: window, screens: [screen]) == expected)
    }

    @Test(arguments: [
        (WindowAction.leftHalf, 1, CGRect(x: 0, y: 25, width: 667, height: 775)),
        (.leftHalf, 2, CGRect(x: 0, y: 25, width: 333, height: 775)),
        (.rightHalf, 1, CGRect(x: 333, y: 25, width: 668, height: 775)),
        (.rightHalf, 2, CGRect(x: 667, y: 25, width: 334, height: 775)),
        (.topHalf, 1, CGRect(x: 0, y: 25, width: 1001, height: 516)),
        (.bottomHalf, 2, CGRect(x: 0, y: 541, width: 1001, height: 259)),
        (.bottomRight, 1, CGRect(x: 333, y: 412, width: 668, height: 388)),
    ])
    func cycledSizes(action: WindowAction, step: Int, expected: CGRect) {
        #expect(WindowGeometry.target(action, window: window, screens: [screen], step: step, repeats: .cycleThirds) == expected)
    }

    @Test func cyclingAdvancesOnlyWhileTheSameKeyIsRepeated() {
        func step(_ action: WindowAction, _ frame: CGRect, after step: Int) -> Int {
            WindowGeometry.step(
                for: action, window: frame, after: .init(action: .leftHalf, step: step, frame: window), repeats: .cycleThirds)
        }
        #expect(WindowGeometry.step(for: .leftHalf, window: window, after: nil, repeats: .cycleThirds) == 0)
        #expect(step(.leftHalf, window, after: 0) == 1)
        #expect(step(.leftHalf, window, after: 2) == 0)
        #expect(step(.rightHalf, window, after: 0) == 0)
        #expect(step(.leftHalf, window.offsetBy(dx: 40, dy: 0), after: 0) == 0)
    }

    @Test func centeringShrinksAnOversizedWindow() {
        let huge = CGRect(x: 0, y: 0, width: 3000, height: 2000)
        #expect(WindowGeometry.target(.center, window: huge, screens: [screen]) == screen)
    }

    @Test func flipsFromAppKitCoordinates() {
        // A screen above the primary one has a negative y from the top-left.
        let above = CGRect(x: 0, y: 800, width: 1000, height: 600)
        #expect(WindowGeometry.flipped(above, primaryHeight: 800) == CGRect(x: 0, y: -600, width: 1000, height: 600))
        let below = CGRect(x: 0, y: -600, width: 1000, height: 600)
        #expect(WindowGeometry.flipped(below, primaryHeight: 800) == CGRect(x: 0, y: 800, width: 1000, height: 600))
    }

    @Test(arguments: [
        CGPoint(x: -2000, y: 0), CGPoint(x: 1001, y: 0), CGPoint(x: 0, y: -1200), CGPoint(x: 0, y: 800),
    ])
    func worksOnASecondScreenOnAnySide(origin: CGPoint) {
        let second = CGRect(origin: origin, size: CGSize(width: 2000, height: 1200))
        let there = CGRect(x: origin.x + 200, y: origin.y + 120, width: 800, height: 600)
        let screens = [screen, second]
        #expect(WindowGeometry.screenIndex(of: there, in: screens) == 1)
        #expect(
            WindowGeometry.target(.rightHalf, window: there, screens: screens)
                == CGRect(x: origin.x + 1000, y: origin.y, width: 1000, height: 1200))
    }

    @Test func picksTheScreenShowingMostOfTheWindow() {
        let screens = [screen, CGRect(x: 1001, y: 0, width: 1000, height: 800)]
        #expect(WindowGeometry.screenIndex(of: CGRect(x: 900, y: 100, width: 400, height: 300), in: screens) == 1)
        #expect(WindowGeometry.screenIndex(of: CGRect(x: 9000, y: 9000, width: 10, height: 10), in: screens) == 0)
    }

    @Test func theSmallerCycleEndsAtAQuarter() {
        let width = { (step: Int) in
            WindowGeometry.target(.leftHalf, window: window, screens: [screen], step: step, repeats: .cycleQuarters)?.width
        }
        #expect(width(2) == (screen.width / 4).rounded(.down))
    }

    @Test func hoppingLandsOnTheNearSideOfTheNextScreen() {
        let other = screen.offsetBy(dx: screen.width, dy: 0)
        let screens = [other, screen]
        let right = WindowGeometry.hop(.rightHalf, window: window, screens: screens)
        #expect(right?.action == .leftHalf)
        #expect(right?.target == WindowGeometry.target(.leftHalf, window: window, screens: [other]))
        let left = WindowGeometry.hop(.leftHalf, window: window, screens: screens)
        #expect(left?.target == WindowGeometry.target(.rightHalf, window: window, screens: [other]))
        #expect(WindowGeometry.hop(.topHalf, window: window, screens: screens) == nil)
        #expect(WindowGeometry.hop(.leftHalf, window: window, screens: [screen]) == nil)
    }

    @MainActor @Test func theOldCycleSwitchCarriesOver() throws {
        let defaults = try #require(UserDefaults(suiteName: "RepeatActionTests"))
        defaults.removePersistentDomain(forName: "RepeatActionTests")
        #expect(Preferences(defaults: defaults).windowsRepeatAction == .nothing)
        defaults.set(true, forKey: "windowsCycleSizes")
        #expect(Preferences(defaults: defaults).windowsRepeatAction == .cycleThirds)
    }

    @Test func nextDisplayKeepsProportionsAndCycles() throws {
        let screens = [
            CGRect(x: 0, y: 0, width: 1000, height: 800),
            CGRect(x: -2000, y: -100, width: 2000, height: 1200),
        ]
        let start = CGRect(x: 500, y: 200, width: 500, height: 400)
        let there = try #require(WindowGeometry.target(.nextDisplay, window: start, screens: screens))
        #expect(there == CGRect(x: -1000, y: 200, width: 1000, height: 600))
        #expect(WindowGeometry.target(.nextDisplay, window: there, screens: screens) == start)
    }

    @Test func displaysGoLeftToRightAndLoop() {
        let middle = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let left = CGRect(x: -1000, y: 0, width: 1000, height: 800)
        let right = CGRect(x: 1000, y: 0, width: 1000, height: 800)
        // Listed as macOS might: the primary first, then in no particular order.
        let screens = [middle, right, left]
        func move(_ action: WindowAction, from screen: CGRect) -> CGRect? {
            WindowGeometry.target(action, window: screen, screens: screens)
        }
        #expect(move(.nextDisplay, from: middle) == right)
        #expect(move(.nextDisplay, from: right) == left)
        #expect(move(.previousDisplay, from: middle) == left)
        #expect(move(.previousDisplay, from: left) == right)
    }

    @Test func nextDisplayNeedsASecondScreen() {
        #expect(WindowGeometry.target(.nextDisplay, window: window, screens: [screen]) == nil)
        #expect(WindowGeometry.target(.previousDisplay, window: window, screens: [screen]) == nil)
        #expect(WindowGeometry.target(.maximize, window: window, screens: []) == nil)
    }

    @Test func nudgesAnOverhangingWindowBack() {
        let wide = CGRect(x: 500, y: 25, width: 700, height: 775)
        #expect(WindowGeometry.nudged(wide, into: screen).origin == CGPoint(x: 301, y: 25))
        let tooWide = CGRect(x: 500, y: 25, width: 1200, height: 775)
        #expect(WindowGeometry.nudged(tooWide, into: screen).origin == CGPoint(x: 0, y: 25))
    }
}

@MainActor
struct WindowPreferencesTests {
    @Test func defaultShortcutsAreValidAndDistinct() throws {
        let suite = "WindowPreferencesTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let shortcuts = Preferences(defaults: defaults).allShortcuts
        #expect(shortcuts.allSatisfy { $0.isValid })
        #expect(Set(shortcuts.map { "\($0.keyCode)-\($0.modifiers)" }).count == shortcuts.count)
    }

    @Test func clashesAreRefusedEvenWhenOneIsAlreadySaved() throws {
        let suite = "WindowPreferencesTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        let center = WindowAction.center.defaultShortcut
        #expect(!preferences.isShortcutTaken(center, replacing: center))
        #expect(preferences.isShortcutTaken(center, replacing: preferences.colorShortcut))
        preferences.colorShortcut = center
        #expect(preferences.isShortcutTaken(center, replacing: center))
    }

    @Test func aClearedShortcutStaysCleared() throws {
        let suite = "WindowPreferencesTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = Preferences(defaults: defaults)
        first[windowShortcut: .center] = .none
        first.colorShortcut = .none
        let second = Preferences(defaults: defaults)
        #expect(second[windowShortcut: .center] == .none)
        #expect(second.colorShortcut == .none)
        #expect(second.colorShortcut.displayString == "None")
        #expect(!second.isShortcutTaken(WindowAction.center.defaultShortcut, replacing: .none))
    }

    @Test func savedShortcutsAreKeptAndMissingOnesFilledIn() throws {
        let suite = "WindowPreferencesTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let custom = Shortcut.controlOptionCommand(keyCode: 0, label: "A")
        defaults.set(try JSONEncoder().encode(["center": custom, "gone": custom]), forKey: "windowShortcuts")
        let first = Preferences(defaults: defaults)
        #expect(!first.windowsEnabled)
        #expect(first[windowShortcut: .center] == custom)
        #expect(first[windowShortcut: .maximize] == WindowAction.maximize.defaultShortcut)
        first.windowsEnabled = true
        first[windowShortcut: .maximize] = .controlOptionCommand(keyCode: 1, label: "S")
        let second = Preferences(defaults: defaults)
        #expect(second.windowsEnabled)
        #expect(second[windowShortcut: .maximize].displayString == "⌃⌥⌘S")
    }
}

struct PointerDragTests {
    let configuration = PointerDragConfiguration(
        move: [.command, .shift], resize: [.option, .shift], resizeMode: .classic)
    let moveKeys: CGEventFlags = [.maskCommand, .maskShift]
    let window = CGRect(x: 100, y: 100, width: 400, height: 300)

    @Test func modifiersMustMatchExactly() {
        #expect(configuration.mode(for: moveKeys) == .move)
        #expect(configuration.mode(for: [.maskCommand, .maskShift, .maskAlphaShift, .maskNonCoalesced]) == .move)
        #expect(configuration.mode(for: [.maskAlternate, .maskShift]) == .resize)
        #expect(configuration.mode(for: [.maskCommand, .maskShift, .maskAlternate, .maskControl]) == nil)
        #expect(configuration.mode(for: .maskCommand) == nil)
    }

    @Test func holdingKeysDoesNothingUntilThePointerMoves() {
        var state = PointerDragState()
        let held = state.handle(.flags, flags: moveKeys, at: .zero, with: configuration)
        #expect(held == nil)
        let moved = state.handle(.move, flags: moveKeys, at: .zero, with: configuration)
        #expect(moved?.mode == .move)
    }

    @Test func releasingStartsANewSession() {
        var state = PointerDragState()
        let first = state.handle(.move, flags: moveKeys, at: .zero, with: configuration)
        _ = state.handle(.flags, flags: [], at: .zero, with: configuration)
        let second = state.handle(.move, flags: moveKeys, at: .zero, with: configuration)
        #expect(first?.session != second?.session)
    }

    @Test func aShortcutStopsItUntilTheKeysAreReleased() {
        var state = PointerDragState()
        _ = state.handle(.key, flags: moveKeys, at: .zero, with: configuration)
        let blocked = state.handle(.move, flags: moveKeys, at: .zero, with: configuration)
        #expect(blocked == nil)
        _ = state.handle(.flags, flags: [], at: .zero, with: configuration)
        let again = state.handle(.move, flags: moveKeys, at: .zero, with: configuration)
        #expect(again != nil)
    }

    @Test func selectingWithArrowsBlocksIt() {
        var state = PointerDragState()
        _ = state.handle(.key, flags: [.maskCommand, .maskShift, .maskSecondaryFn], at: .zero, with: configuration)
        let moved = state.handle(.move, flags: moveKeys, at: .zero, with: configuration)
        #expect(moved == nil)
    }

    @Test func movingFollowsThePointer() {
        let drag = DragGeometry(start: window, grab: CGPoint(x: 150, y: 120), resizeMode: .classic)
        #expect(drag.moved(to: CGPoint(x: 170, y: 90)) == CGPoint(x: 120, y: 70))
    }

    @Test func classicResizingKeepsTheTopLeft() {
        let drag = DragGeometry(start: window, grab: CGPoint(x: 150, y: 120), resizeMode: .classic)
        #expect(drag.resized(to: CGPoint(x: 200, y: 140)) == CGRect(x: 100, y: 100, width: 450, height: 320))
        #expect(drag.resized(to: CGPoint(x: -900, y: -900)).size == CGSize(width: 100, height: 100))
    }

    @Test(arguments: [
        (CGPoint(x: 150, y: 150), CGPoint(x: 500, y: 400)),
        (CGPoint(x: 450, y: 150), CGPoint(x: 100, y: 400)),
        (CGPoint(x: 150, y: 350), CGPoint(x: 500, y: 100)),
        (CGPoint(x: 450, y: 350), CGPoint(x: 100, y: 100)),
    ])
    func closestCornerKeepsTheOppositeOne(grab: CGPoint, fixed: CGPoint) {
        let drag = DragGeometry(start: window, grab: grab, resizeMode: .closestCorner)
        let frame = drag.resized(to: CGPoint(x: grab.x + 30, y: grab.y + 20))
        #expect([frame.minX, frame.maxX].contains(fixed.x))
        #expect([frame.minY, frame.maxY].contains(fixed.y))
    }

    @MainActor @Test func modifierChoicesStayDistinctAndNotEmpty() throws {
        let defaults = try #require(UserDefaults(suiteName: "PointerDragTests"))
        defaults.removePersistentDomain(forName: "PointerDragTests")
        let preferences = Preferences(defaults: defaults)
        preferences.toggle(.command, for: .move)
        preferences.toggle(.shift, for: .move)
        #expect(preferences.pointerMoveModifiers == [.shift])
        preferences.toggle(.option, for: .move)
        #expect(preferences.pointerMoveModifiers == [.shift])
        #expect(Preferences(defaults: defaults).pointerMoveModifiers == [.shift])
    }
}
