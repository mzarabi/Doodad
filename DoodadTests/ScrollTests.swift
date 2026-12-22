import CoreGraphics
import Testing
@testable import Doodad

struct ScrollTests {
    private let deltas = ScrollDeltas(
        lineVertical: 3, lineHorizontal: -1,
        pointVertical: 30, pointHorizontal: -10,
        fixedVertical: 3.5, fixedHorizontal: -1.25)

    @Test func negatingTurnsEveryAxisAndUnitAround() {
        #expect(deltas.negated == ScrollDeltas(
            lineVertical: -3, lineHorizontal: 1,
            pointVertical: -30, pointHorizontal: 10,
            fixedVertical: -3.5, fixedHorizontal: 1.25))
    }

    @Test func negatingNoMovementIsNoMovement() {
        let still = ScrollDeltas(
            lineVertical: 0, lineHorizontal: 0, pointVertical: 0, pointHorizontal: 0,
            fixedVertical: 0, fixedHorizontal: 0)
        #expect(still.negated == still)
    }

    @Test func onlyNotchedEventsWithoutPhasesCountAsAWheel() {
        #expect(ScrollTransform.isWheel(continuous: false, scrollPhase: 0, momentumPhase: 0))
        #expect(!ScrollTransform.isWheel(continuous: true, scrollPhase: 0, momentumPhase: 0))
        #expect(!ScrollTransform.isWheel(continuous: false, scrollPhase: 2, momentumPhase: 0))
        #expect(!ScrollTransform.isWheel(continuous: false, scrollPhase: 0, momentumPhase: 1))
    }

    @Test func oneHeldKeyPicksItsActionIfSwitchedOn() {
        let all = ScrollConfiguration(reverse: false, precise: true, swift: true, zoom: true)
        #expect(ScrollTransform.modifier(for: .maskAlternate, in: all) == .precise)
        #expect(ScrollTransform.modifier(for: .maskControl, in: all) == .swift)
        #expect(ScrollTransform.modifier(for: .maskCommand, in: all) == .zoom)
        #expect(ScrollTransform.modifier(for: .maskAlternate, in: .off) == nil)
    }

    @Test func noKeySeveralKeysOrAnUnusedKeyDoNothing() {
        let all = ScrollConfiguration(reverse: false, precise: true, swift: true, zoom: true)
        let hyper: CGEventFlags = [.maskCommand, .maskControl, .maskAlternate, .maskShift]
        #expect(ScrollTransform.modifier(for: [], in: all) == nil)
        #expect(ScrollTransform.modifier(for: hyper, in: all) == nil)
        #expect(ScrollTransform.modifier(for: [.maskCommand, .maskAlternate], in: all) == nil)
        #expect(ScrollTransform.modifier(for: .maskShift, in: all) == nil)
    }

    @Test func otherFlagsAreIgnoredWhenPickingTheKey() {
        let config = ScrollConfiguration(reverse: false, precise: true, swift: false, zoom: false)
        #expect(ScrollTransform.modifier(for: [.maskAlternate, .maskNonCoalesced], in: config) == .precise)
    }

    @Test func scalingKeepsDirectionAndAtLeastOneLine() {
        let slow = ScrollTransform.scaled(deltas, by: 0.25)
        #expect(slow.lineVertical == 1)
        #expect(slow.lineHorizontal == -1)
        #expect(slow.pointVertical == 8)
        #expect(slow.fixedVertical == 0.875)
        let fast = ScrollTransform.scaled(deltas, by: 4)
        #expect(fast.lineVertical == 12)
        #expect(fast.lineHorizontal == -4)
        #expect(fast.pointHorizontal == -40)
    }

    @Test func scalingLeavesNoMovementAlone() {
        let still = ScrollDeltas(
            lineVertical: 0, lineHorizontal: 0, pointVertical: 0, pointHorizontal: 0,
            fixedVertical: 0, fixedHorizontal: 0)
        #expect(ScrollTransform.scaled(still, by: 0.25) == still)
    }

    @Test func aConfigurationIsActiveWhenAnythingIsOn() {
        #expect(!ScrollConfiguration.off.isActive)
        #expect(ScrollConfiguration(zoom: true).isActive)
        #expect(ScrollConfiguration(reverse: true).isActive)
    }

    @Test func zoomKeysFollowTheKeyboardLayout() {
        let us: [CGKeyCode: String] = [24: "=", 27: "-", 29: "0"]
        #expect(ZoomKeys.find { us[$0] } == ZoomKeys(zoomIn: 24, zoomOut: 27))
        // Swedish: + is where US has -, and - is where US has /.
        let swedish: [CGKeyCode: String] = [24: "´", 27: "+", 44: "-"]
        #expect(ZoomKeys.find { swedish[$0] } == ZoomKeys(zoomIn: 27, zoomOut: 44))
    }

    @Test func zoomKeysNeedBothAPlusAndAMinus() {
        #expect(ZoomKeys.find { _ in nil } == nil)
        #expect(ZoomKeys.find { $0 == 27 ? "-" : nil } == nil)
    }

    @Test func theNumberPadIsNotUsedForZoom() {
        let layout: [CGKeyCode: String] = [69: "+", 78: "-", 30: "="]
        #expect(ZoomKeys.find { layout[$0] } == nil)
    }

    @Test func linesGiveEveryNotchTheSameDistanceInEveryUnit() {
        let result = ScrollTransform.fixed(deltas, to: .lines(4))
        #expect(result.lineVertical == 4)
        #expect(result.pointVertical == 40)
        #expect(result.fixedVertical == 4)
        // The horizontal movement was to the left, and stays that way.
        #expect(result.lineHorizontal == -4)
        #expect(result.pointHorizontal == -40)
        #expect(result.fixedHorizontal == -4)
    }

    @Test func pixelsSetThePointsAndKeepAtLeastOneLine() {
        let result = ScrollTransform.fixed(deltas, to: .pixels(60))
        #expect(result.pointVertical == 60)
        #expect(result.lineVertical == 6)
        #expect(result.fixedVertical == 6)
        let small = ScrollTransform.fixed(deltas, to: .pixels(10))
        #expect(small.lineVertical == 1)
        #expect(small.pointHorizontal == -10)
    }

    @Test func aFastSpinMovesNoFartherPerEventThanASlowOne() {
        let fast = ScrollDeltas(
            lineVertical: 9, lineHorizontal: 0, pointVertical: 90, pointHorizontal: 0,
            fixedVertical: 9, fixedHorizontal: 0)
        #expect(ScrollTransform.fixed(fast, to: .lines(3)).lineVertical == 3)
    }

    @Test func anAxisWithNoWholeLineIsLeftAlone() {
        let tiny = ScrollDeltas(
            lineVertical: 0, lineHorizontal: 0, pointVertical: 3, pointHorizontal: 0,
            fixedVertical: 0.3, fixedHorizontal: 0)
        #expect(ScrollTransform.fixed(tiny, to: .lines(5)) == tiny)
    }

    @Test func systemDistanceChangesNothing() {
        #expect(ScrollTransform.fixed(deltas, to: .system) == deltas)
    }

    @Test func aDistanceAloneMakesTheConfigurationActive() {
        #expect(ScrollConfiguration(distance: .lines(3)).isActive)
        #expect(!ScrollConfiguration(distance: .system).isActive)
    }

    @Test func zoomStepsFollowTheNotchAndItsDirection() {
        func steps(_ line: Int64) -> Int {
            ScrollTransform.zoomSteps(ScrollDeltas(
                lineVertical: line, lineHorizontal: 0, pointVertical: 0, pointHorizontal: 0,
                fixedVertical: 0, fixedHorizontal: 0))
        }
        #expect(steps(1) == 1)
        #expect(steps(-1) == -1)
        #expect(steps(3) == 3)
        #expect(steps(9) == 5)
        #expect(steps(-9) == -5)
        #expect(steps(0) == 0)
    }

    @Test func zoomMustReadTheOriginalMovementNotTheFixedDistance() {
        let notch = ScrollDeltas(
            lineVertical: 1, lineHorizontal: 0, pointVertical: 10, pointHorizontal: 0,
            fixedVertical: 1, fixedHorizontal: 0)
        #expect(ScrollTransform.zoomSteps(notch) == 1)
        // Once the distance is applied the notch is ten lines, which would zoom five steps.
        #expect(ScrollTransform.zoomSteps(ScrollTransform.fixed(notch, to: .lines(10))) == 5)
    }

    @Test func onlyPixelsAreSentAsContinuousEvents() {
        #expect(ScrollDistance.pixels(60).continuous == true)
        #expect(ScrollDistance.lines(3).continuous == false)
        #expect(ScrollDistance.system.continuous == nil)
    }
}
