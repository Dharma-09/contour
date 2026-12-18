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

    /// Number of trackpads being read; -1 if the system framework is unavailable.
    private(set) var deviceCount: Int32 = 0

    @discardableResult
    func start() -> Int32 {
        lock.lock()
        recognizers.removeAll()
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
        var recognizer = recognizers[device] ?? Recognizer(config: config)
        let events = recognizer.process(touches: list, time: time)
        recognizers[device] = recognizer
        lock.unlock()

        if !events.isEmpty {
            DispatchQueue.main.async { self.onEvents?(events) }
        }
    }
}
