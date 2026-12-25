import AppKit
import ContourCore

/// Turns recognised gestures into actions, using the front app's profile.
/// Lives on the main thread.
final class ActionDispatcher {
    var settings = ContourSettings()
    var frontBundleID: String?
    /// Last thing that happened, for the menu's live line.
    var onActivity: ((String) -> Void)?

    private var slide: (edge: ContourCore.Edge, action: SlideAction)?
    private var accumulator = StepAccumulator()
    private var lastMove: TimeInterval = 0

    func handle(_ events: [GestureEvent]) {
        guard settings.enabled else { return }
        for event in events { handle(event) }
    }

    private func handle(_ event: GestureEvent) {
        switch event {
        case let .slideBegan(edge):
            let action = settings.slideAction(for: edge, bundleID: frontBundleID)
            slide = (edge, action)
            accumulator.reset()
            lastMove = ProcessInfo.processInfo.systemUptime
            if action != .none && settings.holdPointer { Input.holdPointer(true) }

        case let .slideMoved(edge, delta):
            guard let s = slide, s.edge == edge, s.action != .none else { return }
            let now = ProcessInfo.processInfo.systemUptime
            // Frames can arrive in a bunch; a trackpad sends one about every 8 ms.
            let seconds = max(now - lastMove, 0.008)
            lastMove = now
            let moved = settings.smartSpeed && s.action.speedsUp ? SmartSpeed.boost(delta, seconds: seconds) : delta
            let steps = accumulator.add(moved, stepSize: s.action.stepSize)
            guard steps != 0 else { return }
            perform(s.action, steps: steps)
            if settings.haptics { Input.haptic() }
            onActivity?("\(edge.title): \(s.action.title)")

        case .slideEnded:
            if settings.holdPointer { Input.holdPointer(false) }
            slide = nil

        case let .cornerTouchBegan(corner):
            if settings.tapAction(for: corner, bundleID: frontBundleID) != .none {
                ClickGuard.shared.arm()
            }

        case .cornerTouchEnded:
            // Tap-to-click sends its click as the finger lifts; keep the guard up a moment longer.
            ClickGuard.shared.disarm(after: 0.45)

        case let .cornerDoubleTap(corner):
            let action = settings.tapAction(for: corner, bundleID: frontBundleID)
            perform(action)
            if action != .none { onActivity?("\(corner.title): \(action.title)") }

        case let .multiFingerTap(fingers):
            let action = fingers == 3 ? settings.threeFingerTap : settings.fourFingerTap
            perform(action)
            if action != .none { onActivity?("\(fingers)-finger tap: \(action.title)") }
        }
    }

    /// Does what a drawn letter stands for.
    func act(on drawn: DrawnLetter) {
        guard settings.enabled else { return }
        switch drawn.target {
        case let .app(bundleID, _):
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return }
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        case let .shortcut(name):
            Input.run("/usr/bin/shortcuts", ["run", name])
        case let .website(address):
            if let url = DrawTarget.webAddress(address) { NSWorkspace.shared.open(url) }
        case let .action(action):
            perform(action)
            if action == .none { return }
            onActivity?("\(drawn.letter): \(drawn.target.title)")
            return
        }
        if settings.haptics { Input.haptic() }
        onActivity?("\(drawn.letter): \(drawn.target.title)")
    }

    private func perform(_ action: SlideAction, steps: Int) {
        let forward = steps > 0
        for _ in 0..<abs(steps) {
            switch action {
            case .none: return
            case .volume: Input.media(forward ? Input.soundUp : Input.soundDown, fine: true)
            case .brightness: Input.media(forward ? Input.brightnessUp : Input.brightnessDown, fine: true)
            case .keyboardLight: Input.media(forward ? Input.illuminationUp : Input.illuminationDown, fine: true)
            case .trackSkip: Input.media(forward ? Input.next : Input.previous)
            case .seek: Input.key(forward ? .right : .left)
            case .zoom: Input.key(forward ? .equals : .minus, .maskCommand)
            case .undoRedo: forward ? Input.key(.z, [.maskCommand, .maskShift]) : Input.key(.z, .maskCommand)
            case .tabs: forward ? Input.key(.tab, .maskControl) : Input.key(.tab, [.maskControl, .maskShift])
            case .scroll: Input.scroll(lines: forward ? -1 : 1)
            case .spaces: Input.key(forward ? .right : .left, .maskControl)
            case .brushSize: Input.key(forward ? .rightBracket : .leftBracket)
            case .history: Input.key(forward ? .rightBracket : .leftBracket, .maskCommand)
            case .windows: Input.key(.grave, forward ? .maskCommand : [.maskCommand, .maskShift])
            case .textCursor: Input.key(forward ? .right : .left, .maskAlternate)
            }
        }
    }

    private func perform(_ action: TapAction) {
        switch action {
        case .none: return
        case .mute: Input.media(Input.mute)
        case .playPause: Input.media(Input.play)
        case .nextTrack: Input.media(Input.next)
        case .previousTrack: Input.media(Input.previous)
        case .middleClick: Input.middleClick()
        case .missionControl: Input.openSystemApp(["Mission Control"])
        case .showDesktop: Input.openSystemApp(["Mission Control"], arguments: ["1"])
        case .launchpad: Input.openSystemApp(["Launchpad", "Apps"])
        case .screenshot: Input.key(.four, [.maskCommand, .maskShift])
        case .lockScreen: Input.key(.q, [.maskCommand, .maskControl])
        case .sleepDisplay: Input.run("/usr/bin/pmset", ["displaysleepnow"])
        case .copy: Input.key(.c, .maskCommand)
        case .paste: Input.key(.v, .maskCommand)
        case .undo: Input.key(.z, .maskCommand)
        case .spotlight: Input.key(.space, .maskCommand)
        case .newTab: Input.key(.t, .maskCommand)
        case .closeTab: Input.key(.w, .maskCommand)
        case .reopenTab: Input.key(.t, [.maskCommand, .maskShift])
        case .reload: Input.key(.r, .maskCommand)
        case .fullScreen: Input.key(.f, [.maskCommand, .maskControl])
        case .minimize: Input.key(.m, .maskCommand)
        }
        if settings.haptics { Input.haptic() }
    }
}

/// Swallows tap-to-click clicks while a finger is in a corner that has an
/// action, so a corner double-tap does not also double-click whatever is under the pointer.
final class ClickGuard {
    static let shared = ClickGuard()

    private var tap: CFMachPort?
    private var armedUntil: Date = .distantPast
    private var armed = false

    /// Needs Accessibility permission. Safe to call again.
    func install() {
        guard tap == nil else { return }
        let mask = (1 << CGEventType.leftMouseDown.rawValue) | (1 << CGEventType.leftMouseUp.rawValue)
        tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: { _, type, event, _ in
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    ClickGuard.shared.reenable()
                    return Unmanaged.passUnretained(event)
                }
                return ClickGuard.shared.shouldSwallow ? nil : Unmanaged.passUnretained(event)
            },
            userInfo: nil
        )
        guard let tap else { return }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    var isInstalled: Bool { tap != nil }

    private var shouldSwallow: Bool { armed || Date() < armedUntil }

    private func reenable() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
    }

    func arm() {
        armed = true
    }

    /// Only extends the guard if it was armed, so corners without an action never lose clicks.
    func disarm(after seconds: TimeInterval) {
        guard armed else { return }
        armed = false
        armedUntil = Date().addingTimeInterval(seconds)
    }
}
