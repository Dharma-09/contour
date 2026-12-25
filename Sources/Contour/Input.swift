import AppKit
import ApplicationServices

/// Posts the keyboard, media-key, scroll and click events that actions turn into.
enum Input {
    // Media key codes from IOKit's ev_keymap.h (NX_KEYTYPE_*).
    static let soundUp: Int32 = 0
    static let soundDown: Int32 = 1
    static let brightnessUp: Int32 = 2
    static let brightnessDown: Int32 = 3
    static let mute: Int32 = 7
    static let play: Int32 = 16
    static let next: Int32 = 17
    static let previous: Int32 = 18
    static let illuminationUp: Int32 = 21
    static let illuminationDown: Int32 = 22

    /// Press a media key. `fine` adds Option-Shift, which macOS treats as a
    /// quarter step and which still shows the system's own volume or brightness HUD.
    static func media(_ key: Int32, fine: Bool = false) {
        let modifiers: NSEvent.ModifierFlags = fine ? [.option, .shift] : []
        for down in [true, false] {
            let state = down ? 0xA : 0xB
            let data1 = Int((key << 16) | Int32(state << 8))
            let event = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)).union(modifiers),
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: data1,
                data2: -1
            )
            event?.cgEvent?.post(tap: .cghidEventTap)
        }
    }

    // Virtual key codes (Carbon kVK_*).
    enum Key: CGKeyCode {
        case z = 6, q = 12, four = 21, equals = 24, minus = 27, tab = 48
        case f = 3, c = 8, v = 9, w = 13, r = 15, t = 17, rightBracket = 30, leftBracket = 33, m = 46, space = 49, grave = 50
        case left = 123, right = 124, down = 125, up = 126
    }

    static func key(_ key: Key, _ flags: CGEventFlags = []) {
        let source = CGEventSource(stateID: .hidSystemState)
        for down in [true, false] {
            guard let e = CGEvent(keyboardEventSource: source, virtualKey: key.rawValue, keyDown: down) else { continue }
            e.flags = flags
            e.post(tap: .cghidEventTap)
        }
    }

    static func scroll(lines: Int32) {
        CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: lines, wheel2: 0, wheel3: 0)?
            .post(tap: .cghidEventTap)
    }

    static func middleClick() {
        let location = CGEvent(source: nil)?.location ?? .zero
        for type in [CGEventType.otherMouseDown, .otherMouseUp] {
            CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: location, mouseButton: .center)?
                .post(tap: .cghidEventTap)
        }
    }

    /// Keep the pointer still while a finger slides along an edge.
    static func holdPointer(_ hold: Bool) {
        CGAssociateMouseAndMouseCursorPosition(hold ? 0 : 1)
    }

    static func haptic() {
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }

    static func openSystemApp(_ names: [String], arguments: [String] = []) {
        let paths = names.flatMap { ["/System/Applications/\($0).app", "/Applications/\($0).app"] }
        guard let path = paths.first(where: { FileManager.default.fileExists(atPath: $0) }) else { return }
        let config = NSWorkspace.OpenConfiguration()
        config.arguments = arguments
        config.activates = true
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: config)
    }

    static func run(_ tool: String, _ args: [String]) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        try? p.run()
    }
}
