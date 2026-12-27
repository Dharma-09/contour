import AppKit
import ContourCore
import SwiftUI
import UniformTypeIdentifiers

enum SettingsPane: String, CaseIterable, Identifiable {
    case edges, apps, taps, draw, general
    var id: Self { self }

    var title: String {
        switch self {
        case .edges: "Edges"
        case .apps: "Per App"
        case .taps: "Taps"
        case .draw: "Draw"
        case .general: "General"
        }
    }

    var symbol: String {
        switch self {
        case .edges: "rectangle.dashed"
        case .apps: "square.grid.2x2"
        case .taps: "hand.tap"
        case .draw: "scribble.variable"
        case .general: "gearshape"
        }
    }

    var tint: Color {
        switch self {
        case .edges: .blue
        case .apps: .purple
        case .taps: .orange
        case .draw: .pink
        case .general: .gray
        }
    }
}

/// The settings window, laid out like System Settings: a sidebar of panes and a grouped form.
struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @State private var pane: SettingsPane = .edges
    @State private var search = ""

    private var panes: [SettingsPane] {
        let q = search.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return SettingsPane.allCases }
        return SettingsPane.allCases.filter { $0.title.localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: Binding<SettingsPane?>(get: { pane }, set: { if let p = $0 { pane = p } })) {
                ForEach(panes) { p in
                    Label {
                        Text(p.title)
                    } icon: {
                        SettingsIcon(symbol: p.symbol, tint: p.tint)
                    }
                    .tag(p)
                }
            }
            .listStyle(.sidebar)
            .searchable(text: $search, placement: .sidebar)
            .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 260)
        } detail: {
            Group {
                switch pane {
                case .edges: EverywhereTab()
                case .apps: AppsTab()
                case .taps: TapsTab()
                case .draw: DrawTab()
                case .general: GeneralTab()
                }
            }
            .navigationTitle(pane.title)
        }
    }
}

/// A small coloured rounded square with a white symbol, as in System Settings.
struct SettingsIcon: View {
    let symbol: String
    let tint: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 20, height: 20)
            .background(tint.gradient, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
    }
}

// MARK: - Everywhere

struct EverywhereTab: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Form {
            Section {
                HStack(spacing: 8) {
                    ForEach(EdgeSet.allCases) { set in SetButton(set: set) }
                }
                if model.settings.ownSetup != nil {
                    Button("Bring Back My Own Setup") { model.settings.restoreOwnSetup() }
                }
            } header: {
                Text("Ready-made sets")
            } footer: {
                Text("One click sets every edge and corner below. Your own setup is kept, and apps with their own edges keep them.")
                    .foregroundStyle(.secondary)
            }
            Section {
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
                .padding(.vertical, 6)
            } header: {
                Text("Everywhere")
            } footer: {
                Text(model.settings.tapBeforeSlide ? "Tap an edge, then slide a finger along it. Double-tap a corner." : "Slide a finger along an edge of the trackpad. Double-tap a corner.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
    }
}

struct SetButton: View {
    @EnvironmentObject var model: AppModel
    let set: EdgeSet

    var body: some View {
        let on = model.settings.activeSet == set
        Button { model.settings.use(set) } label: {
            VStack(spacing: 5) {
                Image(systemName: set.symbol).font(.system(size: 17, weight: .medium)).frame(height: 20)
                Text(set.title).font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(on ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(on ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color.primary.opacity(0.06)),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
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
                Text("Trackpad").font(.caption).foregroundStyle(.tertiary)
                    .frame(width: 220, height: 140)
                    .glassCard(cornerRadius: 18)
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
        Form {
            Section {
                if model.settings.apps.isEmpty {
                    VStack(spacing: 6) {
                        Text("Give an app its own edges").font(.headline)
                        Text("For example, scrub video along the bottom edge in a player, or switch tabs along the top in a browser.")
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                ForEach(model.settings.apps) { app in
                    HStack(spacing: 10) {
                        AppIcon(bundleID: app.bundleID, size: 22)
                        Text(app.name)
                        Spacer()
                        if selection == app.bundleID {
                            Image(systemName: "checkmark").foregroundStyle(.tint)
                        }
                        Button {
                            if selection == app.bundleID { selection = nil }
                            model.removeApp(app.bundleID)
                        } label: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .help("Remove \(app.name)")
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { selection = app.bundleID }
                }
            } header: {
                HStack {
                    Text("Apps")
                    Spacer()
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
                        Text("Add App")
                    }
                    .menuStyle(.button)
                    .controlSize(.small)
                    .fixedSize()
                }
            } footer: {
                Text("Pick an app to set what its edges and corners do while it's in front.")
                    .foregroundStyle(.secondary)
            }

            if let id = selection, model.settings.apps.contains(where: { $0.bundleID == id }) {
                AppProfileEditor(bundleID: id)
            }
        }
        .formStyle(.grouped)
        .onAppear { if selection == nil { selection = model.settings.apps.first?.bundleID } }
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
            Section {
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
                .padding(.vertical, 6)
            } header: {
                Text("While \(model.settings.apps[i].name) is in front")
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
        .toggleStyle(.switch)
    }
}

// MARK: - General

struct GeneralTab: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Form {
            Section {
                Toggle("Open at login", isOn: $model.launchAtLogin)
                StudioNineUpdateRows()
                Toggle("Haptic ticks while sliding", isOn: $model.settings.haptics)
                Toggle("Keep the pointer still while sliding", isOn: $model.settings.holdPointer)
                Toggle("Slide faster to go further", isOn: $model.settings.smartSpeed)
            }
            Section {
                Toggle("Accidental touch protection", isOn: $model.settings.tapBeforeSlide)
            } footer: {
                Text("Tap an edge, then slide along it within a moment. Brushing an edge by chance does nothing. Corners always need a double-tap.")
                    .foregroundStyle(.secondary)
            }
            Section {
                Slider(value: $model.settings.edgeWidth, in: 0.04...0.12) {
                    Text("Edge width")
                } minimumValueLabel: {
                    Text("Thin")
                } maximumValueLabel: {
                    Text("Wide")
                }
            } footer: {
                Text("A wider strip is easier to hit, but takes more of the trackpad from the pointer.")
                    .foregroundStyle(.secondary)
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
                    Link("How Contour works →", destination: URL(string: "https://getstudionine.com/contour")!)
                    Link("Get studio nine: more small Mac apps →", destination: URL(string: "https://getstudionine.com/?ref=contour")!)
                }
            }
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
    }
}
