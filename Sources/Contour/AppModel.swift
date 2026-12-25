import AppKit
import ApplicationServices
import ContourCore
import ServiceManagement
import SwiftUI

/// Everything here runs on the main thread (notifications use the main queue).
final class AppModel: ObservableObject {
    @Published var settings: ContourSettings {
        didSet {
            guard settings != oldValue else { return }
            save()
            apply()
        }
    }
    @Published private(set) var hasAccessibility = AXIsProcessTrusted()
    @Published private(set) var trackpadCount: Int32 = 0
    @Published private(set) var frontApp: (name: String, bundleID: String)?
    @Published private(set) var lastActivity: String?
    @Published var launchAtLogin: Bool = SMAppService.mainApp.status == .enabled {
        didSet { setLaunchAtLogin(launchAtLogin) }
    }

    let isPreview: Bool
    private let dispatcher = ActionDispatcher()
    private var permissionTimer: Timer?
    private var activityClear: DispatchWorkItem?
    private static let settingsKey = "settings.v1"

    init() {
        isPreview = false
        if let data = UserDefaults.standard.data(forKey: Self.settingsKey),
           let saved = try? JSONDecoder().decode(ContourSettings.self, from: data) {
            settings = saved
        } else {
            settings = ContourSettings()
        }
        dispatcher.onActivity = { [weak self] text in self?.showActivity(text) }
        TouchEngine.shared.onEvents = { [weak self] events in self?.dispatcher.handle(events) }
        TouchEngine.shared.onInk = { [weak self] ink in self?.follow(ink) }
        DrawController.shared.onRead = { [weak self] letter in self?.dispatcher.act(on: letter) }
        DrawController.shared.onTaught = { [weak self] letter, strokes in self?.learn(letter, from: strokes) }
        apply()
        startTouches()
        watchFrontApp()
        watchWake()
        watchPermission(prompt: true)
    }

    /// For screenshots (`--showcase`): sample state, and no trackpad, permission or
    /// login item work.
    init(preview: Void) {
        isPreview = true
        settings = ContourSettings()
        hasAccessibility = true
        trackpadCount = 1
        frontApp = ("Safari", "com.apple.Safari")
    }

    /// For `--demo`: shows the given front app and activity line.
    func previewShow(front: (name: String, bundleID: String), activity: String?) {
        guard isPreview else { return }
        if frontApp?.bundleID != front.bundleID { frontApp = front }
        if lastActivity != activity { lastActivity = activity }
    }

    // MARK: - Settings

    private func save() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: Self.settingsKey)
        }
    }

    private func apply() {
        dispatcher.settings = settings
        TouchEngine.shared.setEdgeWidth(settings.edgeWidth)
        TouchEngine.shared.setTapBeforeSlide(settings.tapBeforeSlide)
        DrawController.shared.letters = settings.letters
        TouchEngine.shared.setDrawKeys(settings.enabled && !settings.letters.isEmpty ? settings.drawKeys : nil)
    }

    // MARK: - Draw to act

    private func follow(_ ink: TouchEngine.Ink) {
        switch ink {
        case let .drawn(strokes): DrawController.shared.update(strokes)
        case .cancelled: DrawController.shared.cancel()
        case let .finished(strokes): DrawController.shared.finish(strokes)
        }
    }

    private func learn(_ letter: String, from strokes: LetterReader.Strokes) {
        guard let i = settings.letters.firstIndex(where: { $0.letter == letter }) else { return }
        settings.letters[i].learn(strokes)
    }

    func resetToDefaults() {
        settings = ContourSettings()
    }

    /// Profile for the front app, creating one if needed.
    func addApp(bundleID: String, name: String) {
        guard !settings.apps.contains(where: { $0.bundleID == bundleID }) else { return }
        settings.apps.append(AppProfile(bundleID: bundleID, name: name, profile: Profile()))
    }

    func removeApp(_ bundleID: String) {
        settings.apps.removeAll { $0.bundleID == bundleID }
    }

    /// Edges the front app changes, for the menu's "In Safari: top edge switches tabs" line.
    var frontAppOverrides: [String] {
        guard let id = frontApp?.bundleID, let app = settings.apps.first(where: { $0.bundleID == id }) else { return [] }
        let edges = ContourCore.Edge.allCases.compactMap { e in app.profile.edges[e].map { "\(e.title): \($0.title)" } }
        let corners = Corner.allCases.compactMap { c in app.profile.corners[c].map { "\(c.title): \($0.title)" } }
        return edges + corners
    }

    // MARK: - Trackpads

    func startTouches() {
        trackpadCount = TouchEngine.shared.start()
    }

    private func watchWake() {
        let center = NSWorkspace.shared.notificationCenter
        // Trackpads are new devices after sleep, and a Magic Trackpad can connect any time.
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                self?.startTouches()
                self?.watchPermission(prompt: false)
            }
        }
    }

    // MARK: - Front app

    private func watchFrontApp() {
        update(front: NSWorkspace.shared.frontmostApplication)
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            self?.update(front: app)
        }
    }

    private func update(front app: NSRunningApplication?) {
        guard let app, let id = app.bundleIdentifier else { return }
        if id == Bundle.main.bundleIdentifier { return }  // keep the app the user came from
        frontApp = (app.localizedName ?? id, id)
        dispatcher.frontBundleID = id
    }

    private func showActivity(_ text: String) {
        lastActivity = text
        activityClear?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.lastActivity = nil }
        activityClear = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: work)
    }

    // MARK: - Permission

    func watchPermission(prompt: Bool) {
        guard !isPreview else { return }
        if prompt && !AXIsProcessTrusted() {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        }
        refreshPermission()
        // Only poll while waiting for the user to allow it; once allowed, stop, to save battery.
        guard !hasAccessibility, permissionTimer == nil else { return }
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.refreshPermission() }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        permissionTimer = timer
    }

    func refreshPermission() {
        hasAccessibility = AXIsProcessTrusted()
        guard hasAccessibility else { return }
        ClickGuard.shared.install()
        permissionTimer?.invalidate()
        permissionTimer = nil
    }

    func openAccessibilitySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }

    // MARK: - Login item

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Contour: launch at login failed: \(error)")
        }
    }
}
