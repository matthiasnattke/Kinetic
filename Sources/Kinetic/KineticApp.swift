import SwiftUI
import KineticCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let controller = TouchController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let d = UserDefaults.standard
        // Startoption -appearance light|dark, für Bildschirmfotos unabhängig vom Systemmodus
        if let look = d.string(forKey: "appearance") {
            NSApp.appearance = NSAppearance(named: look == "dark" ? .darkAqua : .aqua)
        }
        if d.bool(forKey: "openFeedback") {
            // Startoption -openFeedback YES, zum Prüfen der Gestaltung
            WindowManager.shared.showFeedback(controller)
        } else if let tab = d.string(forKey: "openSettings").flatMap(SettingsTab.init(rawValue:)) {
            // Startoption -openSettings <Tab>, zum Prüfen der Gestaltung
            WindowManager.shared.showSettings(controller, tab: tab)
        } else if !d.bool(forKey: "onboardingDone") || d.object(forKey: "onboardingPage") != nil {
            WindowManager.shared.showOnboarding(controller)
        }
    }
}

@main
struct KineticApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            MenuContent(controller: delegate.controller)
        } label: {
            MenuIcon(controller: delegate.controller)
        }
    }
}

struct MenuIcon: View {
    @ObservedObject var controller: TouchController

    var body: some View {
        Image(systemName: controller.isConnected
              ? (controller.mode == .draw ? "pencil.tip" : controller.mode == .auto ? "hand.draw.fill" : "hand.point.up.left.fill")
              : "hand.point.up.left")
            .accessibilityLabel(Text(verbatim: "Kinetic: \(controller.statusText)"))
    }
}

struct MenuContent: View {
    @ObservedObject var controller: TouchController

    var body: some View {
        if controller.easyMode { easy } else { full }
    }

    /// Einfacher Modus: nur das Nötigste
    @ViewBuilder private var easy: some View {
        Text(controller.statusText)
        Divider()
        Button("Kinetic öffnen …") { WindowManager.shared.showSettings(controller) }
            .keyboardShortcut(",")
        Toggle("Touch aktiv", isOn: $controller.isEnabled)
        Divider()
        Toggle("Einfacher Modus", isOn: $controller.easyMode)
        Button("Kontakt & Feedback …") { WindowManager.shared.showFeedback(controller) }
        Button("Kinetic beenden") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }

    @ViewBuilder private var full: some View {
        Text(controller.statusText)
        if !controller.foreignDriver.isEmpty {
            Button("Anderer Touch-Treiber aktiv – ausschalten …") {
                WindowManager.shared.showSettings(controller)
                ForeignDriverCheck.openSettings()
            }
        }
        Text("Bildschirm: \(controller.displayName)")
        if let name = controller.spaceMouseDevice {
            Text(controller.spaceMousePausedFor.map { "SpaceMouse: Pause in \($0)" } ?? "SpaceMouse: \(name)")
        }
        Divider()
        Picker("Modus", selection: $controller.mode) {
            Text("Automatisch – Stift zeichnet, Finger bedienen").tag(InputMode.auto)
            Text("Nur bedienen – alles wie ein Trackpad").tag(InputMode.standard)
            Text("Nur zeichnen – auch Finger zeichnen").tag(InputMode.draw)
        }
        .pickerStyle(.inline)
        Toggle("Touch aktiv", isOn: $controller.isEnabled)
        Toggle("Mit dem Mac starten", isOn: $controller.launchAtLogin)
        Toggle("Einfacher Modus", isOn: $controller.easyMode)
        Button("Gesten und Einstellungen …") { WindowManager.shared.showSettings(controller) }
            .keyboardShortcut(",")
        Button("Einführung zeigen …") { WindowManager.shared.showOnboarding(controller) }
        Button("Barrierefreiheit …") { WindowManager.shared.showSettings(controller, tab: .access) }
        Button("Kontakt & Feedback …") { WindowManager.shared.showFeedback(controller) }
        Button("Über Kinetic …") { WindowManager.shared.showSettings(controller, tab: .about) }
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
        Button("Kinetic beenden") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}
