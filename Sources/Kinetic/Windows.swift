import AppKit
import SwiftUI
import KineticCore

/// Öffnet Einstellungen und Einführung als eigene Fenster (die App selbst lebt in der Menüleiste).
@MainActor
final class WindowManager {
    static let shared = WindowManager()

    private var settings: NSWindow?
    private var onboarding: NSWindow?
    private var onboardingFrame: NSRect?
    private var feedback: NSWindow?
    private let settingsModel = SettingsModel()

    func showSettings(_ controller: TouchController, tab: SettingsTab = .gestures) {
        settingsModel.tab = tab
        if settings == nil {
            let root = SettingsRoot(controller: controller, model: settingsModel)
            let w = makeWindow(title: "Kinetic", size: NSSize(width: 980, height: 760), content: root)
            w.center()
            settings = w
        }
        present(settings)
    }

    func showFeedback(_ controller: TouchController) {
        // Nach dem Schließen neu aufbauen, damit Auswahl und Hinweise wieder am Anfang stehen
        if feedback?.isVisible != true, feedback?.isMiniaturized != true {
            let w = makeWindow(title: String(localized: "Kontakt & Feedback"), size: NSSize(width: 680, height: 760),
                               content: FeedbackView(controller: controller))
            w.center()
            feedback = w
        }
        present(feedback)
    }

    /// Einführung überspringen und gleich in den einfachen Modus: der führt selbst durch Erlaubnisse und Verbindung.
    func startEasyMode(_ controller: TouchController) {
        controller.easyMode = true
        UserDefaults.standard.set(true, forKey: "onboardingDone")
        onboarding?.close()
        onboarding = nil
        showSettings(controller)
    }

    func showOnboarding(_ controller: TouchController) {
        if onboarding == nil {
            let root = OnboardingView(controller: controller) { [weak self] in
                UserDefaults.standard.set(true, forKey: "onboardingDone")
                self?.onboarding?.close()
                self?.onboarding = nil
            }
            // Auf dem Touch-Display öffnen – dort steht man ja
            let screen = NSScreen.screens.first {
                ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == controller.displayID
            } ?? NSScreen.main
            // Mittig auf der Tafel, nicht bildschirmfüllend – angenehmer fürs Auge und gut erreichbar
            let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            let size = NSSize(width: min(1240, visible.width * 0.9), height: min(800, visible.height * 0.9))
            let frame = NSRect(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2,
                               width: size.width, height: size.height)
            let w = makeWindow(title: String(localized: "Willkommen"), size: size, content: root)
            w.setFrame(frame, display: false)
            onboarding = w
            onboardingFrame = frame
        }
        present(onboarding)
        // SwiftUI passt die Größe beim ersten Anzeigen noch an – danach erneut mittig ausrichten
        if let frame = onboardingFrame {
            onboarding?.setFrame(frame, display: true)
            DispatchQueue.main.async { [weak self] in self?.onboarding?.setFrame(frame, display: true) }
        }
    }

    private func makeWindow<V: View>(title: String, size: NSSize, content: V) -> NSWindow {
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                         styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                         backing: .buffered, defer: false)
        w.title = title
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.isMovableByWindowBackground = true
        w.isReleasedWhenClosed = false
        // Arabisch und Hebräisch: ganzes Fenster gespiegelt (Übungsflächen und Zeichnungen ausgenommen)
        let host = NSHostingView(rootView: AccessRoot { content })
        // Nur die Mindestgröße vorgeben – sonst vergrößert die Wunschgröße des Inhalts das Fenster über den Bildschirm hinaus
        host.sizingOptions = [.minSize]
        w.contentView = host
        w.setContentSize(size)
        return w
    }

    private func present(_ w: NSWindow?) {
        NSApp.activate(ignoringOtherApps: true)
        w?.makeKeyAndOrderFront(nil)
    }
}

