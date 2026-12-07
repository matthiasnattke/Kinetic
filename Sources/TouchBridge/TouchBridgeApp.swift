import SwiftUI
import TouchBridgeCore

@main
struct TouchBridgeApp: App {
    @StateObject private var controller = TouchController()

    var body: some Scene {
        MenuBarExtra {
            MenuContent(controller: controller)
        } label: {
            Image(systemName: controller.isConnected
                  ? (controller.mode == .draw ? "pencil.tip" : controller.mode == .auto ? "hand.draw.fill" : "hand.point.up.left.fill")
                  : "hand.point.up.left")
        }
    }
}

struct MenuContent: View {
    @ObservedObject var controller: TouchController

    var body: some View {
        Text(controller.statusText)
        Text("Bildschirm: \(controller.displayName)")
        Divider()
        Picker("Modus", selection: $controller.mode) {
            Text("Automatisch – Stift zeichnet, Finger bedienen").tag(InputMode.auto)
            Text("Nur bedienen – alles wie ein Trackpad").tag(InputMode.standard)
            Text("Nur zeichnen – auch Finger zeichnen").tag(InputMode.draw)
        }
        .pickerStyle(.inline)
        Toggle("Touch aktiv", isOn: $controller.isEnabled)
        Divider()
        Text(controller.calibrationText)
        Button("Kalibrieren …") { controller.startCalibration() }
        Button("Kalibrierung zurücksetzen") { controller.resetCalibration() }
        if !controller.hasInputMonitoring || !controller.hasAccessibility {
            Divider()
            if !controller.hasInputMonitoring {
                Button("Eingabeüberwachung erlauben …") { controller.requestInputMonitoring() }
            }
            if !controller.hasAccessibility {
                Button("Bedienungshilfen erlauben …") { controller.requestAccessibility() }
            }
        }
        Divider()
        Button("Bildschirm neu suchen") {
            controller.updateDisplay()
            controller.refreshPermissions()
        }
        Button("TouchBridge beenden") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}
