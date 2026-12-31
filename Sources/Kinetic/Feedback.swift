import AppKit
import KineticCore
import SwiftUI

extension SupportLog {
    static let shared = SupportLog(file: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
        .appending(path: "de.nattke.Kinetic/support-log.json"))
}

extension SupportTopic {
    var title: String {
        switch self {
        case .problem: String(localized: "Problem")
        case .idea: String(localized: "Idee")
        case .question: String(localized: "Frage")
        }
    }
}

extension SupportReport {
    @MainActor init(_ controller: TouchController) {
        // Mac App Store und TestFlight laufen in der Sandbox, der Download von GitHub nicht
        let sandboxed = ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil
        let v = ProcessInfo.processInfo.operatingSystemVersion
        self.init(version: Self.appVersion, channel: sandboxed ? "App Store/TestFlight" : "Download", mac: Self.macModel,
                  system: "macOS \(v.majorVersion).\(v.minorVersion).\(v.patchVersion)",
                  language: Locale.preferredLanguages.first ?? "-",
                  display: controller.connectedDisplay, mode: controller.mode,
                  inputMonitoring: controller.hasInputMonitoring, accessibility: controller.hasAccessibility)
    }

    static var appVersion: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return b.isEmpty ? v : "\(v) (\(b))"
    }

    /// Modellkennung, z. B. „Mac16,1“
    private static var macModel: String {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        var buf = [UInt8](repeating: 0, count: max(size, 1))
        sysctlbyname("hw.model", &buf, &size, nil, 0)
        return String(decoding: buf.prefix { $0 != 0 }, as: UTF8.self)
    }
}

/// „Kontakt & Feedback“: worum es geht, ob das Protokoll mitgeht und Wort für Wort, was in der Mail steht.
/// Kinetic verschickt nichts selbst – der Knopf öffnet eine Mail, die man selbst sendet.
struct FeedbackView: View {
    static let issuesURL = URL(string: "https://github.com/matthiasnattke/Kinetic/issues/new")!

    @ObservedObject var controller: TouchController
    private let language = SupportLanguage(localization: Bundle.main.preferredLocalizations.first)
    @State private var topic = SupportTopic.problem
    @State private var withLog = true
    @State private var noMail = false
    @State private var copied = false

    var body: some View {
        let details = SupportReport(controller).text(language, log: withLog ? SupportLog.shared.lines(language) : nil)
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Kontakt & Feedback")
                            .font(Bauhaus.display(30)).foregroundStyle(Bauhaus.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text("Kinetic öffnet eine fertige Mail an \(TouchController.profileMail). Gesendet wird sie erst, wenn du selbst auf „Senden“ klickst.")
                            .font(Bauhaus.text(14)).foregroundStyle(Bauhaus.soft)
                            .textSelection(.enabled)
                    }
                    // Oben: unter einem langen Protokoll würde es niemand sehen
                    if noMail {
                        Label(noMailText, systemImage: "exclamationmark.triangle.fill")
                            .font(Bauhaus.text(14)).foregroundStyle(Bauhaus.ink)
                            .textSelection(.enabled)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Bauhaus.surface)
                            .overlay(Rectangle().stroke(Bauhaus.red, lineWidth: 2))
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Worum geht es?").font(Bauhaus.heading(16)).foregroundStyle(Bauhaus.ink)
                            .accessibilityHidden(true)
                        ChoiceBar(title: String(localized: "Worum geht es?"), values: SupportTopic.allCases, selection: $topic) { $0.title }
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle(isOn: $withLog) {
                            Text("Protokoll mitschicken").font(Bauhaus.heading(16)).foregroundStyle(Bauhaus.ink)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .toggleStyle(.switch).tint(Bauhaus.blue)
                        Text("Das Protokoll zeigt, wann die Tafel verbunden war, welche Erlaubnis fehlte und welche Fehler es gab – höchstens die letzten 24 Stunden. Was du schreibst, tippst oder geöffnet hast, steht nicht darin.")
                            .font(Bauhaus.text(13)).foregroundStyle(Bauhaus.soft)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Das steht in der Mail").font(Bauhaus.heading(16)).foregroundStyle(Bauhaus.ink)
                                .accessibilityAddTraits(.isHeader)
                            Spacer()
                            Button(copied ? "Kopiert" : "Kopieren") { copy(details) }
                                .bauhausSecondaryButton()
                        }
                        Text(verbatim: details)
                            .font(.system(size: 12 * TextScale.current.factor, design: .monospaced))
                            .foregroundStyle(Bauhaus.ink)
                            .textSelection(.enabled)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Bauhaus.surface)
                            .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 2))
                            // Die Angaben sind deutsch oder englisch und bleiben auch in Arabisch und Hebräisch linksbündig
                            .environment(\.layoutDirection, .leftToRight)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(28)
                .padding(.top, 16)
            }
            Rectangle().fill(Bauhaus.ink).frame(height: 2)
            // Immer erreichbar, egal wie lang das Protokoll ist
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { buttons(details) }
                VStack(spacing: 10) { buttons(details) }
            }
            .padding(16)
            .frame(maxWidth: .infinity)
        }
        .background(Bauhaus.paper.ignoresSafeArea())
        .id(controller.textScale)
        .frame(minWidth: 560, minHeight: 480)
        // Ein Problem braucht das Protokoll, eine Idee nicht; der Schalter bleibt frei
        .onChange(of: topic) { _, new in withLog = new == .problem }
        .onChange(of: details) { copied = false }
    }

    private var noMailText: String { String(localized: "Keine Mail-App gefunden. Schreib bitte an \(TouchController.profileMail).") }

    @ViewBuilder private func buttons(_ details: String) -> some View {
        Button("Öffentlich auf GitHub melden") { NSWorkspace.shared.open(Self.issuesURL) }
            .bauhausSecondaryButton(large: true)
        Button("Mail öffnen") { openMail(details) }
            .bauhausButton(Bauhaus.blue, large: true)
            .keyboardShortcut(.defaultAction)
    }

    private func openMail(_ details: String) {
        let body = "\n\n\n" + String(localized: "––– Bitte oberhalb dieser Zeile schreiben. Diese Angaben helfen bei der Antwort: –––") + "\n" + details
        let subject = String(localized: "Feedback zu Kinetic \(SupportReport.appVersion)")
        guard let url = topic.mailURL(to: TouchController.profileMail, subject: subject, body: body),
              NSWorkspace.shared.urlForApplication(toOpen: url) != nil, NSWorkspace.shared.open(url) else {
            noMail = true
            Access.announce(noMailText)
            return
        }
        noMail = false
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copied = true
        Access.announce(String(localized: "Kopiert"))
    }
}