enum SettingsTab: String, CaseIterable, Identifiable {
    case gestures = "Gesten"
    case pen = "Stift & Hand"
    case calibration = "Kalibrierung"
    case spaceMouse = "SpaceMouse"
    case access = "Barrierefreiheit"
    case about = "Über"

    var id: String { rawValue }
    /// Angezeigter Name (rawValue bleibt die Kennung für -openSettings)
    var title: String {
        switch self {
        case .gestures: String(localized: "Gesten")
        case .pen: String(localized: "Stift & Hand")
        case .calibration: String(localized: "Kalibrierung")
        case .spaceMouse: "SpaceMouse"
        case .access: String(localized: "Barrierefreiheit")
        case .about: String(localized: "Über")
        }
    }
    var color: Color {
        switch self {
        case .gestures: Bauhaus.red
        case .pen: Bauhaus.yellow
        case .calibration: Bauhaus.blue
        case .spaceMouse: Bauhaus.ink
        case .access: Bauhaus.blue
        case .about: Bauhaus.paper
        }
    }
}

@MainActor
final class SettingsModel: ObservableObject {
    @Published var tab: SettingsTab = .gestures
}

struct SettingsRoot: View {
    @ObservedObject var controller: TouchController
    @ObservedObject var model: SettingsModel

    var body: some View {
        Group {
            if controller.easyMode { SimpleView(controller: controller) } else { full }
        }
        .font(Bauhaus.text(13))  // für alles ohne eigene Schrift, etwa Schalter
        .id(controller.textScale)  // Schriften neu aufbauen
        .frame(minWidth: 760, minHeight: 640)
    }

