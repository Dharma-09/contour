import XCTest
@testable import ContourCore

final class RecognizerTests: XCTestCase {
    /// Play a path of one finger, one frame per point, 10 ms apart.
    private func drag(_ r: inout Recognizer, id: Int = 1, from: (Double, Double), to: (Double, Double),
                      steps: Int = 20, start: Double = 0) -> [GestureEvent] {
        var events: [GestureEvent] = []
        for i in 0...steps {
            let f = Double(i) / Double(steps)
            let t = Touch(id: id, x: from.0 + (to.0 - from.0) * f, y: from.1 + (to.1 - from.1) * f)
            events += r.process(touches: [t], time: start + Double(i) * 0.01)
        }
        events += r.process(touches: [], time: start + Double(steps + 1) * 0.01)
        return events
    }

    private func total(_ events: [GestureEvent], _ edge: Edge) -> Double {
        events.reduce(0) { acc, e in
            if case let .slideMoved(e2, d) = e, e2 == edge { return acc + d }
            return acc
        }
    }

    func testSlideUpRightEdgeIsPositive() {
        var r = Recognizer()
        let events = drag(&r, from: (0.97, 0.3), to: (0.97, 0.7))
        XCTAssertEqual(events.first, .slideBegan(.right))
        XCTAssertEqual(events.last, .slideEnded(.right))
        XCTAssertEqual(total(events, .right), 0.4, accuracy: 1e-9)
    }

    func testSlideLeftAlongBottomIsNegative() {
        var r = Recognizer()
        let events = drag(&r, from: (0.7, 0.03), to: (0.3, 0.03))
        XCTAssertEqual(events.first, .slideBegan(.bottom))
        XCTAssertEqual(total(events, .bottom), -0.4, accuracy: 1e-9)
    }

    func testMovingInwardFromEdgeIsNormalPointerUse() {
        var r = Recognizer()
        let events = drag(&r, from: (0.02, 0.5), to: (0.5, 0.52))
        XCTAssertTrue(events.isEmpty, "\(events)")
    }

    func testTouchInMiddleDoesNothing() {
        var r = Recognizer()
        XCTAssertTrue(drag(&r, from: (0.5, 0.5), to: (0.5, 0.9)).isEmpty)
    }

    func testSecondFingerEndsSlide() {
        var r = Recognizer()
        _ = r.process(touches: [Touch(id: 1, x: 0.97, y: 0.3)], time: 0)
        _ = r.process(touches: [Touch(id: 1, x: 0.97, y: 0.4)], time: 0.01)
        let events = r.process(touches: [Touch(id: 1, x: 0.97, y: 0.41), Touch(id: 2, x: 0.5, y: 0.5)], time: 0.02)
        XCTAssertEqual(events, [.slideEnded(.right)])
        // Nothing more until every finger lifts.
        XCTAssertTrue(r.process(touches: [Touch(id: 1, x: 0.97, y: 0.6)], time: 0.03).isEmpty)
    }

    func testCornerDoubleTap() {
        var r = Recognizer()
        var events: [GestureEvent] = []
        events += r.process(touches: [Touch(id: 1, x: 0.97, y: 0.97)], time: 0)
        events += r.process(touches: [], time: 0.08)
        events += r.process(touches: [Touch(id: 2, x: 0.96, y: 0.96)], time: 0.2)
        events += r.process(touches: [], time: 0.28)
        XCTAssertTrue(events.contains(.cornerDoubleTap(.topRight)), "\(events)")
    }

    func testSlowSecondTapIsNotDoubleTap() {
        var r = Recognizer()
        var events: [GestureEvent] = []
        events += r.process(touches: [Touch(id: 1, x: 0.03, y: 0.03)], time: 0)
        events += r.process(touches: [], time: 0.08)
        events += r.process(touches: [Touch(id: 2, x: 0.03, y: 0.03)], time: 1.0)
        events += r.process(touches: [], time: 1.08)
        XCTAssertFalse(events.contains(.cornerDoubleTap(.bottomLeft)))
    }

