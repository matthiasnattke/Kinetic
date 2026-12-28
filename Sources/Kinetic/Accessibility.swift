import Accessibility
import AppKit
import SwiftUI

/// Schriftgröße in den Fenstern von Kinetic (macOS bietet dafür keine systemweite Einstellung für alle Apps).
enum TextScale: String, CaseIterable, Identifiable {
    case normal, large, extraLarge

    var id: String { rawValue }
    var factor: CGFloat {
        switch self {
        case .normal: 1
        case .large: 1.2
        case .extraLarge: 1.4
        }
    }
    var title: String {
        switch self {
        case .normal: String(localized: "Normal")
        case .large: String(localized: "Groß")
        case .extraLarge: String(localized: "Sehr groß")
        }
    }
    var next: TextScale {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }
    static var current: TextScale {
        UserDefaults.standard.string(forKey: "textScale").flatMap(TextScale.init(rawValue:)) ?? .normal
    }
}

/// Wie lange ein Finger bis zum Rechtsklick liegen muss.
enum HoldTime: String, CaseIterable, Identifiable {
    case short, medium, long, off

    var id: String { rawValue }
    var seconds: Double {
        switch self {
        case .short: 0.55
        case .medium: 1
        case .long: 2
        case .off: .infinity
        }
    }
    var title: String {
        switch self {
        case .short: String(localized: "Kurz")
        case .medium: String(localized: "1 Sekunde")
        case .long: String(localized: "2 Sekunden")
        case .off: String(localized: "Aus")
        }
    }
}

enum Access {
    /// VoiceOver sagt den Text an; ohne VoiceOver passiert nichts.
    @MainActor static func announce(_ text: String) {
        guard NSWorkspace.shared.isVoiceOverEnabled, !text.isEmpty else { return }
        AccessibilityNotification.Announcement(text).post()
    }

    static func openVoiceOverUtility() {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/VoiceOver Utility.app"))
    }

    static func openSystemSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension")!)
    }
}

/// Hülle jedes Fensters: Schreibrichtung, „Bewegung reduzieren“ (keine Übergänge), ⌘W zum Schließen.
struct AccessRoot<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewBuilder var content: Content

    var body: some View {
        content
            .environment(\.layoutDirection, AppLayout.direction)
            .transaction { if reduceMotion { $0.animation = nil } }
            .background {
                Button("") { NSApp.keyWindow?.performClose(nil) }
                    .keyboardShortcut("w")
                    .opacity(0)
                    .accessibilityHidden(true)
            }
    }
}

/// Zeitgeber für erklärende Animationen. Mit „Bewegung reduzieren“ ein Standbild zum Zeitpunkt `still`.
/// VoiceOver überspringt die Zeichnung – der Text daneben sagt dasselbe.
struct MotionTimeline<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var still: Double
    @ViewBuilder var content: (Double) -> Content

    var body: some View {
        Group {
            if reduceMotion {
                content(still)
            } else {
                TimelineView(.animation) { content($0.date.timeIntervalSinceReferenceDate) }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Text in Großbuchstaben, den VoiceOver normal vorliest statt zu buchstabieren.
struct Caps: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text.uppercased()).accessibilityLabel(text) }
}

// MARK: - Einstellungen

