import AppKit
import SwiftUI
import KineticCore

/// Vollbild-Fenster auf dem Touch-Display mit einem Zielkreuz pro Schritt.
@MainActor
final class CalibrationWindow {
    private var window: NSWindow?
    private let model = CalibrationViewModel()
    var onCancel: (() -> Void)?

    func show(on displayID: CGDirectDisplayID) {
        let screen = NSScreen.screens.first {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == displayID
        } ?? NSScreen.main
        guard let screen else { return }
        let w = KeyWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        w.level = .screenSaver
        w.isOpaque = true
        w.backgroundColor = .black
        w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        w.contentView = NSHostingView(rootView: CalibrationView(model: model).keepsLeftToRight())  // Kreuze sitzen an echten Bildschirmstellen
        w.onEscape = { [weak self] in self?.onCancel?() }
        w.setFrame(screen.frame, display: true)
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
        window = w
    }

    func update(step: Int, total: Int, target: Point, hint: String? = nil) {
        model.step = step
        model.total = total
        model.target = target
        model.hint = hint
        Access.announce([hint, String(localized: "Punkt \(step + 1) von \(total) · Esc bricht ab")].compactMap { $0 }.joined(separator: " "))
    }

    func close() {
        window?.orderOut(nil)
        window = nil
    }

    private final class KeyWindow: NSWindow {
        var onEscape: (() -> Void)?
        override var canBecomeKey: Bool { true }
        override func keyDown(with event: NSEvent) {
            if event.keyCode == 53 { onEscape?() } else { super.keyDown(with: event) }
        }
    }
}

@MainActor
final class CalibrationViewModel: ObservableObject {
    @Published var step = 0
    @Published var total = Calibration.targets.count
    @Published var target = Point(0.1, 0.1)
    @Published var hint: String?
}

struct CalibrationView: View {
    @ObservedObject var model: CalibrationViewModel

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(red: 0.06, green: 0.08, blue: 0.14)
                VStack(spacing: 10) {
                    Text("Touch kalibrieren")
                        .font(.system(size: 34, weight: .semibold))
                    Text("Tippe mit Finger oder Stift genau auf die Mitte des Kreuzes und halte kurz.")
                        .font(Bauhaus.text(20))
                    Text("Punkt \(model.step + 1) von \(model.total) · Esc bricht ab")
                        .font(Bauhaus.text(16))
                        .foregroundStyle(.secondary)
                    if let hint = model.hint {
                        Text(hint)
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(.orange)
                    }
                }
                .foregroundStyle(.white)
                .position(x: geo.size.width / 2, y: geo.size.height * (model.target.y > 0.4 && model.target.y < 0.6 ? 0.3 : 0.5))

                Crosshair()
                    .position(x: geo.size.width * model.target.x, y: geo.size.height * model.target.y)
                    .animation(.easeInOut(duration: 0.25), value: model.step)
            }
        }
        .ignoresSafeArea()
    }
}

private struct Crosshair: View {
    var body: some View {
        ZStack {
            Circle().stroke(Color(red: 0.18, green: 0.42, blue: 1), lineWidth: 3).frame(width: 64, height: 64)
            Rectangle().fill(.white).frame(width: 90, height: 2)
            Rectangle().fill(.white).frame(width: 2, height: 90)
            Circle().fill(Color(red: 0.94, green: 0.31, blue: 0.24)).frame(width: 8, height: 8)
        }
    }
}
