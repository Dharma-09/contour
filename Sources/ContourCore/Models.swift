import Foundation

/// A side of the trackpad.
public enum Edge: String, Codable, CaseIterable, Identifiable, Sendable {
    case left, right, top, bottom
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .left: return "Left edge"
        case .right: return "Right edge"
        case .top: return "Top edge"
        case .bottom: return "Bottom edge"
        }
    }
    /// The direction that counts as "more": up for the sides, right for top and bottom.
    public var forwardHint: String {
        switch self {
        case .left, .right: return "slide up for more"
        case .top, .bottom: return "slide right for more"
        }
    }
}

/// A corner of the trackpad.
public enum Corner: String, Codable, CaseIterable, Identifiable, Sendable {
    case topLeft, topRight, bottomLeft, bottomRight
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .topLeft: return "Top-left corner"
        case .topRight: return "Top-right corner"
        case .bottomLeft: return "Bottom-left corner"
        case .bottomRight: return "Bottom-right corner"
        }
    }
    /// The two edges that meet at this corner.
    public var edges: (horizontal: Edge, vertical: Edge) {
        switch self {
        case .topLeft: return (.top, .left)
        case .topRight: return (.top, .right)
        case .bottomLeft: return (.bottom, .left)
        case .bottomRight: return (.bottom, .right)
        }
    }
}

/// What sliding a finger along an edge does. Each action fires in steps.
public enum SlideAction: String, Codable, CaseIterable, Identifiable, Sendable {
    case none
    case volume
    case brightness
    case keyboardLight
    case trackSkip
    case seek
    case zoom
    case undoRedo
    case tabs
    case scroll
    case spaces
    case brushSize
    case history
    case windows
    case textCursor

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .none: return "Nothing"
        case .volume: return "Volume"
        case .brightness: return "Display brightness"
        case .keyboardLight: return "Keyboard light"
        case .trackSkip: return "Next / previous track"
        case .seek: return "Scrub video (arrow keys)"
        case .zoom: return "Zoom in / out"
        case .undoRedo: return "Undo / redo (time scrubber)"
        case .tabs: return "Switch tabs"
        case .scroll: return "Scroll page"
        case .spaces: return "Switch desktops"
        case .brushSize: return "Brush size ([ and ])"
        case .history: return "Page back / forward"
        case .windows: return "Switch windows of the app"
        case .textCursor: return "Move by word"
        }
    }

    /// Distance along the edge, as a fraction of the trackpad, for one step.
    public var stepSize: Double {
        switch self {
        case .none: return .infinity
        case .volume, .brightness: return 0.018
        case .keyboardLight: return 0.03
        case .trackSkip: return 0.22
        case .seek: return 0.05
        case .zoom: return 0.09
        case .undoRedo: return 0.06
        case .tabs: return 0.12
        case .scroll: return 0.012
        case .spaces: return 0.25
        case .brushSize: return 0.03
        case .history: return 0.25
        case .windows: return 0.18
        case .textCursor: return 0.045
        }
    }

    /// Whether a fast slide should cover more ground than a slow one.
    public var speedsUp: Bool {
        switch self {
        case .volume, .brightness, .keyboardLight, .scroll, .seek, .brushSize: return true
        default: return false
        }
    }
}

/// What a double-tap in a corner, or a multi-finger tap, does.
public enum TapAction: String, Codable, CaseIterable, Identifiable, Sendable {
    case none
    case mute
    case playPause
    case nextTrack
    case previousTrack
    case middleClick
    case missionControl
    case showDesktop
    case launchpad
    case screenshot
    case lockScreen
    case sleepDisplay
    case copy, paste, undo, spotlight
    case newTab, closeTab, reopenTab, reload
    case fullScreen, minimize

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .none: return "Nothing"
        case .mute: return "Mute / unmute"
        case .playPause: return "Play / pause"
        case .nextTrack: return "Next track"
        case .previousTrack: return "Previous track"
        case .middleClick: return "Middle click"
        case .missionControl: return "Mission Control"
        case .showDesktop: return "Show desktop"
        case .launchpad: return "Apps (Launchpad)"
        case .screenshot: return "Screenshot of an area"
        case .lockScreen: return "Lock screen"
        case .sleepDisplay: return "Sleep display"
        case .copy: return "Copy"
        case .paste: return "Paste"
        case .undo: return "Undo"
        case .spotlight: return "Spotlight"
        case .newTab: return "New tab"
        case .closeTab: return "Close tab or window"
        case .reopenTab: return "Reopen closed tab"
        case .reload: return "Reload page"
        case .fullScreen: return "Full screen"
        case .minimize: return "Minimise window"
        }
    }
}