struct AccessSettingsView: View {
    @ObservedObject var controller: TouchController

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 6) {
                Rubric(String(localized: "Damit alle an die Tafel können"), color: Bauhaus.ink)
                Text("Barrierefreiheit")
                    .font(Bauhaus.display(30))
                    .foregroundStyle(Bauhaus.ink)
                    .accessibilityAddTraits(.isHeader)
            }

            option(Bauhaus.red, String(localized: "Einfacher Modus"),
                   String(localized: "Große Knöpfe, wenig Text. Ein Finger tippt und blättert, mehr nicht – nichts löst sich aus Versehen aus."),
                   isOn: $controller.easyMode)

            line
            section(String(localized: "Sehen"))
            choice(String(localized: "Schriftgröße"), TextScale.allCases, selection: $controller.textScale) { $0.title }
            option(Bauhaus.blue, String(localized: "Mit dem Finger erkunden"),
                   String(localized: "Der Finger bewegt nur den Zeiger. Zweimal tippen klickt an der zuletzt berührten Stelle, dreimal tippen ist ein Doppelklick. Zwei Finger blättern."),
                   isOn: $controller.exploreByTouch)
            VStack(alignment: .leading, spacing: 10) {
                Text("Damit VoiceOver vorliest, was unter dem Finger liegt: im VoiceOver-Dienstprogramm einstellen, dass der VoiceOver-Cursor dem Mauszeiger folgt.")
                    .font(Bauhaus.text(13)).foregroundStyle(Bauhaus.soft)
                    .fixedSize(horizontal: false, vertical: true)
                Button("VoiceOver-Dienstprogramm öffnen") { Access.openVoiceOverUtility() }
                    .bauhausSecondaryButton()
            }

            line
            section(String(localized: "Bewegen"))
            option(Bauhaus.yellow, String(localized: "Ruhige Hand"),
                   String(localized: "Zittern und Verrutschen beim Tippen werden ausgeglichen, Doppeltippen darf langsamer sein."),
                   isOn: $controller.steadyHand)
            choice(String(localized: "Halten für Rechtsklick"), HoldTime.allCases, selection: $controller.holdTime) { $0.title }

            line
            section("macOS")
            Text("Kinetic richtet sich nach den macOS-Einstellungen für Kontrast, Transparenz und Bewegung.")
                .font(Bauhaus.text(13)).foregroundStyle(Bauhaus.soft)
                .fixedSize(horizontal: false, vertical: true)
            Button("Bedienungshilfen von macOS öffnen") { Access.openSystemSettings() }
                .bauhausSecondaryButton()
        }
    }

    private var line: some View { Rectangle().fill(Bauhaus.ink).frame(height: 2) }

    private func section(_ title: String) -> some View {
        Caps(title).font(Bauhaus.display(16)).tracking(1.2).foregroundStyle(Bauhaus.ink)
            .accessibilityAddTraits(.isHeader)
    }

    private func option(_ color: Color, _ title: String, _ text: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Rectangle().fill(color).frame(width: 12, height: 12)
                    .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 1.5))
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(Bauhaus.heading(16)).foregroundStyle(Bauhaus.ink)
                    Text(text).font(Bauhaus.text(13)).foregroundStyle(Bauhaus.soft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityHidden(true)  // steht schon in Name und Hinweis des Schalters
        }
        .toggleStyle(.switch).tint(Bauhaus.blue)
        .accessibilityLabel(title)
        .accessibilityHint(text)
    }

    private func choice<T: Hashable>(_ title: String, _ values: [T], selection: Binding<T>, name: @escaping (T) -> String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(Bauhaus.heading(16)).foregroundStyle(Bauhaus.ink)
                .accessibilityHidden(true)
            ChoiceBar(title: title, values: values, selection: selection, name: name)
        }
    }
}

/// Auswahl aus wenigen Werten. Eigene Knöpfe statt `Picker`, weil dessen Schrift nicht mitwächst.
struct ChoiceBar<T: Hashable>: View {
    let title: String
    let values: [T]
    @Binding var selection: T
    let name: (T) -> String

