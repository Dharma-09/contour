import XCTest
@testable import ContourCore

final class LettersTests: XCTestCase {
    private struct Dice: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    /// A letter as a hand draws it: leaning, stretched, wobbly, any size, strokes in any order.
    private func scrawl(_ strokes: LetterReader.Strokes, _ dice: inout Dice) -> LetterReader.Strokes {
        let lean = Double.random(in: -0.15...0.15, using: &dice), wide = Double.random(in: 0.8...1.25, using: &dice)
        let turn = Double.random(in: -0.12...0.12, using: &dice), size = Double.random(in: 0.2...0.8, using: &dice)
        return strokes.map { stroke in
            var fine: [InkPoint] = []
            for (a, b) in zip(stroke, stroke.dropFirst()) {
                for i in 0..<6 { let t = Double(i) / 6; fine.append(InkPoint(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)) }
            }
            fine.append(stroke.last!)
            let bend = Double.random(in: -0.04...0.04, using: &dice)
            let out = fine.enumerated().map { i, p -> InkPoint in
                let wobble = bend * sin(Double(i) / Double(fine.count) * .pi)
                let x = (p.x + lean * p.y) * wide + wobble, y = p.y + wobble
                return InkPoint((x * cos(turn) - y * sin(turn)) * size + 0.3, (x * sin(turn) + y * cos(turn)) * size + 0.1)
            }
            return Bool.random(using: &dice) ? out : out.reversed()
        }.shuffled(using: &dice)
    }

    func testReadsScrawledLettersAmongAll() {
        var dice = Dice(state: 7)
        let choices = LetterReader.alphabet.map { (letter: $0, samples: [[InkPoint]]()) }
        var right = 0, wrong = 0, unsure = 0
        var misses: [String: Int] = [:]
        for letter in LetterReader.alphabet {
            for drawing in LetterReader.drawings[letter]! {
                for _ in 0..<20 {
                    switch LetterReader.read(scrawl(drawing, &dice), choices: choices) {
                    case letter?: right += 1
                    case nil: unsure += 1
                    case let other?: wrong += 1; misses[letter + other, default: 0] += 1
                    }
                }
            }
        }
        let all = Double(right + wrong + unsure)
        print("letters right \(right) wrong \(wrong) unsure \(unsure) \(misses)")
        XCTAssertGreaterThan(Double(right) / all, 0.9)
        XCTAssertLessThan(Double(wrong) / all, 0.03)
    }

    func testLettersNotInUseMostlyDoNothing() {
        var dice = Dice(state: 3)
        let used = ["S", "M", "C", "T"]
        let choices = used.map { (letter: $0, samples: [[InkPoint]]()) }
        var taken: [String: Int] = [:], all = 0
        for letter in LetterReader.alphabet where !used.contains(letter) {
            for _ in 0..<20 {
                all += 1
                if LetterReader.read(scrawl(LetterReader.drawings[letter]![0], &dice), choices: choices) != nil { taken[letter, default: 0] += 1 }
            }
        }
        print("strangers taken \(taken) of \(all)")
        XCTAssertLessThan(Double(taken.values.reduce(0, +)) / Double(all), 0.15)
    }

    func testLearnsTheUsersOwnShape() {
        // A spiral is not a letter until it is taught.
        let spiral = (0...60).map { (i: Int) -> InkPoint in
            let t = Double(i)
            return InkPoint(cos(t / 6) * t / 60, sin(t / 6) * t / 60)
        }
        var mine = DrawnLetter(letter: "L", target: .action(.mute))
        XCTAssertNil(LetterReader.read([spiral], choices: [("L", mine.samples)]))
        mine.learn([spiral])
        XCTAssertEqual(LetterReader.read([spiral], choices: [("L", mine.samples)]), "L")
        for _ in 0..<9 { mine.learn([spiral]) }
        XCTAssertEqual(mine.samples.count, DrawnLetter.mostSamples)
    }

    func testNothingDrawnIsNothing() {
        XCTAssertNil(LetterReader.read([], choices: [("O", [])]))
        XCTAssertNil(LetterReader.read([[InkPoint(0.5, 0.5)]], choices: [("O", [])]))
    }

    func testCaptureTakesFramesOnlyWhileKeysAreHeld() {
        var c = InkCapture()
        XCTAssertEqual(c.process([Touch(id: 1, x: 0.4, y: 0.4)], keysHeld: false), .pass)
        XCTAssertEqual(c.process([Touch(id: 1, x: 0.4, y: 0.4)], keysHeld: true), .taken)
        _ = c.process([Touch(id: 1, x: 0.5, y: 0.4)], keysHeld: true)
        _ = c.process([], keysHeld: true)
        _ = c.process([Touch(id: 2, x: 0.4, y: 0.6)], keysHeld: true)
        _ = c.process([Touch(id: 2, x: 0.5, y: 0.6)], keysHeld: true)
        let drawn = c.finish()
        XCTAssertEqual(drawn.map(\.count), [2, 2])
        // The finger that is still down must not start an edge slide.
        XCTAssertEqual(c.process([Touch(id: 2, x: 0.99, y: 0.6)], keysHeld: false), .taken)
        _ = c.process([], keysHeld: false)
        XCTAssertEqual(c.process([Touch(id: 3, x: 0.99, y: 0.6)], keysHeld: false), .pass)
    }

    func testSecondFingerCancels() {
        var c = InkCapture()
        _ = c.process([Touch(id: 1, x: 0.4, y: 0.4)], keysHeld: true)
        XCTAssertEqual(c.process([Touch(id: 1, x: 0.4, y: 0.4), Touch(id: 2, x: 0.6, y: 0.4)], keysHeld: true), .cancelled)
        XCTAssertFalse(c.isActive)
        XCTAssertEqual(c.finish(), [])
    }

    func testOldSettingsHaveNoLettersAndNewOnesSurvive() throws {
        let old = try JSONDecoder().decode(ContourSettings.self, from: Data("{\"enabled\":true}".utf8))
        XCTAssertEqual(old.letters, [])
        var s = ContourSettings()
        s.letters = [DrawnLetter(letter: "S", target: .app(bundleID: "com.apple.Safari", name: "Safari")),
                     DrawnLetter(letter: "W", target: .shortcut("Start Work"))]
        s.drawKeys = .controlShift
        XCTAssertEqual(try JSONDecoder().decode(ContourSettings.self, from: JSONEncoder().encode(s)), s)
    }

    func testWebAddressesOnly() {
        XCTAssertEqual(DrawTarget.webAddress("example.com/a")?.absoluteString, "https://example.com/a")
        XCTAssertNil(DrawTarget.webAddress("file:///etc/passwd"))
        XCTAssertNil(DrawTarget.webAddress("javascript:alert(1)"))
        XCTAssertNil(DrawTarget.webAddress("two words"))
    }
}
