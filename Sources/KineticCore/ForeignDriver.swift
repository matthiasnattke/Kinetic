import Foundation

// Erkennt, ob ein anderer Treiber für Touch-Displays aktiv ist und Kinetic in die Quere kommt.
// Nur zur Hilfe bei Unverträglichkeiten – die Oberfläche nennt keinen Namen.

public struct ForeignDriverFinding: Equatable, Sendable {
    /// Treibererweiterung belegt das Display auf USB-Ebene – Kinetic sieht es dann gar nicht.
    public var driverExtensionActive = false
    /// Hilfsprogramme laufen und erzeugen womöglich eigene Klicks und Gesten.
    public var helpersRunning = false

    public init(driverExtensionActive: Bool = false, helpersRunning: Bool = false) {
        self.driverExtensionActive = driverExtensionActive
        self.helpersRunning = helpersRunning
    }

    public var isEmpty: Bool { !driverExtensionActive && !helpersRunning }
}

public enum ForeignDriver {
    /// Kennungen bekannter Fremdtreiber (Bundle-ID-Präfix der Treibererweiterung)
    static let extensionPrefixes = ["com.touch-base."]
    /// Installationsorte ihrer Hilfsprogramme
    static let helperPaths = ["/Library/Application Support/UPDD/"]

    /// Wertet die Ausgabe von `systemextensionsctl list` aus: aktiv ist nur „[activated enabled]“.
    public static func driverExtensionActive(inSystemExtensionList text: String) -> Bool {
        text.split(separator: "\n").contains { line in
            extensionPrefixes.contains { line.contains($0) } && line.contains("[activated enabled]")
        }
    }

    public static func isHelper(executablePath path: String) -> Bool {
        helperPaths.contains { path.hasPrefix($0) }
    }
}
