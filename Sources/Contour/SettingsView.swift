import AppKit
import ContourCore
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        TabView {
            EverywhereTab()
                .tabItem { Label("Edges", systemImage: "rectangle.dashed") }
            AppsTab()
                .tabItem { Label("Per App", systemImage: "square.grid.2x2") }
            TapsTab()
                .tabItem { Label("Taps", systemImage: "hand.tap") }
            GeneralTab()
                .tabItem { Label("General", systemImage: "gearshape") }
        }
        .padding(20)
    }
}

// MARK: - Everywhere

struct EverywhereTab: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Slide a finger along an edge of the trackpad. Double-tap a corner.")
                .foregroundStyle(.secondary)
            TrackpadEditor(
                edge: { e in
                    Binding(
                        get: { model.settings.everywhere.edges[e] ?? SlideAction.none },
                        set: { model.settings.everywhere.edges[e] = $0 }
                    )
                },
                corner: { c in
                    Binding(
                        get: { model.settings.everywhere.corners[c] ?? TapAction.none },
                        set: { model.settings.everywhere.corners[c] = $0 }
                    )
                }
            )
            Spacer()
        }
    }
}

/// Pickers laid out around a drawing of the trackpad.
struct TrackpadEditor<EdgeValue: Hashable, CornerValue: Hashable>: View {
    let edge: (ContourCore.Edge) -> Binding<EdgeValue>
    let corner: (Corner) -> Binding<CornerValue>
    var edgeOptions: [(EdgeValue, String)]
    var cornerOptions: [(CornerValue, String)]

    var body: some View {
        Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                cornerPicker(.topLeft)
                edgePicker(.top)
                cornerPicker(.topRight)
            }
            GridRow {
                edgePicker(.left)
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.secondary.opacity(0.5), lineWidth: 1.5)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.secondary.opacity(0.07)))
                    .frame(width: 220, height: 140)
                    .overlay(Text("Trackpad").font(.caption).foregroundStyle(.tertiary))
                edgePicker(.right)
            }
            GridRow {
                cornerPicker(.bottomLeft)
                edgePicker(.bottom)
                cornerPicker(.bottomRight)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func edgePicker(_ e: ContourCore.Edge) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(e.title).font(.caption.weight(.medium))
            Picker(e.title, selection: edge(e)) {
                ForEach(edgeOptions, id: \.0) { Text($0.1).tag($0.0) }
            }
            .labelsHidden()
            .frame(width: 170)
            Text(e.forwardHint).font(.caption2).foregroundStyle(.tertiary)
        }
    }

    private func cornerPicker(_ c: Corner) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(c.title), double-tap").font(.caption.weight(.medium))
            Picker(c.title, selection: corner(c)) {
                ForEach(cornerOptions, id: \.0) { Text($0.1).tag($0.0) }
            }
            .labelsHidden()
            .frame(width: 150)
        }
    }
}

extension TrackpadEditor where EdgeValue == SlideAction, CornerValue == TapAction {
    init(edge: @escaping (ContourCore.Edge) -> Binding<SlideAction>, corner: @escaping (Corner) -> Binding<TapAction>) {
        self.edge = edge
        self.corner = corner
        edgeOptions = SlideAction.allCases.map { ($0, $0.title) }
        cornerOptions = TapAction.allCases.filter { $0 != .middleClick }.map { ($0, $0.title) }
    }
}

/// In a per-app profile, nil means "same as everywhere".
extension TrackpadEditor where EdgeValue == SlideAction?, CornerValue == TapAction? {
    init(edge: @escaping (ContourCore.Edge) -> Binding<SlideAction?>, corner: @escaping (Corner) -> Binding<TapAction?>) {
        self.edge = edge
        self.corner = corner
        edgeOptions = [(nil, "Same as everywhere")] + SlideAction.allCases.map { (Optional($0), $0.title) }
        cornerOptions = [(nil, "Same as everywhere")]
            + TapAction.allCases.filter { $0 != .middleClick }.map { (Optional($0), $0.title) }
    }
}

// MARK: - Per app

struct AppsTab: View {
    @EnvironmentObject var model: AppModel
    @State private var selection: String?

