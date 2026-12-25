import Foundation

/// A point of a drawing. x grows to the right and y grows upwards, both in the same unit.
public struct InkPoint: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }
}

/// Tells which letter was drawn, by comparing clouds of points (the $P method). The order and the
/// direction of the strokes don't matter; which way up the letter is does.
public enum LetterReader {
    public typealias Strokes = [[InkPoint]]

    static let count = 32
    /// A drawing further than this from every letter is not taken for one.
    public static let limit = 0.155
    /// The best letter must beat the next one by this factor, or it is a guess.
    static let lead = 1.06

    public static func length(_ strokes: Strokes) -> Double {
        strokes.reduce(0) { sum, s in sum + zip(s, s.dropFirst()).reduce(0) { $0 + distance($1.0, $1.1) } }
    }

    /// The same number of points for every drawing, evenly spread, one size, around the middle.
    /// Nil when there is too little to read.
    public static func cloud(_ strokes: Strokes) -> [InkPoint]? {
        let strokes = strokes.filter { $0.count > 1 && length([$0]) > 0 }
        let total = length(strokes)
        guard total > 0 else { return nil }
        let step = total / Double(count - 1)
        var points: [InkPoint] = []
        var since = step  // so that the very first point counts
        for stroke in strokes {
            if since >= step - 1e-9 {
                points.append(stroke[0])
                since = 0
            }
            for (a, b) in zip(stroke, stroke.dropFirst()) {
                let d = distance(a, b)
                guard d > 0 else { continue }
                var at = step - since
                while at <= d + 1e-9 {
                    points.append(InkPoint(a.x + (b.x - a.x) * at / d, a.y + (b.y - a.y) * at / d))
                    at += step
                }
                since = d - (at - step)
            }
        }
        while points.count < count, let last = strokes.last?.last { points.append(last) }
        points = Array(points.prefix(count))
        let xs = points.map(\.x), ys = points.map(\.y)
        let size = max(xs.max()! - xs.min()!, ys.max()! - ys.min()!)
        guard size > 0 else { return nil }
        let cx = xs.reduce(0, +) / Double(count), cy = ys.reduce(0, +) / Double(count)
        return points.map { InkPoint(($0.x - cx) / size, ($0.y - cy) / size) }
    }

    /// How different two clouds are: the average distance between matched points.
    /// Gives up, and answers infinity, once it is sure to be more than `most`.
    public static func difference(_ a: [InkPoint], _ b: [InkPoint], most: Double = .infinity) -> Double {
        guard a.count == count, b.count == count else { return .infinity }
        var best = most.nextUp
        var found = Double.infinity
        a.withUnsafeBufferPointer { a in
            b.withUnsafeBufferPointer { b in
                for start in stride(from: 0, to: count, by: 5) {
                    for d in [match(a, b, from: start, below: best), match(b, a, from: start, below: best)] where d < best {
                        best = d
                        found = d
                    }
                }
            }
        }
        return found
    }

    private static func match(_ a: UnsafeBufferPointer<InkPoint>, _ b: UnsafeBufferPointer<InkPoint>, from start: Int, below: Double) -> Double {
        // The first matches are the free ones; later ones are forced, so they count for less.
        let weights = Double(count + 1) / 2
        let ceiling = below * weights
        var used: UInt64 = 0
        var sum = 0.0
        var k = 0
        while k < count {
            let p = a[(start + k) % count]
            var nearest = 0, least = Double.infinity
            var j = 0
            while j < count {
                if used & (1 << UInt64(j)) == 0 {
                    let dx = p.x - b[j].x, dy = p.y - b[j].y
                    let d = dx * dx + dy * dy
                    if d < least { least = d; nearest = j }
                }
                j += 1
            }
            used |= 1 << UInt64(nearest)
            sum += (1 - Double(k) / Double(count)) * least.squareRoot()
            if sum >= ceiling { return .infinity }
            k += 1
        }
        return sum / weights
    }

    /// Which of `choices` was drawn, or nil when it looks like none of them, like two of them, or
    /// more like a letter that isn't a choice.
    public static func read(_ strokes: Strokes, choices: [(letter: String, samples: [[InkPoint]])]) -> String? {
        guard let drawn = cloud(strokes) else { return nil }
        let scores = choices.map { choice -> (String, Double) in
            let shapes = builtIn(choice.letter) + choice.samples
            return (choice.letter, nearest(drawn, shapes, most: limit * lead))
        }.sorted { $0.1 < $1.1 }
        guard let first = scores.first, first.1 <= limit else { return nil }
        if scores.count > 1, scores[1].1 < first.1 * lead { return nil }
        let known = Set(choices.map(\.letter))
        for other in alphabet where !known.contains(other) {
            if nearest(drawn, builtIn(other), most: first.1) < first.1 { return nil }
        }
        return first.0
    }