/// Edge and corner mappings. In a per-app profile, a missing entry means
/// "same as everywhere".
public struct Profile: Codable, Equatable, Sendable {
    public var edges: [Edge: SlideAction]
    public var corners: [Corner: TapAction]

    public init(edges: [Edge: SlideAction] = [:], corners: [Corner: TapAction] = [:]) {
        self.edges = edges
        self.corners = corners
    }

    public static let everywhereDefault = Profile(
        edges: [.right: .volume, .left: .brightness, .top: .keyboardLight, .bottom: .trackSkip],
        corners: [.topRight: .mute, .topLeft: .playPause, .bottomLeft: .none, .bottomRight: .none]
    )
}

/// A profile that only applies while a given app is in front.
public struct AppProfile: Codable, Equatable, Identifiable, Sendable {
    public var bundleID: String
    public var name: String
    public var profile: Profile
    public var id: String { bundleID }

    public init(bundleID: String, name: String, profile: Profile) {
        self.bundleID = bundleID
        self.name = name
        self.profile = profile
    }
}

/// Everything the user can change.
public struct ContourSettings: Codable, Equatable, Sendable {
    public var everywhere: Profile = .everywhereDefault
    public var apps: [AppProfile] = ContourSettings.suggestedApps
    public var threeFingerTap: TapAction = .middleClick
    public var fourFingerTap: TapAction = .missionControl
    public var haptics: Bool = true
    public var holdPointer: Bool = true
    /// Width of the edge strip as a fraction of the trackpad width (0.04 to 0.12).
    public var edgeWidth: Double = 0.06
    public var enabled: Bool = true
    /// Accidental touch protection: tap an edge, then slide, so brushing it by chance does nothing.
    public var tapBeforeSlide: Bool = true
    /// A quick slide moves volume, brightness and scrolling further than a slow one.
    public var smartSpeed: Bool = true
    /// The user's own setup, kept while a ready-made set is in use.
    public var ownSetup: Profile?
    /// Letters that do something when drawn on the trackpad while `drawKeys` are held.
    public var letters: [DrawnLetter] = []
    public var drawKeys: DrawKeys = .controlOption

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case everywhere, apps, threeFingerTap, fourFingerTap, haptics, holdPointer, edgeWidth, enabled, tapBeforeSlide
        case smartSpeed, ownSetup, letters, drawKeys
    }

    /// Settings saved by an older version lack newer keys: those keep their defaults instead of failing.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = ContourSettings()
        everywhere = try c.decodeIfPresent(Profile.self, forKey: .everywhere) ?? d.everywhere
        apps = try c.decodeIfPresent([AppProfile].self, forKey: .apps) ?? d.apps
        threeFingerTap = try c.decodeIfPresent(TapAction.self, forKey: .threeFingerTap) ?? d.threeFingerTap
        fourFingerTap = try c.decodeIfPresent(TapAction.self, forKey: .fourFingerTap) ?? d.fourFingerTap
        haptics = try c.decodeIfPresent(Bool.self, forKey: .haptics) ?? d.haptics
        holdPointer = try c.decodeIfPresent(Bool.self, forKey: .holdPointer) ?? d.holdPointer
        edgeWidth = try c.decodeIfPresent(Double.self, forKey: .edgeWidth) ?? d.edgeWidth
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? d.enabled
        tapBeforeSlide = try c.decodeIfPresent(Bool.self, forKey: .tapBeforeSlide) ?? d.tapBeforeSlide
        smartSpeed = try c.decodeIfPresent(Bool.self, forKey: .smartSpeed) ?? d.smartSpeed
        ownSetup = try c.decodeIfPresent(Profile.self, forKey: .ownSetup)
        letters = try c.decodeIfPresent([DrawnLetter].self, forKey: .letters) ?? d.letters
        drawKeys = try c.decodeIfPresent(DrawKeys.self, forKey: .drawKeys) ?? d.drawKeys
    }

    // MARK: Ready-made sets

    /// The set in use everywhere, or nil when the user arranged the edges themselves.
    public var activeSet: EdgeSet? { EdgeSet.allCases.first { $0.profile == everywhere } }

    /// Switches every edge and corner to a set. A setup the user made is kept for later.
    public mutating func use(_ set: EdgeSet) {
        if activeSet == nil { ownSetup = everywhere }
        everywhere = set.profile
    }

    /// Goes back to the setup the user made before picking a set.
    public mutating func restoreOwnSetup() {
        guard let own = ownSetup else { return }
        everywhere = own
        ownSetup = nil
    }

    /// Resolve the action for an edge with the front app's profile on top.
    public func slideAction(for edge: Edge, bundleID: String?) -> SlideAction {
        if let id = bundleID, let app = apps.first(where: { $0.bundleID == id }), let action = app.profile.edges[edge] {
            return action
        }
        return everywhere.edges[edge] ?? .none
    }

    public func tapAction(for corner: Corner, bundleID: String?) -> TapAction {
        if let id = bundleID, let app = apps.first(where: { $0.bundleID == id }), let action = app.profile.corners[corner] {
            return action
        }
        return everywhere.corners[corner] ?? .none
    }

    /// Sensible per-app starting points, so the feature is visible on day one.
    public static let suggestedApps: [AppProfile] = [
        AppProfile(bundleID: "com.apple.QuickTimePlayerX", name: "QuickTime Player",
                   profile: Profile(edges: [.bottom: .seek])),
        AppProfile(bundleID: "com.colliderli.iina", name: "IINA",
                   profile: Profile(edges: [.bottom: .seek])),
        AppProfile(bundleID: "org.videolan.vlc", name: "VLC",
                   profile: Profile(edges: [.bottom: .seek])),
        AppProfile(bundleID: "com.apple.Safari", name: "Safari",
                   profile: Profile(edges: [.top: .tabs])),
        AppProfile(bundleID: "com.google.Chrome", name: "Google Chrome",
                   profile: Profile(edges: [.top: .tabs])),
        AppProfile(bundleID: "com.apple.Preview", name: "Preview",
                   profile: Profile(edges: [.top: .zoom])),
        AppProfile(bundleID: "com.figma.Desktop", name: "Figma",
                   profile: Profile(edges: [.top: .zoom, .bottom: .undoRedo])),
    ]
}