    var body: some View {
        HSplitView {
            VStack(spacing: 0) {
                List(selection: $selection) {
                    ForEach(model.settings.apps) { app in
                        HStack {
                            AppIcon(bundleID: app.bundleID)
                            Text(app.name)
                        }
                        .tag(app.bundleID)
                    }
                }
                HStack(spacing: 0) {
                    Menu {
                        ForEach(runningApps, id: \.bundleIdentifier) { app in
                            Button(app.localizedName ?? app.bundleIdentifier ?? "") {
                                guard let id = app.bundleIdentifier else { return }
                                model.addApp(bundleID: id, name: app.localizedName ?? id)
                                selection = id
                            }
                        }
                        Divider()
                        Button("Choose an App…") { chooseApp() }
                    } label: {
                        Image(systemName: "plus")
                    }
                    .menuStyle(.borderlessButton)
                    .frame(width: 30)
                    .help("Add an app")
                    Button {
                        if let s = selection { model.removeApp(s); selection = nil }
                    } label: { Image(systemName: "minus") }
                        .buttonStyle(.borderless)
                        .frame(width: 30)
                        .disabled(selection == nil)
                        .help("Remove the selected app")
                    Spacer()
                }
                .padding(4)
            }
            .frame(minWidth: 180, maxWidth: 220)

            Group {
                if let id = selection, model.settings.apps.contains(where: { $0.bundleID == id }) {
                    AppProfileEditor(bundleID: id)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "square.grid.2x2").font(.largeTitle).foregroundStyle(.tertiary)
                        Text("Give an app its own edges").font(.headline)
                        Text("For example, scrub video along the bottom edge in a player, or switch tabs along the top in a browser.")
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: 320)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .padding(.leading, 12)
        }
    }

    private var runningApps: [NSRunningApplication] {
        let existing = Set(model.settings.apps.map(\.bundleID))
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil && !existing.contains($0.bundleIdentifier!) }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK, let url = panel.url, let bundle = Bundle(url: url),
              let id = bundle.bundleIdentifier else { return }
        let name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        model.addApp(bundleID: id, name: name)
        selection = id
    }
}

struct AppProfileEditor: View {
    @EnvironmentObject var model: AppModel
    let bundleID: String

    private var index: Int? { model.settings.apps.firstIndex { $0.bundleID == bundleID } }

    var body: some View {
        if let i = index {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    AppIcon(bundleID: bundleID, size: 28)
                    Text("While \(model.settings.apps[i].name) is in front").font(.headline)
                }
                TrackpadEditor(
                    edge: { e in
                        Binding<SlideAction?>(
                            get: { model.settings.apps[i].profile.edges[e] },
                            set: { model.settings.apps[i].profile.edges[e] = $0 }
                        )
                    },
                    corner: { c in
                        Binding<TapAction?>(
                            get: { model.settings.apps[i].profile.corners[c] },
                            set: { model.settings.apps[i].profile.corners[c] = $0 }
                        )
                    }
                )
                .scaleEffect(0.92, anchor: .topLeading)
                Spacer()
            }
        }
    }
}

struct AppIcon: View {
    let bundleID: String
    var size: CGFloat = 18

    var body: some View {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                .resizable()
                .frame(width: size, height: size)
        } else {
            Image(systemName: "app.dashed").frame(width: size, height: size)
        }
    }
}

// MARK: - Taps

struct TapsTab: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Form {
            Section {
                Picker("Three-finger tap", selection: $model.settings.threeFingerTap) {
                    ForEach(TapAction.allCases) { Text($0.title).tag($0) }
                }
                Picker("Four-finger tap", selection: $model.settings.fourFingerTap) {
                    ForEach(TapAction.allCases) { Text($0.title).tag($0) }
                }
            } footer: {
                Text("Tap with the fingers together and lift without moving. If macOS already uses a three-finger tap for Look Up (System Settings > Trackpad), pick one or the other.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - General

struct GeneralTab: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Form {
            Section {
                Toggle("Open at login", isOn: $model.launchAtLogin)
                Toggle("Haptic ticks while sliding", isOn: $model.settings.haptics)
                Toggle("Keep the pointer still while sliding", isOn: $model.settings.holdPointer)
                VStack(alignment: .leading) {
                    Slider(value: $model.settings.edgeWidth, in: 0.04...0.12) {
                        Text("Edge width")
                    } minimumValueLabel: {
                        Text("Thin").font(.caption)
                    } maximumValueLabel: {
                        Text("Wide").font(.caption)
                    }
                    Text("A wider strip is easier to hit, but takes more of the trackpad from the pointer.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Section {
                LabeledContent("Accessibility") {
                    if model.hasAccessibility {
                        Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Allow…", action: model.openAccessibilitySettings)
                    }
                }
                LabeledContent("Trackpads found") {
                    HStack {
                        Text(model.trackpadCount < 0 ? "Unavailable" : "\(model.trackpadCount)")
                        Button("Look Again", action: model.startTouches).controlSize(.small)
                    }
                }
            }
            Section {
                Button("Reset Everything to Defaults", role: .destructive, action: model.resetToDefaults)
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Contour is free and open source, from studio nine.")
                        .foregroundStyle(.secondary)
                    Link("Get studio nine: more small Mac apps →", destination: URL(string: "https://getstudionine.com/?ref=contour")!)
                }
            }
        }
        .formStyle(.grouped)
    }
}
