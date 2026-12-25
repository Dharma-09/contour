import AppKit
import ContourCore
import SwiftUI
import UniformTypeIdentifiers

/// Settings > Draw: which letters do what, and teaching Contour your handwriting.
struct DrawTab: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject private var draw = DrawController.shared
    @StateObject private var shortcuts = ShortcutNames()

    private var unused: [String] {
        let used = Set(model.settings.letters.map(\.letter))
        return LetterReader.alphabet.filter { !used.contains($0) }
    }

    var body: some View {
        Form {
            Section {
                Picker("Hold while drawing", selection: $model.settings.drawKeys) {
                    ForEach(DrawKeys.allCases) { Text($0.title).tag($0) }
                }
            } footer: {
                Text("Hold \(model.settings.drawKeys.short), draw a capital letter with one finger, then let go of the keys. You can lift your finger between strokes.")
                    .foregroundStyle(.secondary)
            }
            Section {
                if model.settings.letters.isEmpty {
                    VStack(spacing: 6) {
                        Text("Draw a letter, open an app").font(.headline)
                        Text("For example, S for Safari, M for Music, or W for a shortcut that sets up your work.")
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                ForEach($model.settings.letters) { $letter in
                    LetterRow(letter: $letter, shortcuts: shortcuts.names, unused: unused) {
                        model.settings.letters.removeAll { $0.letter == letter.letter }
                    }
                }
            } header: {
                HStack {
                    Text("Letters")
                    Spacer()
                    Menu("Add Letter") {
                        ForEach(unused, id: \.self) { l in Button(l) { add(l) } }
                    }
                    .menuStyle(.button)
                    .controlSize(.small)
                    .fixedSize()
                    .disabled(unused.isEmpty)
                }
            } footer: {
                Text("If a letter isn't recognised the way you write it, choose Teach and draw it once or twice.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear { shortcuts.load() }
        .onDisappear { draw.teaching = nil }
    }

    private func add(_ letter: String) {
        model.settings.letters.append(DrawnLetter(letter: letter, target: .action(.none)))
        model.settings.letters.sort { $0.letter < $1.letter }
    }
}

private struct LetterRow: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject private var draw = DrawController.shared
    @Binding var letter: DrawnLetter
    let shortcuts: [String]
    let unused: [String]
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(letter.letter)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .frame(width: 28, height: 28)
                .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            Menu {
                Button("Choose an App…", action: chooseApp)
                if !shortcuts.isEmpty {
                    Menu("Run a Shortcut") {
                        ForEach(shortcuts, id: \.self) { name in Button(name) { letter.target = .shortcut(name) } }
                    }
                }
                Button("Open a Website…", action: chooseWebsite)
                Menu("Do") {
                    ForEach(TapAction.allCases) { action in Button(action.title) { letter.target = .action(action) } }
                }
            } label: {
                Text(letter.target.title)
            }
            .fixedSize()
            Spacer()
            if draw.teaching == letter.letter {
                Text("Hold \(model.settings.drawKeys.short) and draw it").foregroundStyle(.tint)
                Button("Cancel") { draw.teaching = nil }
            } else {
                if !letter.samples.isEmpty {
                    Text("Taught").font(.caption).foregroundStyle(.secondary)
                }
                Button("Teach") { draw.teaching = letter.letter }
                    .help("Draw \(letter.letter) the way you write it")
            }
            Menu {
                if !letter.samples.isEmpty {
                    Button("Forget My Handwriting") { letter.samples = [] }
                }
                Button("Remove \(letter.letter)", role: .destructive, action: remove)
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("More for \(letter.letter)")
        }
        .controlSize(.small)
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK, let url = panel.url, let id = Bundle(url: url)?.bundleIdentifier else { return }
        let name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        letter.target = .app(bundleID: id, name: name)
    }

    private func chooseWebsite() {
        let alert = NSAlert()
        alert.messageText = "Which website should \(letter.letter) open?"
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.placeholderString = "example.com"
        if case let .website(address) = letter.target { field.stringValue = address }
        alert.accessoryView = field
        alert.addButton(withTitle: "Set")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        while alert.runModal() == .alertFirstButtonReturn {
            if DrawTarget.webAddress(field.stringValue) != nil {
                letter.target = .website(field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
                return
            }
            alert.informativeText = "That doesn't look like a web address."
        }
    }
}
