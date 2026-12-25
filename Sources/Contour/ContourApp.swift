import AppKit
import ContourCore
import SwiftUI

@main
enum Main {
    @MainActor
    static func main() {
        if let demo = Showcase.demoRequest {
            let model = AppModel(preview: ())
            Showcase.record(path: demo.path, dark: demo.dark, duration: 13, step: { ContourDemo.step(model, at: $0) }) {
                MenuView().environmentObject(model)
            }
        }
        if let shot = Showcase.request {
            Showcase.run(path: shot.path, dark: shot.dark) {
                MenuView().environmentObject(AppModel(preview: ()))
            }
        }
        StudioNineUpdate.shared.start(name: "Contour")
        ContourApp.main()
    }
}

struct ContourApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            MenuView()
                .environmentObject(model)
        } label: {
            Image(systemName: model.settings.enabled ? "rectangle.dashed" : "rectangle.slash")
        }
        .menuBarExtraStyle(.window)

        Window("Contour Settings", id: "settings") {
            SettingsView()
                .environmentObject(model)
                .frame(minWidth: 820, minHeight: 600)
        }
        .windowToolbarStyle(.unified)
        .defaultSize(width: 860, height: 640)
    }
}

struct MenuView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Contour").font(.headline)
                Spacer()
                Toggle("", isOn: $model.settings.enabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .help(model.settings.enabled ? "Turn Contour off" : "Turn Contour on")
            }

            if !model.hasAccessibility {
                Notice(
                    symbol: "hand.raised",
                    text: "Contour needs Accessibility access to change volume and brightness and to send shortcuts.",
                    button: "Open Privacy Settings…",
                    action: model.openAccessibilitySettings
                )
            }

            if model.trackpadCount < 0 {
                Notice(symbol: "exclamationmark.triangle",
                       text: "This version of macOS doesn't let Contour read the trackpad.",
                       button: nil, action: {})
            } else if model.trackpadCount == 0 {
                Notice(symbol: "rectangle.dashed",
                       text: "No trackpad found. Connect a Magic Trackpad, then try again.",
                       button: "Try Again", action: model.startTouches)
            }

            TrackpadMiniMap()

            if let front = model.frontApp {
                let overrides = model.frontAppOverrides
                VStack(alignment: .leading, spacing: 4) {
                    Text(overrides.isEmpty ? "In \(front.name): your usual edges" : "In \(front.name):")
                        .font(.subheadline.weight(.medium))
                    ForEach(overrides, id: \.self) { Text($0).font(.caption).foregroundStyle(.secondary) }
                    if overrides.isEmpty {
                        Button("Give \(front.name) its own edges…") {
                            model.addApp(bundleID: front.bundleID, name: front.name)
                            showSettings()
                        }
                        .buttonStyle(.link)
                        .font(.caption)
                    }
                }
            }

            if let activity = model.lastActivity {
                Label(activity, systemImage: "hand.point.up.left")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .transition(.opacity)
            }

            Divider()
            HStack {
                Button("Settings…") { showSettings() }
                    .keyboardShortcut(",")
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            }
            StudioNineFooter(app: "Contour")
        }
        .padding(14)
        .frame(width: 300)
        .glassGroup()
        .animation(.easeOut(duration: 0.2), value: model.lastActivity)
        .onAppear { model.watchPermission(prompt: false) }
    }

    private func showSettings() {
        openWindow(id: "settings")
        NSApp.activate(ignoringOtherApps: true)
    }
}

/// A small picture of the trackpad with what each edge does right now.
struct TrackpadMiniMap: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let id = model.frontApp?.bundleID
        let s = model.settings
        ZStack {
            VStack {
                label(s.slideAction(for: .top, bundleID: id))
                Spacer()
                label(s.slideAction(for: .bottom, bundleID: id))
            }
            .padding(.vertical, 6)
            HStack {
                label(s.slideAction(for: .left, bundleID: id)).rotationEffect(.degrees(-90)).fixedSize().frame(width: 18)
                Spacer()
                label(s.slideAction(for: .right, bundleID: id)).rotationEffect(.degrees(90)).fixedSize().frame(width: 18)
            }
            .padding(.horizontal, 6)
        }
        .frame(height: 130)
        .glassCard(cornerRadius: 14)
        .accessibilityElement(children: .combine)
    }

    private func label(_ action: SlideAction) -> some View {
        Text(action == .none ? "–" : action.title)
            .font(.caption2)
            .foregroundStyle(action == .none ? HierarchicalShapeStyle.tertiary : HierarchicalShapeStyle.secondary)
            .lineLimit(1)
    }
}

struct Notice: View {
    let symbol: String
    let text: String
    let button: String?
    let action: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol).foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 6) {
                Text(text).font(.caption).fixedSize(horizontal: false, vertical: true)
                if let button { Button(button, action: action).controlSize(.small) }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 12, tint: .orange)
    }
}

/// "Free to use" with a link to the studio nine apps.
struct StudioNineFooter: View {
    let app: String

    var body: some View {
        HStack(spacing: 4) {
            Text("\(app) is free to use.")
                .foregroundStyle(.secondary)
            Link("Get studio nine →", destination: URL(string: "https://getstudionine.com/?ref=\(app.lowercased())")!)
                .help("More small Mac apps from studio nine")
        }
        .font(.caption)
    }
}