    private var full: some View {
        ZStack(alignment: .top) {
            BauhausBackdrop(variant: SettingsTab.allCases.firstIndex(of: model.tab) ?? 0)
                .animation(.easeInOut(duration: 0.5), value: model.tab)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: 96)
                    ForeignDriverCard(controller: controller)
                        .padding(.horizontal, 28)
                        .padding(.bottom, controller.foreignDriver.isEmpty ? 0 : 16)
                    Group {
                        switch model.tab {
                        case .gestures: gestures
                        case .pen: PenSettingsView(controller: controller)
                        case .calibration: CalibrationSection(controller: controller)
                        case .spaceMouse: SpaceMouseSettingsView(controller: controller)
                        case .access: AccessSettingsView(controller: controller)
                        case .about: AboutView(controller: controller)
                        }
                    }
                    .padding(28)
                    .bauhausGlass(in: RoundedRectangle(cornerRadius: 28))
                    .padding(.horizontal, 28)
                    .padding(.bottom, 28)
                }
            }
            .scrollContentBackground(.hidden)

            tabBar.padding(.top, 34)
        }
    }

    private var gestures: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 6) {
                Rubric(String(localized: "Alles, was die Tafel versteht"), color: Bauhaus.red)
                Text("Gesten")
                    .font(Bauhaus.display(30))
                    .foregroundStyle(Bauhaus.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("Finger bedienen wie ein Trackpad, der Stift schreibt, die Hand wischt.")
                    .font(Bauhaus.text(14))
                    .foregroundStyle(Bauhaus.soft)
            }
            GesturePractice()
            Rectangle().fill(Bauhaus.ink).frame(height: 2)
            GestureGallery()
        }
    }

    /// Alle Reiter nebeneinander, solange sie passen – sonst enger, zuletzt (große Schrift) als Menü.
    private var tabBar: some View {
        ViewThatFits(in: .horizontal) {
            tabs(padding: 18, size: 13)
            tabs(padding: 9, size: 11)
            Picker(selection: $model.tab) {
                ForEach(SettingsTab.allCases) { Text($0.title).tag($0) }
            } label: { Text(verbatim: "Kinetic") }
            .labelsHidden()
            .controlSize(.extraLarge)
            .frame(maxWidth: 320)
            .padding(10)
        }
        .padding(6)
        .bauhausGlass(in: Capsule(), interactive: true)
        .padding(.horizontal, 16)
    }

    private func tabs(padding: CGFloat, size: CGFloat) -> some View {
        HStack(spacing: padding / 3) {
            ForEach(Array(SettingsTab.allCases.enumerated()), id: \.element) { i, tab in
                Button {
                    withAnimation(.spring(duration: 0.35)) { model.tab = tab }
                } label: {
                    HStack(spacing: 8) {
                        Rectangle().fill(tab.color).frame(width: 10, height: 10)
                            .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 1.5))
                        Caps(tab.title)
                            .font(Bauhaus.display(size))
                            .tracking(size > 12 ? 1.2 : 0.6)
                            .foregroundStyle(Bauhaus.ink)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .padding(.horizontal, padding)
                    .padding(.vertical, 10)
                    .background {
                        if model.tab == tab {
                            Capsule().fill(Bauhaus.surface.opacity(0.75))
                                .overlay(Capsule().strokeBorder(Bauhaus.ink, lineWidth: 1.5))
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")))
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(model.tab == tab ? .isSelected : [])
            }
        }
    }
}

// MARK: - Kalibrierung

struct CalibrationSection: View {
    @ObservedObject var controller: TouchController
    var showsIntroButton = true

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 6) {
                Rubric(String(localized: "Damit der Strich unter der Spitze liegt"), color: Bauhaus.blue)
                Text("Kalibrierung")
                    .font(Bauhaus.display(30))
                    .foregroundStyle(Bauhaus.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(controller.profile == nil
                     ? "Fünf Kreuze erscheinen nacheinander auf der Tafel. Tippe jeweils genau in die Mitte und halte kurz – fertig."
                     : "Für dieses Modell bringt Kinetic eine Grundkalibrierung mit. Liegt der Strich nicht genau unter der Spitze, kalibriere diese Tafel selbst: fünf Kreuze, fünf Tipps.")
                    .font(Bauhaus.text(14))
                    .foregroundStyle(Bauhaus.soft)
                    .fixedSize(horizontal: false, vertical: true)
            }

            CalibrationDemo()
                .frame(height: 220)
                .background(Bauhaus.paper)
                .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 2))

            HStack(spacing: 12) {
                Rectangle().fill(controller.isCalibrated ? Bauhaus.blue : controller.usesModelCalibration ? Bauhaus.yellow : Bauhaus.red)
                    .frame(width: 14, height: 14)
                Text(controller.calibrationText)
                    .font(Bauhaus.heading(15))
                    .foregroundStyle(Bauhaus.ink)
            }

            ProfileCard(controller: controller)

            HStack(spacing: 14) {
                Button(controller.isCalibrated ? "Neu kalibrieren" : "Kalibrierung starten") {
                    controller.startCalibration()
                }
                .bauhausButton(Bauhaus.blue)
                if controller.isCalibrated {
                    Button(controller.profile?.calibration != nil ? "Modellwert verwenden" : "Zurücksetzen") {
                        controller.resetCalibration()
                    }
                    .bauhausSecondaryButton()
                }
                Spacer()
                if showsIntroButton {
                    Button("Einführung zeigen") { WindowManager.shared.showOnboarding(controller) }
                        .bauhausSecondaryButton()
                }
            }
        }
    }
}