    var body: some View {
        HStack(spacing: -2) {
            ForEach(values, id: \.self) { value in
                let selected = selection == value
                Button { selection = value } label: {
                    Text(name(value)).font(Bauhaus.heading(14))
                        .foregroundStyle(selected ? Bauhaus.paper : Bauhaus.ink)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 6).padding(.vertical, 8)
                        .frame(maxWidth: .infinity, minHeight: 40, maxHeight: .infinity)
                        .background(selected ? Bauhaus.ink : Bauhaus.surface)
                        .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 2))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

// MARK: - Einfacher Modus

/// Das Fenster im einfachen Modus: ein Satz zum Stand, höchstens ein nächster Schritt, wenige große Knöpfe.
/// Nichts hier kann die Tafel lahmlegen – „Touch aus“ gibt es nur im Menü, denn an der Tafel käme man sonst
/// nicht mehr zurück.
struct SimpleView: View {
    @ObservedObject var controller: TouchController
    @State private var confirmsExit = false
    @AccessibilityFocusState private var statusFocused: Bool

    private struct Step {
        var symbol: String
        var color: Color
        var title: String
        var text: String
        var button: String?
        var action: () -> Void = {}
    }

    private var step: Step {
        if !controller.hasInputMonitoring {
            return Step(symbol: "lock.fill", color: Bauhaus.red, title: String(localized: "Kinetic braucht deine Erlaubnis."),
                        text: String(localized: "Schalte Kinetic in der Liste „Eingabeüberwachung“ ein."),
                        button: String(localized: "Erlauben …")) { controller.requestInputMonitoring() }
        }
        if !controller.hasAccessibility {
            return Step(symbol: "lock.fill", color: Bauhaus.red, title: String(localized: "Kinetic braucht deine Erlaubnis."),
                        text: String(localized: "Schalte Kinetic in der Liste „Bedienungshilfen“ ein."),
                        button: String(localized: "Erlauben …")) { controller.requestAccessibility() }
        }
        if !controller.isConnected {
            return Step(symbol: "cable.connector", color: Bauhaus.red, title: String(localized: "Die Tafel ist nicht verbunden."),
                        text: String(localized: "Stecke das USB-Kabel der Tafel in den Mac."),
                        button: String(localized: "Erneut suchen")) { controller.updateDisplay() }
        }
        if !controller.isEnabled {
            return Step(symbol: "pause.fill", color: Bauhaus.red, title: String(localized: "Touch ist ausgeschaltet."),
                        text: "", button: String(localized: "Einschalten")) { controller.isEnabled = true }
        }
        return Step(symbol: "checkmark", color: Bauhaus.blue, title: String(localized: "Alles bereit."),
                    text: controller.exploreByTouch
                        ? String(localized: "Der Finger bewegt den Zeiger. Zweimal tippen wählt aus.")
                        : String(localized: "Tippen wählt aus. Mit einem Finger schieben blättert."))
    }

    var body: some View {
        let step = step
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack(spacing: 28) {
                    Image(systemName: step.symbol)
                        .font(.system(size: 52, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 116, height: 116)
                        .background(Circle().fill(step.color))
                        .overlay(Circle().stroke(Bauhaus.ink, lineWidth: 3))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(step.title).font(Bauhaus.display(32)).foregroundStyle(Bauhaus.ink)
                        if !step.text.isEmpty {
                            Text(step.text).font(Bauhaus.text(21)).foregroundStyle(Bauhaus.ink)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($statusFocused)
                }
                ForeignDriverCard(controller: controller)
                if let title = step.button {
                    BigButton(title: title, symbol: "arrow.forward", color: Bauhaus.red, action: step.action)
                }
                if controller.isConnected {
                    BigButton(title: String(localized: "Tafel ausrichten"), symbol: "scope", color: Bauhaus.blue) {
                        controller.startCalibration()
                    }
                }
                BigButton(title: String(localized: "Schrift: \(controller.textScale.title)"), symbol: "textformat.size", color: Bauhaus.yellow) {
                    controller.textScale = controller.textScale.next
                    Access.announce(controller.textScale.title)
                }
                Button("Einfachen Modus beenden") { confirmsExit = true }
                    .bauhausSecondaryButton(large: true)
            }
            .padding(40)
            .padding(.top, 16)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Bauhaus.paper.ignoresSafeArea())
        .onAppear { statusFocused = true }
        .onChange(of: step.title) { _, new in Access.announce(new) }
        .confirmationDialog("Einfachen Modus beenden?", isPresented: $confirmsExit) {
            Button("Beenden") { controller.easyMode = false }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Danach gelten wieder alle Gesten und Einstellungen.")
        }
    }
}

/// Knopf über die ganze Breite, mindestens 96 pt hoch: Symbol, ein kurzer Text, kräftiger Rand.
private struct BigButton: View {
    let title: String
    let symbol: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 24) {
                Image(systemName: symbol).font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Bauhaus.onColor(color))
                    .frame(width: 96)
                    .frame(maxHeight: .infinity)
                    .background(color)
                    .accessibilityHidden(true)
                Text(title).font(Bauhaus.display(26)).foregroundStyle(Bauhaus.ink)
                    .multilineTextAlignment(.leading)
                    .padding(.vertical, 20)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 96)
            .fixedSize(horizontal: false, vertical: true)
            .background(Bauhaus.surface)
            .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 3))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
