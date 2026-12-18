import Foundation

/// One finger on the trackpad. Coordinates are normalised: x 0 = left, 1 = right;
/// y 0 = bottom, 1 = top (the way the trackpad reports them).
public struct Touch: Equatable, Sendable {
    public var id: Int
    public var x: Double
    public var y: Double
    /// True while the finger is pressing the surface (not hovering or lifting).
    public var isDown: Bool

    public init(id: Int, x: Double, y: Double, isDown: Bool = true) {
        self.id = id
        self.x = x
        self.y = y
        self.isDown = isDown
    }
}

/// What the recogniser noticed in a frame.
public enum GestureEvent: Equatable, Sendable {
    /// A finger has started sliding along an edge. Hold the pointer still.
    case slideBegan(Edge)
    /// The finger moved along the edge. Positive is up (sides) or right (top, bottom).
    case slideMoved(Edge, delta: Double)
    /// The finger lifted. Release the pointer.
    case slideEnded(Edge)
    /// A finger landed in a corner. Clicks may be held back until it lifts.
    case cornerTouchBegan(Corner)
    case cornerTouchEnded(Corner)
    case cornerDoubleTap(Corner)
    /// Three or four fingers tapped together and lifted without moving.
    case multiFingerTap(fingers: Int)
}

public struct RecognizerConfig: Equatable, Sendable {
    /// Edge strip width as a fraction of the trackpad width.
    public var edgeWidth: Double = 0.06
    /// Trackpads are wider than tall, so the top and bottom strips are scaled by this.
    public var aspectRatio: Double = 1.6
    /// Corner square size as a fraction of the width.
    public var cornerSize: Double = 0.11
    /// Distance along the edge before a slide counts.
    public var slideStartDistance: Double = 0.02
    /// Moving this far inwards before the slide starts means it's normal pointer use.
    public var abandonInward: Double = 0.05
    public var tapMaxDuration: Double = 0.28
    public var tapMaxMovement: Double = 0.03
    public var doubleTapInterval: Double = 0.4
    /// Every finger of a multi-finger tap must land within this time.
    public var multiTapLandingWindow: Double = 0.12
    /// Accidental touch protection: an edge slide counts only right after a tap on that same edge
    /// (tap, then slide), so brushing an edge by chance does nothing.
    public var tapBeforeSlide: Bool = false
    /// How long after the tap the slide may start.
    public var armWindow: Double = 0.6

    public init() {}

    var edgeWidthX: Double { edgeWidth }
    var edgeWidthY: Double { edgeWidth * aspectRatio }
    var cornerX: Double { cornerSize }
    var cornerY: Double { cornerSize * aspectRatio }
}

/// Recognises edge slides, corner double-taps and multi-finger taps from raw
/// touch frames. Feed it every frame from one device, in order.
public struct Recognizer: Sendable {
    public var config: RecognizerConfig

    private enum Phase: Sendable {
        case idle
        /// Finger landed on an edge; waiting to see if it slides along it.
        /// `armed` is false when protection is on and the edge wasn't tapped just before.
        case pending(id: Int, edge: Edge, startX: Double, startY: Double, startTime: Double, armed: Bool)
        case sliding(id: Int, edge: Edge, lastAlong: Double)
        case corner(id: Int, corner: Corner, startTime: Double, startX: Double, startY: Double)
        /// Ignore everything until all fingers lift.
        case blocked
    }

    /// Facts about the current contact, from the first finger down to the last finger up.
    private struct Session: Sendable {
        var startTime: Double
        var maxFingers: Int
        var lastLandingTime: Double
        var starts: [Int: (Double, Double)]
        var maxMovement: Double
    }

    private var phase: Phase = .idle
    private var session: Session?
    private var lastCornerTap: (corner: Corner, time: Double)?
    private var lastEdgeTap: (edge: Edge, time: Double)?

    public init(config: RecognizerConfig = RecognizerConfig()) {
        self.config = config
    }

