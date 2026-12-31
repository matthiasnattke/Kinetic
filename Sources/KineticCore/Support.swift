import Foundation

/// Sprache der Angaben und des Protokolls: Deutsch, wenn Kinetic auf Deutsch läuft, sonst Englisch. So kann die
/// Person lesen, was sie mitschickt, und jede Meldung bleibt ohne Übersetzung verständlich.
public enum SupportLanguage: Sendable {
    case german, english

    /// `localization`: Sprache der Oberfläche, z. B. „de“, „en“, „pt-BR“
    public init(localization: String?) {
        self = localization?.split(whereSeparator: { "-_".contains($0) }).first == "de" ? .german : .english
    }

    func pick(_ german: String, _ english: String) -> String { self == .german ? german : english }
}

/// Alles, was ins Protokoll für „Kontakt & Feedback“ darf. Bewusst eine feste Liste statt freier Texte:
/// Berührungen, Programme im Vordergrund, Fenstertitel, Eingaben und Seriennummern kommen so gar nicht erst hinein.
public enum SupportEvent: Equatable, Sendable {
    /// `code`: Fehlernummer von macOS, z. B. „0xE00002E2“
    public enum DisplayFailure: Equatable, Sendable { case access(code: String), open(code: String), unknownFormat }

    case appStarted(version: String)
    case displayConnected(vendorID: Int, productID: Int, exclusive: Bool)
    case displayDisconnected
    case displayFailed(DisplayFailure)
    case permissions(inputMonitoring: Bool, accessibility: Bool)
    case foreignDriver(ForeignDriverFinding)
    case loginItemFailed(code: Int)

    func text(_ l: SupportLanguage) -> String {
        func granted(_ on: Bool) -> String { on ? l.pick("erlaubt", "allowed") : l.pick("fehlt", "missing") }
        func active(_ on: Bool) -> String { on ? l.pick("aktiv", "active") : l.pick("aus", "off") }
        switch self {
        case let .appStarted(version): return l.pick("Kinetic gestartet, Version \(version)", "Kinetic started, version \(version)")
        case let .displayConnected(vendor, product, exclusive):
            let id = SupportReport.displayID(vendorID: vendor, productID: product)
            return l.pick("Display \(id) verbunden", "Display \(id) connected")
                + (exclusive ? "" : l.pick(" (nicht exklusiv)", " (not exclusive)"))
        case .displayDisconnected: return l.pick("Display getrennt", "Display disconnected")
        case let .displayFailed(.access(code)): return l.pick("Display: Zugriff verweigert (\(code))", "Display: access denied (\(code))")
        case let .displayFailed(.open(code)): return l.pick("Display: lässt sich nicht öffnen (\(code))", "Display: cannot be opened (\(code))")
        case .displayFailed(.unknownFormat): return l.pick("Display: Touch-Format nicht erkannt", "Display: touch format not recognized")
        case let .permissions(input, access):
            return l.pick("Eingabeüberwachung", "Input Monitoring") + " \(granted(input)), "
                + l.pick("Bedienungshilfen", "Accessibility") + " \(granted(access))"
        case let .foreignDriver(f):
            return f.isEmpty ? l.pick("Kein anderer Touch-Treiber mehr aktiv", "No other touch driver active anymore")
                : l.pick("Anderer Touch-Treiber: Erweiterung", "Other touch driver: extension") + " \(active(f.driverExtensionActive)), "
                + l.pick("Hilfsprogramme", "helpers") + " \(active(f.helpersRunning))"
        case let .loginItemFailed(code): return l.pick("Mit dem Mac starten: Fehler \(code)", "Open at login: error \(code)")
        }
    }
}

/// Kleines Tagebuch für die Fehlersuche, höchstens 24 Stunden. Es bleibt auf dem Mac; verschickt wird es nur,
/// wenn man es sieht und die Mail selbst sendet. Bereinigt wird beim Schreiben, nicht erst beim Senden.
@MainActor public final class SupportLog {
    public struct Entry: Codable, Equatable, Sendable {
        public var at: Date
        public var german: String
        public var english: String
        /// Dieselbe Zeile mehrmals hintereinander (etwa ein Wackelkontakt) ist ein Eintrag.
        public var count = 1
        public var last: Date?
    }

    public nonisolated static let keep: TimeInterval = 24 * 3600
    public nonisolated static let limit = 200
    /// So viele Zeilen gehen in eine Mail: ein mailto-Link darf nicht zu lang werden.
    public nonisolated static let mailLines = 40

    public private(set) var entries: [Entry]
    private let file: URL?

