import AppKit
import ContourCore
import SwiftUI

/// Draw to act: follows a drawing on the trackpad while its keys are held, shows it on the screen,
/// reads the letter and hands over what it does. Lives on the main thread.
final class DrawController: ObservableObject {
    static let shared = DrawController()

    /// The drawing so far, for the panel and the Settings preview.
    @Published private(set) var ink: LetterReader.Strokes = []
    /// What the last drawing came to.
    @Published private(set) var result: Result?
    /// The letter whose handwriting is being taught, if any. The next drawing is a sample, not an action.
    @Published var teaching: String?

    struct Result: Equatable {
        var letter: String?
        var text: String
    }

    var letters: [DrawnLetter] = []
    var onRead: ((DrawnLetter) -> Void)?
    var onTaught: ((String, LetterReader.Strokes) -> Void)?

    private var panel: NSPanel?
    private var drawing = false
    private var hide: DispatchWorkItem?

    /// A drawing shorter than this is a resting finger or a shortcut with the same keys.
    static let least = 0.12

    func update(_ strokes: LetterReader.Strokes) {
        if !drawing {
            drawing = true
            result = nil
            hide?.cancel()
            Input.holdPointer(true)
        }
        ink = strokes
        if panel?.isVisible != true, LetterReader.length(strokes) > Self.least { showPanel() }
    }

    func cancel() {
        guard drawing else { return }
        end()
        ink = []
        panel?.orderOut(nil)
    }

    func finish(_ strokes: LetterReader.Strokes) {
        guard drawing else { return }
        end()
        guard LetterReader.length(strokes) > Self.least else {
            ink = []
            panel?.orderOut(nil)
            return
        }
        ink = strokes
        if let letter = teaching {
            teaching = nil
            onTaught?(letter, strokes)
            show(Result(letter: letter, text: "Learned your \(letter)"))
            return
        }
        guard let letter = LetterReader.read(strokes, choices: letters.map { ($0.letter, $0.samples) }),
              let drawn = letters.first(where: { $0.letter == letter }) else {
            show(Result(letter: nil, text: "No letter recognised"))
            return
        }
        show(Result(letter: letter, text: drawn.target.title))
        onRead?(drawn)
    }

    private func end() {
        drawing = false
        Input.holdPointer(false)
    }

    private func show(_ result: Result) {
        self.result = result
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.drawing else { return }
            self.panel?.orderOut(nil)
            self.ink = []
            self.result = nil
        }
        hide = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9, execute: work)
    }

    private func showPanel() {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
        let area = screen.visibleFrame
        panel.setFrameOrigin(NSPoint(x: area.midX - panel.frame.width / 2, y: area.minY + 90))
        panel.orderFrontRegardless()
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 260, height: 210),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.contentView = NSHostingView(rootView: InkPanel(draw: self))
        return panel
    }
}

struct InkPanel: View {
    @ObservedObject var draw: DrawController

    var body: some View {
        VStack(spacing: 8) {
            InkView(strokes: draw.ink)
                .stroke(draw.result.map { $0.letter == nil ? Color.secondary : Color.accentColor } ?? Color.primary,
                        style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                .frame(width: 208, height: 130)
            Text(draw.result?.text ?? " ")
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)
        }
        .padding(16)
        .frame(width: 240, height: 190)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(10)
    }
}

/// The drawing, where it was drawn on the trackpad.
struct InkView: Shape {
    let strokes: LetterReader.Strokes

    func path(in rect: CGRect) -> Path {
        var path = Path()
        func place(_ p: InkPoint) -> CGPoint {
            CGPoint(x: rect.minX + p.x / InkCapture.aspect * rect.width, y: rect.maxY - p.y * rect.height)
        }
        for stroke in strokes {
            guard let first = stroke.first else { continue }
            path.move(to: place(first))
            for p in stroke.dropFirst() { path.addLine(to: place(p)) }
        }
        return path
    }
}

/// The names of the user's shortcuts, asked for when Settings needs them.
final class ShortcutNames: ObservableObject {
    @Published private(set) var names: [String] = []

    func load() {
        guard names.isEmpty else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
            p.arguments = ["list"]
            let out = Pipe()
            p.standardOutput = out
            p.standardError = FileHandle.nullDevice
            guard (try? p.run()) != nil else { return }
            let data = out.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            let names = String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init)
                .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            DispatchQueue.main.async { self.names = names }
        }
    }
}
