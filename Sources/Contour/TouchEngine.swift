import AppKit
import CMultitouch
import ContourCore

/// Receives raw frames from every trackpad and runs one recogniser per device.
final class TouchEngine {
    static let shared = TouchEngine()

    /// Called on the main thread with whatever the recognisers noticed.
    var onEvents: (([GestureEvent]) -> Void)?

    private let lock = NSLock()
    private var recognizers: [UInt: Recognizer] = [:]
    private var config = RecognizerConfig()
    private var inks: [UInt: InkCapture] = [:]
    /// The keys that start a drawing; nil while no letter is set up.
    private var drawKeys: CGEventFlags?
    private var keyWatch: Timer?

    /// What the drawing came to so far. Called on the main thread.
    var onInk: ((Ink) -> Void)?

    enum Ink {
        case drawn(LetterReader.Strokes)
        case cancelled
        case finished(LetterReader.Strokes)
    }

    func setDrawKeys(_ keys: DrawKeys?) {
        lock.lock()
        switch keys {
        case nil: drawKeys = nil
        case .controlOption: drawKeys = [.maskControl, .maskAlternate]
        case .optionCommand: drawKeys = [.maskAlternate, .maskCommand]
        case .controlShift: drawKeys = [.maskControl, .maskShift]
        }
        lock.unlock()
    }

    /// Exactly those keys, so that a shortcut with one more key is left alone.
    private static func held(_ keys: CGEventFlags) -> Bool {
        let all: CGEventFlags = [.maskControl, .maskAlternate, .maskCommand, .maskShift]
        return CGEventSource.flagsState(.combinedSessionState).intersection(all) == keys
    }

    /// The trackpad says nothing while no finger is on it, so the keys are watched until they are let go.
    private func watchKeys() {
        guard keyWatch == nil else { return }
        let timer = Timer(timeInterval: 0.03, repeats: true) { [weak self] _ in self?.checkKeys() }
        RunLoop.main.add(timer, forMode: .common)
        keyWatch = timer
    }

    private func checkKeys() {
        lock.lock()
        let active = inks.first { $0.value.isActive }?.key
        if let active, let keys = drawKeys, Self.held(keys) {
            _ = active
            lock.unlock()
            return
        }
        let strokes = active.flatMap { inks[$0]?.finish() }
        lock.unlock()
        keyWatch?.invalidate()
        keyWatch = nil
        if let strokes { onInk?(.finished(strokes)) }
    }

    /// Number of trackpads being read; -1 if the system framework is unavailable.
    private(set) var deviceCount: Int32 = 0

    @discardableResult
    func start() -> Int32 {
        lock.lock()
        recognizers.removeAll()
        inks.removeAll()
        lock.unlock()
        deviceCount = CTStart { device, touches, count, timestamp in
            TouchEngine.shared.handle(device: device, touches: touches, count: Int(count), time: timestamp)
        }
        return deviceCount
    }

    func stop() {
        CTStop()
    }

    func setEdgeWidth(_ width: Double) {
        lock.lock()
        config.edgeWidth = width
        for key in recognizers.keys { recognizers[key]?.config = config }
        lock.unlock()
    }

    func setTapBeforeSlide(_ on: Bool) {
        lock.lock()
        config.tapBeforeSlide = on
        for key in recognizers.keys { recognizers[key]?.config = config }
        lock.unlock()
    }

    private func handle(device: UInt, touches: UnsafePointer<CTTouch>?, count: Int, time: Double) {
        var list: [Touch] = []
        if let touches {
            list.reserveCapacity(count)
            for i in 0..<count {
                let t = touches[i]
                // 3 = making contact, 4 = touching. Hover and lift-off states are ignored.
                list.append(Touch(id: Int(t.identifier), x: Double(t.x), y: Double(t.y), isDown: t.state == 3 || t.state == 4))
            }
        }
        lock.lock()
        if let ink = takeInk(list, device: device) {
            // Edges and corners start afresh after a drawing.
            recognizers[device]?.reset()
            lock.unlock()
            if case .some(let ink) = ink {
                DispatchQueue.main.async {
                    if case .drawn = ink { self.watchKeys() }
                    self.onInk?(ink)
                }
            }
            return
        }
        var recognizer = recognizers[device] ?? Recognizer(config: config)
        let events = recognizer.process(touches: list, time: time)
        recognizers[device] = recognizer
        lock.unlock()

        if !events.isEmpty {
            DispatchQueue.main.async { self.onEvents?(events) }
        }
    }

    /// Nil when the frame isn't part of a drawing; `.some(nil)` when it is but nothing is worth telling.
    /// Call with the lock held.
    private func takeInk(_ touches: [Touch], device: UInt) -> Ink?? {
        guard drawKeys != nil || inks[device] != nil else { return nil }
        var ink = inks[device] ?? InkCapture()
        // Only ask for the keys when it matters: a finger is down.
        let held = drawKeys.map { keys in touches.contains(where: \.isDown) && Self.held(keys) } ?? false
        let outcome = ink.process(touches, keysHeld: held)
        inks[device] = ink
        switch outcome {
        case .pass: return nil
        case .cancelled: return .some(.cancelled)
        case .taken: return .some(ink.isActive ? .drawn(ink.strokes) : nil)
        }
    }
}