    private static func nearest(_ drawn: [InkPoint], _ shapes: [[InkPoint]], most: Double) -> Double {
        shapes.reduce(Double.infinity) { min($0, difference(drawn, $1, most: min($0, most))) }
    }

    static func distance(_ a: InkPoint, _ b: InkPoint) -> Double { hypot(a.x - b.x, a.y - b.y) }

    // MARK: Built-in shapes

    public static let alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map(String.init)

    private static let shapes: [String: [[InkPoint]]] = Dictionary(uniqueKeysWithValues: alphabet.map { letter in
        (letter, (drawings[letter] ?? []).compactMap { cloud($0) })
    })

    static func builtIn(_ letter: String) -> [[InkPoint]] { shapes[letter] ?? [] }

    private static func line(_ xy: Double...) -> [InkPoint] {
        stride(from: 0, to: xy.count - 1, by: 2).map { InkPoint(xy[$0], xy[$0 + 1]) }
    }

    /// Part of an ellipse, from one angle to another in degrees (0 is right, 90 is up).
    private static func arc(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ from: Double, _ to: Double) -> [InkPoint] {
        (0...16).map { i in
            let t = (from + (to - from) * Double(i) / 16) * .pi / 180
            return InkPoint(cx + rx * cos(t), cy + ry * sin(t))
        }
    }

    /// Each letter the ways people usually draw it, about 0.7 wide and 1 high.
    static let drawings: [String: [Strokes]] = [
        "A": [[line(0, 0, 0.35, 1, 0.7, 0), line(0.14, 0.4, 0.56, 0.4)], [line(0, 0, 0.35, 1, 0.7, 0)]],
        "B": [[line(0, 0, 0, 1), arc(0, 0.75, 0.5, 0.25, 90, -90), arc(0, 0.25, 0.6, 0.25, 90, -90)]],
        "C": [[arc(0.4, 0.5, 0.4, 0.5, 50, 310)]],
        "D": [[line(0, 0, 0, 1), arc(0, 0.5, 0.65, 0.5, 90, -90)]],
        "E": [[line(0.6, 1, 0, 1, 0, 0, 0.6, 0), line(0, 0.5, 0.5, 0.5)],
              [arc(0.35, 0.75, 0.35, 0.25, 50, 270) + arc(0.35, 0.25, 0.35, 0.25, 90, 310)]],
        "F": [[line(0.6, 1, 0, 1, 0, 0), line(0, 0.5, 0.5, 0.5)]],
        "G": [[arc(0.4, 0.5, 0.4, 0.5, 50, 340) + line(0.78, 0.45, 0.45, 0.45)]],
        "H": [[line(0, 0, 0, 1), line(0.65, 0, 0.65, 1), line(0, 0.5, 0.65, 0.5)]],
        "I": [[line(0, 1, 0, 0)], [line(0, 1, 0.5, 1), line(0.25, 1, 0.25, 0), line(0, 0, 0.5, 0)]],
        "J": [[line(0.5, 1, 0.5, 0.25) + arc(0.25, 0.25, 0.25, 0.25, 0, -180)],
              [line(0.15, 1, 0.8, 1), line(0.5, 1, 0.5, 0.25) + arc(0.25, 0.25, 0.25, 0.25, 0, -180)]],
        "K": [[line(0, 0, 0, 1), line(0.6, 1, 0, 0.45, 0.6, 0)]],
        "L": [[line(0, 1, 0, 0, 0.6, 0)]],
        "M": [[line(0, 0, 0.05, 1, 0.4, 0.35, 0.75, 1, 0.8, 0)]],
        "N": [[line(0, 0, 0, 1, 0.65, 0, 0.65, 1)]],
        "O": [[arc(0.4, 0.5, 0.4, 0.5, 90, 450)]],
        "P": [[line(0, 0, 0, 1), arc(0, 0.73, 0.55, 0.27, 90, -90)]],
        "Q": [[arc(0.4, 0.5, 0.4, 0.5, 90, 450), line(0.5, 0.3, 0.85, -0.08)]],
        "R": [[line(0, 0, 0, 1), arc(0, 0.75, 0.55, 0.25, 90, -90) + line(0, 0.5, 0.6, 0)]],
        "S": [[arc(0.32, 0.75, 0.3, 0.25, 40, 270) + arc(0.32, 0.25, 0.3, 0.25, 90, -140)]],
        "T": [[line(0, 1, 0.75, 1), line(0.375, 1, 0.375, 0)]],
        "U": [[line(0, 1, 0, 0.32) + arc(0.32, 0.32, 0.32, 0.32, 180, 360) + line(0.64, 0.32, 0.64, 1)]],
        "V": [[line(0, 1, 0.35, 0, 0.7, 1)]],
        "W": [[line(0, 1, 0.22, 0, 0.45, 0.7, 0.68, 0, 0.9, 1)]],
        "X": [[line(0, 1, 0.7, 0), line(0.7, 1, 0, 0)]],
        "Y": [[line(0, 1, 0.35, 0.5, 0.7, 1), line(0.35, 0.5, 0.35, 0)], [line(0, 1, 0.35, 0.5), line(0.7, 1, 0, 0)]],
        "Z": [[line(0, 1, 0.7, 1, 0, 0, 0.7, 0)]],
    ]
}