    public init(file: URL?) {
        self.file = file
        entries = file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode([Entry].self, from: $0) } ?? []
    }

    public func add(_ event: SupportEvent, now: Date = Date()) { add(german: event.text(.german), english: event.text(.english), now: now) }

    func add(german: String, english: String, now: Date) {
        let (german, english) = (Self.redact(german), Self.redact(english))
        entries.removeAll { now.timeIntervalSince($0.last ?? $0.at) > Self.keep }
        if let i = entries.indices.last, entries[i].german == german {
            entries[i].count += 1
            entries[i].last = now
        } else {
            entries.append(Entry(at: now, german: german, english: english))
            if entries.count > Self.limit { entries.removeFirst(entries.count - Self.limit) }
        }
        guard let file, let data = try? JSONEncoder().encode(entries) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
    }

    /// Die neuesten Zeilen, älteste zuerst: „31.12. 16:29:14  Display getrennt“.
    public func lines(_ l: SupportLanguage, now: Date = Date(), zone: TimeZone = .current) -> [String] {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = "dd.MM. HH:mm:ss"
        return entries.filter { now.timeIntervalSince($0.last ?? $0.at) <= Self.keep }.suffix(Self.mailLines).map { e in
            "\(f.string(from: e.at))  \(l.pick(e.german, e.english))" + (e.count > 1 ? " (\(e.count)×, \(l.pick("zuletzt", "last")) \(f.string(from: e.last ?? e.at)))" : "")
        }
    }

    /// Zweites Netz hinter der festen Liste: entfernt, was eine Person, ein Gerät oder einen Ort verraten könnte.
    /// Lieber ein Wort zu viel.
    nonisolated static func redact(_ text: String) -> String {
        let rules: [(String, String)] = [
            (#"[A-Za-z][A-Za-z0-9+.-]*://[^\s"“”„»«)]+"#, "[Adresse]"),
            (#"[^\s@]+@[^\s@]+"#, "[Mail]"),
            (#"[“„"»«][^“”„"»«]*[”“"«»]"#, "[Name]"),
            (#"(?<![\w/])~?/[^\s/]+/\S*"#, "[Pfad]"),
            (#"(?<![0-9A-Fa-f])(?:[0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}(?![0-9A-Fa-f])"#, "[MAC]"),
            (#"(?<![0-9.])\d{1,3}(?:\.\d{1,3}){3}(?::\d+)?(?![0-9])"#, "[IP]"),
            (#"(?<![\w-])(?:[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?\.)+[A-Za-z]{2,}(?::\d+)?(?![\w-])"#, "[Adresse]"),
            // Seriennummern: lange Folgen aus Großbuchstaben und Ziffern (Fehlercodes wie 0xE00002E2 bleiben)
            (#"(?<!\w)(?=[A-Z0-9]*[0-9])[A-Z0-9]{10,}(?!\w)"#, "[Kennung]"),
            // Schlüssel enthalten Ziffern, lange deutsche Wörter nicht
            (#"(?<!\w)(?=[A-Za-z_\-+/=.]*[0-9])[A-Za-z0-9_\-+/=.]{16,}"#, "[Schlüssel]"),
        ]
        var t = text.components(separatedBy: .newlines).joined(separator: " ")
        for (pattern, name) in rules { t = t.replacingOccurrences(of: pattern, with: name, options: .regularExpression) }
        return String(t.prefix(160))
    }
}

/// Die Angaben unter der Mail, Wort für Wort so, wie „Kontakt & Feedback“ sie zeigt. Einstellungen der
/// Barrierefreiheit stehen absichtlich nicht darin: Sie könnten etwas über die Person verraten.
public struct SupportReport: Sendable {
    public var version, channel, mac, system, language: String
    /// nil = keines verbunden
    public var display: (vendorID: Int, productID: Int)?
    public var mode: InputMode
    public var inputMonitoring, accessibility: Bool

    public init(version: String, channel: String, mac: String, system: String, language: String,
                display: (vendorID: Int, productID: Int)?, mode: InputMode, inputMonitoring: Bool, accessibility: Bool) {
        self.version = version
        self.channel = channel
        self.mac = mac
        self.system = system
        self.language = language
        self.display = display
        self.mode = mode
        self.inputMonitoring = inputMonitoring
        self.accessibility = accessibility
    }

    /// Hersteller- und Produktkennung, z. B. „04E8:20A6“ – gleich für alle Displays eines Modells.
    static func displayID(vendorID: Int, productID: Int) -> String { String(format: "%04X:%04X", vendorID, productID) }

    /// `log`: Zeilen des Protokolls oder nil, wenn es nicht mitgehen soll.
    public func text(_ l: SupportLanguage, log: [String]?) -> String {
        func granted(_ on: Bool) -> String { on ? l.pick("erlaubt", "allowed") : l.pick("fehlt", "missing") }
        let modeName = switch mode {
        case .auto: l.pick("Automatisch", "Automatic")
        case .standard: l.pick("Nur bedienen", "Control only")
        case .draw: l.pick("Nur zeichnen", "Draw only")
        }
        let info = [
            "App: Kinetic \(version), \(channel)",
            "Mac: \(mac)",
            "System: \(system)",
            l.pick("Sprache", "Language") + ": \(language)",
            l.pick("Touch-Display", "Touch display") + ": "
                + (display.map { Self.displayID(vendorID: $0.vendorID, productID: $0.productID) } ?? l.pick("nicht verbunden", "not connected")),
            l.pick("Modus", "Mode") + ": \(modeName)",
            l.pick("Eingabeüberwachung", "Input Monitoring") + ": \(granted(inputMonitoring)) · "
                + l.pick("Bedienungshilfen", "Accessibility") + ": \(granted(accessibility))",
        ]
        guard let log else { return info.joined(separator: "\n") }
        let title = l.pick("Protokoll (24 Stunden, bereinigt):", "Log (24 hours, cleaned):")
        return (info + ["", title] + (log.isEmpty ? ["–"] : log)).joined(separator: "\n")
    }
}

/// Worum es in einer Mail geht.
public enum SupportTopic: String, CaseIterable, Sendable {
    case problem = "Problem", idea = "Idee", question = "Frage"

    /// Steht in jeder Sprache gleich am Anfang des Betreffs: danach lassen sich Mails sortieren.
    public var tag: String { "[KI \(rawValue)]" }

    public func mailURL(to address: String, subject: String, body: String) -> URL? {
        var c = URLComponents()
        c.scheme = "mailto"
        c.path = address
        // „+“ bleibt in einer Query sonst stehen, manche Mail-Programme lesen es als Leerzeichen
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "+&=?")
        func enc(_ v: String) -> String { v.addingPercentEncoding(withAllowedCharacters: allowed) ?? "" }
        c.percentEncodedQuery = "subject=\(enc("\(tag) \(subject)"))&body=\(enc(body))"
        return c.url
    }
}