/// Fünf Zielkreuze; ein Finger tippt sie der Reihe nach an.
/// Erkanntes Tafelmodell und Teilen des Profils.
struct ProfileCard: View {
    @ObservedObject var controller: TouchController

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Rubric(String(localized: "Modellprofil"), color: Bauhaus.blue)
                Text(controller.profile?.name ?? (controller.isConnected ? String(localized: "Unbekanntes Modell") : String(localized: "Keine Tafel verbunden")))
                    .font(Bauhaus.heading(15)).foregroundStyle(Bauhaus.ink)
                Text(controller.profile != nil
                     ? "Kontaktbreiten und Eigenheiten kommen aus dem Profil. Teile deine Kalibrierung, damit der Modellwert genauer wird."
                     : "Für dieses Modell gibt es noch kein Profil. Schick es per Mail – andere mit derselben Tafel profitieren davon.")
                    .font(Bauhaus.text(12)).foregroundStyle(Bauhaus.soft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button("Profil per Mail teilen …") { controller.shareProfileByMail() }
                .bauhausSecondaryButton()
                .disabled(!controller.isConnected)
        }
        .padding(16)
        .bauhausGlass(in: RoundedRectangle(cornerRadius: 18))
    }
}

struct CalibrationDemo: View {
    var body: some View {
        MotionTimeline(still: 1.8) { time in
            FixedCanvas { ctx, size in
                let period = 6.0
                let t = (time / period).truncatingRemainder(dividingBy: 1)
                let targets = Calibration.targets
                let step = min(targets.count - 1, Int(t * Double(targets.count)))
                let local = t * Double(targets.count) - Double(step)
                let u = min(size.width, size.height)
                func pt(_ p: KineticCore.Point) -> CGPoint { CGPoint(x: p.x * size.width, y: p.y * size.height) }

                for (i, target) in targets.enumerated() where i < step {
                    let c = pt(target)
                    let s = u * 0.06
                    ctx.fill(Path(CGRect(x: c.x - s / 2, y: c.y - s / 2, width: s, height: s)), with: .color(Bauhaus.blue))
                }

                let c = pt(targets[step])
                let arm = u * 0.11
                var cross = Path()
                cross.move(to: CGPoint(x: c.x - arm, y: c.y))
                cross.addLine(to: CGPoint(x: c.x + arm, y: c.y))
                cross.move(to: CGPoint(x: c.x, y: c.y - arm))
                cross.addLine(to: CGPoint(x: c.x, y: c.y + arm))
                ctx.stroke(cross, with: .color(Bauhaus.ink), lineWidth: 2)
                let ring = u * 0.06
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - ring, y: c.y - ring, width: 2 * ring, height: 2 * ring)),
                           with: .color(Bauhaus.ink), lineWidth: 2)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 5, y: c.y - 5, width: 10, height: 10)), with: .color(Bauhaus.red))

                // Finger kommt, hält, geht
                let approach = min(1, max(0, (local - 0.1) / 0.3))
                let pressed = local > 0.42 && local < 0.75
                let from = CGPoint(x: c.x + u * 0.25, y: c.y + u * 0.3)
                let k = approach * approach * (3 - 2 * approach)
                let f = CGPoint(x: from.x + (c.x - from.x) * k, y: from.y + (c.y - from.y) * k)
                let r = u * 0.05
                let alpha = local > 0.8 ? max(0, 1 - (local - 0.8) / 0.15) : min(1, local / 0.1)
                if pressed {
                    let hold = (local - 0.42) / 0.33
                    var arc = Path()
                    arc.addArc(center: c, radius: r * 1.8, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * hold), clockwise: false)
                    ctx.stroke(arc, with: .color(Bauhaus.red), lineWidth: 3)
                    ctx.fill(Path(ellipseIn: CGRect(x: f.x - r, y: f.y - r, width: 2 * r, height: 2 * r)), with: .color(Bauhaus.blue.opacity(alpha)))
                    ctx.stroke(Path(ellipseIn: CGRect(x: f.x - r, y: f.y - r, width: 2 * r, height: 2 * r)), with: .color(Bauhaus.ink.opacity(alpha)), lineWidth: 2)
                } else {
                    ctx.stroke(Path(ellipseIn: CGRect(x: f.x - r, y: f.y - r, width: 2 * r, height: 2 * r)),
                               with: .color(Bauhaus.blue.opacity(alpha)), style: StrokeStyle(lineWidth: 2.5, dash: [4, 3]))
                }
            }
        }
    }
}
