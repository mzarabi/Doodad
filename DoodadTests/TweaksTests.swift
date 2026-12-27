import CoreGraphics
import Testing
@testable import Doodad

struct TweaksTests {
    private func key(_ letter: String, repeating: Bool = false) -> TweakKey {
        TweakKey(keyCode: 0, character: letter, flags: .maskCommand, isRepeat: repeating)
    }

    private let delete = TweakKey(keyCode: TweakKey.deleteKeyCode, character: nil, flags: [])

    private func context(
        finder: Bool = true, pid: Int32 = 1, now: Double = 0, count: Int = 10, editing: Bool = false
    ) -> TweakContext {
        TweakContext(
            isFinder: finder, processID: pid, now: now, pasteboardChangeCount: count, isEditingText: { editing })
    }

    private let all = Set(Tweak.allCases)

    // MARK: Cut

    @Test func cuttingThenPastingMovesTheFiles() {
        var rules = TweakRules()
        #expect(rules.decide(key("x"), in: context(count: 10), enabled: all) == .cut)
        rules.settleCut(at: 11)
        #expect(rules.decide(key("v"), in: context(count: 11), enabled: all) == .moveHere)
    }

    @Test func pastingStraightAfterCuttingBeforeItSettlesStillMoves() {
        var rules = TweakRules()
        _ = rules.decide(key("x"), in: context(count: 10), enabled: all)
        #expect(rules.decide(key("v"), in: context(count: 11), enabled: all) == .moveHere)
    }

    @Test func aPasteOnlyMovesOnce() {
        var rules = TweakRules()
        _ = rules.decide(key("x"), in: context(count: 10), enabled: all)
        rules.settleCut(at: 11)
        _ = rules.decide(key("v"), in: context(count: 11), enabled: all)
        #expect(rules.decide(key("v"), in: context(count: 11), enabled: all) == .pass)
    }

    @Test func copyingSomethingElseCancelsTheCut() {
        var rules = TweakRules()
        _ = rules.decide(key("x"), in: context(count: 10), enabled: all)
        rules.settleCut(at: 11)
        #expect(rules.decide(key("v"), in: context(count: 12), enabled: all) == .pass)
    }

    @Test func cuttingWithNothingSelectedDoesNotMoveWhatWasCopiedBefore() {
        var rules = TweakRules()
        _ = rules.decide(key("x"), in: context(count: 10), enabled: all)
        rules.settleCut(at: 10)
        #expect(rules.decide(key("v"), in: context(count: 10), enabled: all) == .pass)
    }

    @Test func cuttingTextWhileRenamingIsLeftAlone() {
        var rules = TweakRules()
        #expect(rules.decide(key("x"), in: context(editing: true), enabled: all) == .pass)
        #expect(rules.cut == nil)
    }

    @Test func pastingTextWhileRenamingIsLeftAlone() {
        var rules = TweakRules()
        _ = rules.decide(key("x"), in: context(count: 10), enabled: all)
        rules.settleCut(at: 11)
        #expect(rules.decide(key("v"), in: context(count: 11, editing: true), enabled: all) == .pass)
    }

    @Test func cuttingOutsideFinderIsLeftAlone() {
        var rules = TweakRules()
        #expect(rules.decide(key("x"), in: context(finder: false), enabled: all) == .pass)
    }

    @Test func cuttingNeedsItsSwitch() {
        var rules = TweakRules()
        #expect(rules.decide(key("x"), in: context(), enabled: [.trashWithDelete]) == .pass)
    }

    @Test func otherModifiersAreNotACut() {
        var rules = TweakRules()
        let shifted = TweakKey(keyCode: 0, character: "x", flags: [.maskCommand, .maskShift])
        #expect(rules.decide(shifted, in: context(), enabled: all) == .pass)
    }

    // MARK: Trash

    @Test func deleteTrashesInFinder() {
        var rules = TweakRules()
        #expect(rules.decide(delete, in: context(), enabled: all) == .trash)
    }

    @Test func deleteIsLeftAloneWhileTypingOrOutsideFinderOrWithAModifier() {
        var rules = TweakRules()
        #expect(rules.decide(delete, in: context(editing: true), enabled: all) == .pass)
        #expect(rules.decide(delete, in: context(finder: false), enabled: all) == .pass)
        let option = TweakKey(keyCode: TweakKey.deleteKeyCode, character: nil, flags: .maskAlternate)
        #expect(rules.decide(option, in: context(), enabled: all) == .pass)
    }

    @Test func deleteDoesNotAskWhereTheFocusIsUnlessItMatters() {
        var rules = TweakRules()
        var asked = false
        let spy = TweakContext(
            isFinder: true, processID: 1, now: 0, pasteboardChangeCount: 0, isEditingText: { asked = true; return false })
        _ = rules.decide(key("a"), in: spy, enabled: all)
        #expect(!asked)
    }

    // MARK: Quit

    @Test func theFirstQuitAsksAndTheSecondQuits() {
        var rules = TweakRules()
        #expect(rules.decide(key("q"), in: context(finder: false, now: 0), enabled: all) == .askToQuit)
        #expect(rules.decide(key("q"), in: context(finder: false, now: 0.8), enabled: all) == .pass)
    }

    @Test func aLateSecondQuitAsksAgain() {
        var rules = TweakRules()
        _ = rules.decide(key("q"), in: context(finder: false, now: 0), enabled: all)
        #expect(rules.decide(key("q"), in: context(finder: false, now: 3), enabled: all) == .askToQuit)
    }

    @Test func holdingQuitDoesNotCountAsTwoPresses() {
        var rules = TweakRules()
        #expect(rules.decide(key("q"), in: context(finder: false, now: 0), enabled: all) == .askToQuit)
        #expect(rules.decide(key("q", repeating: true), in: context(finder: false, now: 0.5), enabled: all) == .swallow)
        #expect(rules.decide(key("q", repeating: true), in: context(finder: false, now: 2), enabled: all) == .swallow)
    }

    @Test func quittingADifferentAppAsksAgain() {
        var rules = TweakRules()
        _ = rules.decide(key("q"), in: context(finder: false, pid: 1, now: 0), enabled: all)
        #expect(rules.decide(key("q"), in: context(finder: false, pid: 2, now: 0.5), enabled: all) == .askToQuit)
    }

    @Test func quitIsLeftAloneForFinderAndOtherModifiers() {
        var rules = TweakRules()
        #expect(rules.decide(key("q"), in: context(finder: true), enabled: [.confirmQuit]) == .pass)
        let hyper = TweakKey(
            keyCode: 0, character: "q", flags: [.maskCommand, .maskControl, .maskAlternate, .maskShift])
        #expect(rules.decide(hyper, in: context(finder: false), enabled: all) == .pass)
    }

    // MARK: Storage

    @Test func tweaksSurviveARoundTripThroughRawValues() {
        #expect(Set(Tweak.allCases.compactMap { Tweak(rawValue: $0.rawValue) }) == Set(Tweak.allCases))
    }
}