    public mutating func process(touches allTouches: [Touch], time: Double) -> [GestureEvent] {
        let touches = allTouches.filter(\.isDown)
        var events: [GestureEvent] = []

        // Session bookkeeping for multi-finger taps.
        if touches.isEmpty {
            if let s = session {
                if let fingers = multiTapFingers(s, endTime: time) {
                    events.append(.multiFingerTap(fingers: fingers))
                }
                session = nil
            }
        } else {
            if session == nil {
                session = Session(startTime: time, maxFingers: 0, lastLandingTime: time, starts: [:], maxMovement: 0)
            }
            for t in touches {
                if let start = session!.starts[t.id] {
                    let moved = hypot(t.x - start.0, t.y - start.1)
                    session!.maxMovement = max(session!.maxMovement, moved)
                } else {
                    session!.starts[t.id] = (t.x, t.y)
                    session!.lastLandingTime = time
                }
            }
            session!.maxFingers = max(session!.maxFingers, touches.count)
        }

        switch phase {
        case .idle:
            guard touches.count == 1, let t = touches.first else {
                if touches.count > 1 { phase = .blocked }
                break
            }
            if let c = corner(of: t) {
                phase = .corner(id: t.id, corner: c, startTime: time, startX: t.x, startY: t.y)
                events.append(.cornerTouchBegan(c))
            } else if let e = edge(of: t) {
                phase = .pending(id: t.id, edge: e, startX: t.x, startY: t.y, startTime: time, armed: isArmed(e, at: time))
            } else {
                phase = .blocked
            }

        case let .pending(id, e, sx, sy, start, armed):
            guard touches.count == 1, let t = touches.first, t.id == id else {
                if touches.isEmpty {
                    // A quick tap on the edge arms it for a slide that follows.
                    let moved = session.map(\.maxMovement) ?? 0
                    if time - start <= config.tapMaxDuration && moved <= config.tapMaxMovement {
                        lastEdgeTap = (e, time)
                    }
                }
                phase = touches.isEmpty ? .idle : .blocked
                break
            }
            let along = Self.along(e, t) - Self.along(e, x: sx, y: sy)
            let inward = inwardDistance(e, t) - inwardDistance(e, x: sx, y: sy)
            if inward > config.abandonInward {
                phase = .blocked
            } else if abs(along) >= config.slideStartDistance {
                guard armed else { phase = .blocked; break }
                lastEdgeTap = nil
                phase = .sliding(id: id, edge: e, lastAlong: Self.along(e, t))
                events.append(.slideBegan(e))
                events.append(.slideMoved(e, delta: along))
            }

        case let .sliding(id, e, last):
            guard let t = touches.first(where: { $0.id == id }), touches.count == 1 else {
                events.append(.slideEnded(e))
                phase = touches.isEmpty ? .idle : .blocked
                break
            }
            let now = Self.along(e, t)
            if now != last { events.append(.slideMoved(e, delta: now - last)) }
            phase = .sliding(id: id, edge: e, lastAlong: now)

        case let .corner(id, c, start, sx, sy):
            if touches.isEmpty {
                events.append(.cornerTouchEnded(c))
                let duration = time - start
                let moved = session.map(\.maxMovement) ?? 0
                if duration <= config.tapMaxDuration && moved <= config.tapMaxMovement {
                    if let last = lastCornerTap, last.corner == c, time - last.time <= config.doubleTapInterval {
                        events.append(.cornerDoubleTap(c))
                        lastCornerTap = nil
                    } else {
                        lastCornerTap = (c, time)
                    }
                }
                phase = .idle
                break
            }
            guard touches.count == 1, let t = touches.first, t.id == id else {
                events.append(.cornerTouchEnded(c))
                phase = .blocked
                break
            }
            // A finger that started in a corner and slides along one of its edges
            // becomes a slide, so the ends of each edge are not dead zones.
            let (h, v) = c.edges
            let alongH = Self.along(h, t) - Self.along(h, x: sx, y: sy)
            let alongV = Self.along(v, t) - Self.along(v, x: sx, y: sy)
            if max(abs(alongH), abs(alongV)) >= config.slideStartDistance * 1.5 {
                events.append(.cornerTouchEnded(c))
                let e = abs(alongH) * config.aspectRatio >= abs(alongV) ? h : v
                guard isArmed(e, at: start) else { phase = .blocked; break }
                lastEdgeTap = nil
                let along = e == h ? alongH : alongV
                phase = .sliding(id: id, edge: e, lastAlong: Self.along(e, t))
                events.append(.slideBegan(e))
                events.append(.slideMoved(e, delta: along))
            }

        case .blocked:
            if touches.isEmpty { phase = .idle }
        }

        return events
    }