    func testSlideStartingInCornerBecomesEdgeSlide() {
        var r = Recognizer()
        let events = drag(&r, from: (0.97, 0.95), to: (0.97, 0.5))
        XCTAssertTrue(events.contains(.slideBegan(.right)), "\(events)")
        XCTAssertLessThan(total(events, .right), -0.3)
    }

    func testThreeFingerTap() {
        var r = Recognizer()
        let fingers = [Touch(id: 1, x: 0.4, y: 0.5), Touch(id: 2, x: 0.5, y: 0.52), Touch(id: 3, x: 0.6, y: 0.5)]
        var events = r.process(touches: fingers, time: 0)
        events += r.process(touches: fingers, time: 0.05)
        events += r.process(touches: [], time: 0.12)
        XCTAssertEqual(events, [.multiFingerTap(fingers: 3)])
    }

    func testFourFingerTap() {
        var r = Recognizer()
        let fingers = (1...4).map { Touch(id: $0, x: 0.2 + Double($0) * 0.1, y: 0.5) }
        var events = r.process(touches: Array(fingers.prefix(2)), time: 0)
        events += r.process(touches: fingers, time: 0.03)
        events += r.process(touches: [], time: 0.15)
        XCTAssertEqual(events, [.multiFingerTap(fingers: 4)])
    }

    func testThreeFingerSwipeIsNotATap() {
        var r = Recognizer()
        var events: [GestureEvent] = []
        for i in 0...10 {
            let dx = Double(i) * 0.03
            events += r.process(touches: (1...3).map { Touch(id: $0, x: 0.3 + Double($0) * 0.1 + dx, y: 0.5) },
                                time: Double(i) * 0.01)
        }
        events += r.process(touches: [], time: 0.12)
        XCTAssertTrue(events.isEmpty, "\(events)")
    }

    func testLongThreeFingerPressIsNotATap() {
        var r = Recognizer()
        let fingers = (1...3).map { Touch(id: $0, x: 0.3 + Double($0) * 0.1, y: 0.5) }
        _ = r.process(touches: fingers, time: 0)
        XCTAssertTrue(r.process(touches: [], time: 0.8).isEmpty)
    }

    func testStepAccumulator() {
        var acc = StepAccumulator()
        XCTAssertEqual(acc.add(0.05, stepSize: 0.02), 2)
        XCTAssertEqual(acc.add(0.008, stepSize: 0.02), 0)  // 0.018 pending
        XCTAssertEqual(acc.add(0.004, stepSize: 0.02), 1)  // 0.022 -> one step, 0.002 left
        XCTAssertEqual(acc.add(-0.07, stepSize: 0.02), -3)
        XCTAssertEqual(acc.add(1, stepSize: .infinity), 0)
    }

    func testPerAppProfileOverridesEverywhere() throws {
        var s = ContourSettings()
        s.apps = [AppProfile(bundleID: "com.example.player", name: "Player", profile: Profile(edges: [.bottom: .seek]))]
        XCTAssertEqual(s.slideAction(for: .bottom, bundleID: "com.example.player"), .seek)
        XCTAssertEqual(s.slideAction(for: .right, bundleID: "com.example.player"), .volume)
        XCTAssertEqual(s.slideAction(for: .bottom, bundleID: "com.other"), .trackSkip)
        XCTAssertEqual(s.slideAction(for: .bottom, bundleID: nil), .trackSkip)
    }

    func testSettingsRoundTripAsReadableJSON() throws {
        let s = ContourSettings()
        let data = try JSONEncoder().encode(s)
        let json = String(decoding: data, as: UTF8.self)
        XCTAssertTrue(json.contains("\"right\":\"volume\""), json)
        XCTAssertEqual(try JSONDecoder().decode(ContourSettings.self, from: data), s)
    }