/// Edges and corners for one kind of work, set up in one click.
public enum EdgeSet: String, CaseIterable, Identifiable, Sendable {
    case standard, video, music, browsing, drawing
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .standard: return "Everyday"
        case .video: return "Video editing"
        case .music: return "Music"
        case .browsing: return "Browsing"
        case .drawing: return "Drawing"
        }
    }

    public var symbol: String {
        switch self {
        case .standard: return "sun.max"
        case .video: return "film"
        case .music: return "music.note"
        case .browsing: return "safari"
        case .drawing: return "paintbrush.pointed"
        }
    }

    public var profile: Profile {
        switch self {
        case .standard:
            return .everywhereDefault
        case .video:
            return Profile(edges: [.bottom: .seek, .top: .undoRedo, .left: .zoom, .right: .volume],
                           corners: [.topLeft: .undo, .topRight: .mute, .bottomLeft: .playPause, .bottomRight: .fullScreen])
        case .music:
            return Profile(edges: [.bottom: .trackSkip, .top: .seek, .left: .brightness, .right: .volume],
                           corners: [.topLeft: .previousTrack, .topRight: .nextTrack, .bottomLeft: .playPause, .bottomRight: .mute])
        case .browsing:
            return Profile(edges: [.bottom: .history, .top: .tabs, .left: .zoom, .right: .scroll],
                           corners: [.topLeft: .reopenTab, .topRight: .newTab, .bottomLeft: .reload, .bottomRight: .closeTab])
        case .drawing:
            return Profile(edges: [.bottom: .undoRedo, .top: .brightness, .left: .brushSize, .right: .zoom],
                           corners: [.topLeft: .undo, .topRight: .fullScreen, .bottomLeft: .none, .bottomRight: .none])
        }
    }
}

/// Makes a quick slide cover more ground, up to `most` times, and leaves a slow one exact.
public enum SmartSpeed {
    public static let slow = 0.4, fast = 2.0, most = 2.5

    /// `delta` is a fraction of the trackpad, covered in `seconds`.
    public static func boost(_ delta: Double, seconds: Double) -> Double {
        guard seconds > 0 else { return delta }
        let speed = abs(delta) / seconds
        let f = min(max((speed - slow) / (fast - slow), 0), 1)
        return delta * (1 + f * (most - 1))
    }
}

/// Turns continuous slide distance into whole steps.
public struct StepAccumulator: Sendable {
    private var pending: Double = 0
    public init() {}

    /// Add distance and get back the number of steps to fire (negative means backwards).
    public mutating func add(_ delta: Double, stepSize: Double) -> Int {
        guard stepSize.isFinite, stepSize > 0 else { return 0 }
        pending += delta
        let steps = Int((pending / stepSize).rounded(.towardZero))
        pending -= Double(steps) * stepSize
        return steps
    }

    public mutating func reset() { pending = 0 }
}

// Store edge and corner maps as readable JSON objects ({"left": "brightness"}).
extension Edge: CodingKeyRepresentable {}
extension Corner: CodingKeyRepresentable {}