    /// Clear state, for example when the device is reconnected.
    public mutating func reset() {
        phase = .idle
        session = nil
        lastCornerTap = nil
        lastEdgeTap = nil
    }

    /// Without protection every edge is ready; with it, only one tapped a moment ago.
    private func isArmed(_ e: Edge, at time: Double) -> Bool {
        guard config.tapBeforeSlide else { return true }
        if let tap = lastEdgeTap, time - tap.time <= config.armWindow, tap.edge == e { return true }
        // A tap in a corner arms both edges that meet there, so the ends of each edge work too.
        if let tap = lastCornerTap, time - tap.time <= config.armWindow {
            let (h, v) = tap.corner.edges
            return e == h || e == v
        }
        return false
    }

    // MARK: - Geometry

    private func multiTapFingers(_ s: Session, endTime: Double) -> Int? {
        guard s.maxFingers == 3 || s.maxFingers == 4 else { return nil }
        guard endTime - s.startTime <= config.tapMaxDuration + 0.07 else { return nil }
        guard s.lastLandingTime - s.startTime <= config.multiTapLandingWindow else { return nil }
        guard s.maxMovement <= config.tapMaxMovement else { return nil }
        return s.maxFingers
    }

    func edge(of t: Touch) -> Edge? {
        // Pick the nearest edge, scaled to the strip widths, so corners resolve sensibly.
        var candidates: [(Edge, Double)] = []
        if t.x <= config.edgeWidthX { candidates.append((.left, t.x / config.edgeWidthX)) }
        if t.x >= 1 - config.edgeWidthX { candidates.append((.right, (1 - t.x) / config.edgeWidthX)) }
        if t.y <= config.edgeWidthY { candidates.append((.bottom, t.y / config.edgeWidthY)) }
        if t.y >= 1 - config.edgeWidthY { candidates.append((.top, (1 - t.y) / config.edgeWidthY)) }
        return candidates.min(by: { $0.1 < $1.1 })?.0
    }

    func corner(of t: Touch) -> Corner? {
        let left = t.x <= config.cornerX, right = t.x >= 1 - config.cornerX
        let bottom = t.y <= config.cornerY, top = t.y >= 1 - config.cornerY
        switch (left, right, top, bottom) {
        case (true, _, true, _): return .topLeft
        case (_, true, true, _): return .topRight
        case (true, _, _, true): return .bottomLeft
        case (_, true, _, true): return .bottomRight
        default: return nil
        }
    }

    static func along(_ e: Edge, _ t: Touch) -> Double { along(e, x: t.x, y: t.y) }

    static func along(_ e: Edge, x: Double, y: Double) -> Double {
        switch e {
        case .left, .right: return y
        case .top, .bottom: return x
        }
    }

    private func inwardDistance(_ e: Edge, _ t: Touch) -> Double { inwardDistance(e, x: t.x, y: t.y) }

    /// How far from the edge, towards the middle. Top and bottom are scaled to match the sides.
    private func inwardDistance(_ e: Edge, x: Double, y: Double) -> Double {
        switch e {
        case .left: return x
        case .right: return 1 - x
        case .bottom: return y / config.aspectRatio
        case .top: return (1 - y) / config.aspectRatio
        }
    }
}