/// Collects what a finger draws while the drawing keys are held.
public struct InkCapture: Sendable {
    /// Trackpads are wider than tall; this makes a circle a circle.
    public static let aspect = 1.6

    public private(set) var strokes: LetterReader.Strokes = []
    public private(set) var isActive = false
    private var finger: Int?
    /// After a drawing, fingers still on the trackpad do nothing until they lift.
    private var waitsForLift = false

    public enum Outcome: Equatable, Sendable {
        /// Not drawing: the frame belongs to the edges and corners.
        case pass
        /// The frame was taken.
        case taken
        /// A second finger landed, so this is a scroll or a pinch and not a letter.
        case cancelled
    }

    public init() {}

    public mutating func process(_ all: [Touch], keysHeld: Bool) -> Outcome {
        let touches = all.filter(\.isDown)
        if waitsForLift {
            if touches.isEmpty { waitsForLift = false }
            return .taken
        }
        if !isActive {
            guard keysHeld, touches.count == 1 else { return .pass }
            isActive = true
            strokes = []
            finger = nil
        }
        if touches.count > 1 {
            _ = finish()
            waitsForLift = true
            return .cancelled
        }
        guard keysHeld, let t = touches.first else {
            finger = nil
            return .taken
        }
        let p = InkPoint(t.x * Self.aspect, t.y)
        if finger != t.id {
            finger = t.id
            strokes.append([p])
        } else if let last = strokes.last?.last, LetterReader.distance(last, p) > 0.004 {
            strokes[strokes.count - 1].append(p)
        }
        return .taken
    }

    /// The keys were let go: hands over the drawing.
    public mutating func finish() -> LetterReader.Strokes {
        guard isActive else { return [] }
        defer { strokes = [] }
        isActive = false
        waitsForLift = finger != nil
        finger = nil
        return strokes
    }
}

/// The keys to hold while drawing.
public enum DrawKeys: String, Codable, CaseIterable, Identifiable, Sendable {
    case controlOption, optionCommand, controlShift
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .controlOption: return "⌃⌥ Control and Option"
        case .optionCommand: return "⌥⌘ Option and Command"
        case .controlShift: return "⌃⇧ Control and Shift"
        }
    }
    public var short: String { String(title.prefix(2)) }
}

/// What a drawn letter does.
public enum DrawTarget: Codable, Equatable, Sendable {
    case app(bundleID: String, name: String)
    case shortcut(String)
    case website(String)
    case action(TapAction)

    public var title: String {
        switch self {
        case let .app(_, name): return name
        case let .shortcut(name): return name
        case let .website(address): return address
        case let .action(action): return action.title
        }
    }

    /// What a person typed as an address, as one that can be opened. Only web pages.
    public static func webAddress(_ text: String) -> URL? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains(where: \.isWhitespace) else { return nil }
        let full = text.contains("://") ? text : "https://" + text
        guard let url = URL(string: full), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = url.host, host.contains(".") || host == "localhost" else { return nil }
        return url
    }
}

public struct DrawnLetter: Codable, Equatable, Identifiable, Sendable {
    public var letter: String
    public var target: DrawTarget
    /// The user's own handwriting, added to the built-in shapes.
    public var samples: [[InkPoint]]
    public var id: String { letter }

    public init(letter: String, target: DrawTarget, samples: [[InkPoint]] = []) {
        self.letter = letter
        self.target = target
        self.samples = samples
    }

    public static let mostSamples = 5

    /// Remembers one more drawing, and lets the oldest go.
    public mutating func learn(_ strokes: LetterReader.Strokes) {
        guard let cloud = LetterReader.cloud(strokes) else { return }
        samples = (samples + [cloud]).suffix(Self.mostSamples)
    }
}