    func testSetsKeepTheOwnSetup() {
        var s = ContourSettings()
        XCTAssertEqual(s.activeSet, .standard)
        s.everywhere.edges[.left] = .tabs
        let own = s.everywhere
        XCTAssertNil(s.activeSet)
        s.use(.video)
        XCTAssertEqual(s.activeSet, .video)
        s.use(.music)
        XCTAssertEqual(s.ownSetup, own, "a second set doesn't replace the kept setup")
        s.restoreOwnSetup()
        XCTAssertEqual(s.everywhere, own)
        XCTAssertNil(s.ownSetup)
    }

    func testSetsAreAllDifferentAndComplete() {
        for set in EdgeSet.allCases {
            XCTAssertEqual(set.profile.edges.count, 4, set.title)
            XCTAssertEqual(set.profile.corners.count, 4, set.title)
            XCTAssertEqual(EdgeSet.allCases.filter { $0.profile == set.profile }, [set])
        }
    }

    func testOlderSettingsStillOpen() throws {
        let old = #"{"everywhere":{"edges":{"right":"volume"},"corners":{}},"haptics":false}"#
        let s = try JSONDecoder().decode(ContourSettings.self, from: Data(old.utf8))
        XCTAssertFalse(s.haptics)
        XCTAssertTrue(s.smartSpeed)
        XCTAssertNil(s.ownSetup)
    }

    func testSmartSpeed() {
        XCTAssertEqual(SmartSpeed.boost(0.002, seconds: 0.01), 0.002, accuracy: 1e-12, "slow stays exact")
        XCTAssertEqual(SmartSpeed.boost(0.04, seconds: 0.01), 0.1, accuracy: 1e-9)
        XCTAssertEqual(SmartSpeed.boost(-0.04, seconds: 0.01), -0.1, accuracy: 1e-9)
    }

    // MARK: - Accidental touch protection

    private func protected() -> Recognizer {
        var c = RecognizerConfig()
        c.tapBeforeSlide = true
        return Recognizer(config: c)
    }

    private func tap(_ r: inout Recognizer, at p: (Double, Double), time: Double) {
        _ = r.process(touches: [Touch(id: 9, x: p.0, y: p.1)], time: time)
        _ = r.process(touches: [], time: time + 0.08)
    }

    func testProtectedEdgeIgnoresASlideWithoutATap() {
        var r = protected()
        let events = drag(&r, from: (0.97, 0.3), to: (0.97, 0.7))
        XCTAssertFalse(events.contains(.slideBegan(.right)))
        XCTAssertEqual(total(events, .right), 0)
    }

    func testProtectedEdgeSlidesAfterATap() {
        var r = protected()
        tap(&r, at: (0.97, 0.4), time: 0)
        let events = drag(&r, from: (0.97, 0.3), to: (0.97, 0.7), start: 0.3)
        XCTAssertEqual(events.first, .slideBegan(.right))
        XCTAssertEqual(total(events, .right), 0.4, accuracy: 1e-9)
    }

    func testProtectionTapOnAnotherEdgeDoesNotArm() {
        var r = protected()
        tap(&r, at: (0.03, 0.4), time: 0)
        let events = drag(&r, from: (0.97, 0.3), to: (0.97, 0.7), start: 0.3)
        XCTAssertFalse(events.contains(.slideBegan(.right)))
    }

    func testProtectionTapExpires() {
        var r = protected()
        tap(&r, at: (0.97, 0.4), time: 0)
        let events = drag(&r, from: (0.97, 0.3), to: (0.97, 0.7), start: 1.5)
        XCTAssertFalse(events.contains(.slideBegan(.right)))
    }

    func testProtectionNeedsANewTapForEachSlide() {
        var r = protected()
        tap(&r, at: (0.97, 0.4), time: 0)
        _ = drag(&r, from: (0.97, 0.3), to: (0.97, 0.7), start: 0.3)
        let again = drag(&r, from: (0.97, 0.3), to: (0.97, 0.7), start: 0.7)
        XCTAssertFalse(again.contains(.slideBegan(.right)))
    }
}
