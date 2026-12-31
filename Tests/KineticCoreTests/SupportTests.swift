import Foundation
import Testing
@testable import KineticCore

@MainActor struct SupportTests {
    private let t = Date(timeIntervalSince1970: 1_798_700_000)

    @Test(arguments: [
        "https://example.com/geheim", "jemand@example.com", "„Tafel Raum Muster“", "/Users/muster/Documents/Plan.key",
        "~/Desktop/Muster", "AA:BB:CC:DD:EE:FF", "192.168.178.111", "mac-muster.example.de", "0K8HHNGT500123",
        "0123456789abcdef0123456789abcdef", "eyJhbGciOiJIUzI1NiJ9.eyJpc3MiOiJhYmMifQ.x-Y_z",
    ]) func nothingPrivateGetsThrough(_ secret: String) {
        let log = SupportLog(file: nil)
        log.add(german: "Gerät \(secret) antwortet nicht.", english: "Device \(secret) does not respond.", now: t)
        let line = log.lines(.german, now: t).joined(), english = log.lines(.english, now: t).joined()
        for part in secret.split(whereSeparator: { "/:@ „“~".contains($0) }) where part.count > 4 {
            #expect(!line.contains(part), "\(part) in \(line)")
            #expect(!english.contains(part), "\(part) in \(english)")
        }
        #expect(line.contains("Gerät ["))
        #expect(line.hasSuffix("antwortet nicht."))
    }

    /// Die Bereinigung darf die eigenen Einträge nicht verstümmeln.
    @Test(arguments: [
        SupportEvent.appStarted(version: "1.1 (21)"),
        .displayConnected(vendorID: 0x04E8, productID: 0x20A6, exclusive: true),
        .displayConnected(vendorID: 0x04E8, productID: 0x20A6, exclusive: false),
        .displayDisconnected,
        .displayFailed(.access(code: "0xE00002E2")), .displayFailed(.open(code: "0xE00002C5")), .displayFailed(.unknownFormat),
        .permissions(inputMonitoring: false, accessibility: true),
        .foreignDriver(ForeignDriverFinding(driverExtensionActive: true, helpersRunning: true)),
        .foreignDriver(ForeignDriverFinding()),
        .loginItemFailed(code: -67054),
    ]) func eventsStayReadable(_ event: SupportEvent) {
        for l in [SupportLanguage.german, .english] { #expect(SupportLog.redact(event.text(l)) == event.text(l)) }
        #expect(event.text(.german) != event.text(.english))
    }

    @Test(arguments: [("de", true), ("de-AT", true), ("en", false), ("ar", false), ("pt-BR", false), (nil, false)] as [(String?, Bool)])
    func germanOnlyForGerman(_ localization: String?, _ german: Bool) {
        #expect(SupportLanguage(localization: localization) == (german ? .german : .english))
    }

    @Test func repeatsCountAndOldEntriesGo() {
        let log = SupportLog(file: nil)
        log.add(.appStarted(version: "alt"), now: t.addingTimeInterval(-90_000))
        for i in 0..<5 { log.add(.displayDisconnected, now: t.addingTimeInterval(Double(i) * 60)) }
        #expect(log.entries.count == 1)
        #expect(log.entries.first?.count == 5)
        #expect(log.lines(.german, now: t.addingTimeInterval(300)).first?.contains("5×") == true)
        #expect(log.lines(.german, now: t.addingTimeInterval(200_000)).isEmpty)
        for i in 0..<300 { log.add(.loginItemFailed(code: i), now: t) }
        #expect(log.entries.count == SupportLog.limit)
        #expect(log.lines(.german, now: t).count == SupportLog.mailLines)
    }

    @Test func survivesARestart() {
        let dir = FileManager.default.temporaryDirectory.appending(path: "support-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appending(path: "log.json")
        SupportLog(file: file).add(.displayDisconnected)
        #expect(SupportLog(file: file).entries.map(\.english) == ["Display disconnected"])
    }

    @Test func reportShowsLogOnlyWhenAsked() {
        var r = SupportReport(version: "1.1 (21)", channel: "Download", mac: "Mac16,1", system: "macOS 27.3.0", language: "de",
                              display: (0x04E8, 0x20A6), mode: .auto, inputMonitoring: true, accessibility: false)
        #expect(r.text(.german, log: nil).contains("Touch-Display: 04E8:20A6"))
        #expect(r.text(.german, log: nil).contains("Bedienungshilfen: fehlt"))
        #expect(!r.text(.german, log: nil).contains("Protokoll"))
        #expect(r.text(.german, log: ["eins"]).hasSuffix("bereinigt):\neins"))
        #expect(r.text(.german, log: []).hasSuffix("bereinigt):\n–"))
        let english = r.text(.english, log: ["one"])
        #expect(english.contains("Accessibility: missing"))
        #expect(english.hasSuffix("cleaned):\none"))
        #expect(!english.contains(/[äöüß]/))
        r.display = nil
        #expect(r.text(.german, log: nil).contains("Touch-Display: nicht verbunden"))
    }

    @Test(arguments: [(SupportTopic.problem, "[KI Problem] "), (.idea, "[KI Idee] "), (.question, "[KI Frage] ")])
    func mailCarriesTopicAndDetails(_ topic: SupportTopic, _ prefix: String) throws {
        let url = try #require(topic.mailURL(to: "a@example.com", subject: "Kinetic 1.1", body: "Zeile + 1 & 2\nä?"))
        let q = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        #expect(url.absoluteString.hasPrefix("mailto:a@example.com?"))
        #expect(!url.absoluteString.contains("+"))
        #expect(q.first { $0.name == "subject" }?.value == prefix + "Kinetic 1.1")
        #expect(q.first { $0.name == "body" }?.value == "Zeile + 1 & 2\nä?")
    }
}
