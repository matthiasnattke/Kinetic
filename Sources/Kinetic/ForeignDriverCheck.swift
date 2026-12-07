import AppKit
import Darwin
import KineticCore
import SwiftUI

/// Sieht nach, ob ein anderer Touch-Treiber aktiv ist. Läuft im Hintergrund, braucht keine Rechte.
enum ForeignDriverCheck {
    static func run() async -> ForeignDriverFinding {
        await Task.detached(priority: .utility) {
            ForeignDriverFinding(driverExtensionActive: driverExtensionActive(), helpersRunning: helpersRunning())
        }.value
    }

    private static func driverExtensionActive() -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/systemextensionsctl")
        p.arguments = ["list"]
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return false }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return ForeignDriver.driverExtensionActive(inSystemExtensionList: String(decoding: data, as: UTF8.self))
    }

    private static func helpersRunning() -> Bool {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return false }
        var pids = [pid_t](repeating: 0, count: Int(count) + 32)
        let n = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        var path = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        for pid in pids.prefix(Int(max(n, 0))) where pid > 0 {
            if proc_pidpath(pid, &path, UInt32(path.count)) > 0,
               ForeignDriver.isHelper(executablePath: String(cString: path)) {
                return true
            }
        }
        return false
    }

    static func openSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!
        NSWorkspace.shared.open(url)
    }
}

/// Hilfe, wenn ein anderer Touch-Treiber stört. Erscheint nur, wenn einer gefunden wurde.
struct ForeignDriverCard: View {
    @ObservedObject var controller: TouchController

    var body: some View {
        let f = controller.foreignDriver
        if !f.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Rectangle().fill(Bauhaus.red).frame(width: 12, height: 12)
                    Text(f.driverExtensionActive ? "Ein anderer Touch-Treiber belegt die Tafel"
                                                 : "Ein anderer Touch-Treiber läuft noch")
                        .font(Bauhaus.heading(16)).foregroundStyle(Bauhaus.ink)
                }
                Text(f.driverExtensionActive
                     ? "Solange er aktiv ist, kommt Kinetic nicht an das Display. Er wird nur ausgeschaltet, nicht gelöscht – zurück geht jederzeit."
                     : "Seine Hilfsprogramme können zusätzliche Klicks oder Gesten auslösen. Schalte sie aus, damit nur Kinetic die Tafel bedient.")
                    .font(.system(size: 13)).foregroundStyle(Bauhaus.ink.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 6) {
                    if f.driverExtensionActive {
                        step(1, String(localized: "Unter „Treibererweiterungen“ (ⓘ) den Touch-Treiber ausschalten."))
                        step(2, String(localized: "Unter „Im Hintergrund erlauben“ seine Hilfsprogramme ausschalten."))
                        step(3, String(localized: "USB-Kabel der Tafel kurz ab- und wieder anstecken."))
                    } else {
                        step(1, String(localized: "Unter „Im Hintergrund erlauben“ die Hilfsprogramme des Touch-Treibers ausschalten."))
                        step(2, String(localized: "Ab- und wieder anmelden, falls sie weiterlaufen."))
                    }
                }
                HStack(spacing: 10) {
                    Button("Anmeldeobjekte & Erweiterungen öffnen") { ForeignDriverCheck.openSettings() }
                        .bauhausSecondaryButton()
                    Button("Erneut prüfen") { controller.checkForeignDriver() }
                        .bauhausSecondaryButton()
                }
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14).fill(Bauhaus.surface.opacity(0.7)))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Bauhaus.red, lineWidth: 2))
        }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(n)").font(Bauhaus.heading(13)).foregroundStyle(Bauhaus.red)
            Text(text).font(.system(size: 13)).foregroundStyle(Bauhaus.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
