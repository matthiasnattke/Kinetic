import AppKit
import ApplicationServices
import Carbon.HIToolbox

/// Programme wie Miro und Goodnotes beachten am Mac die Radierer-Spitze eines Tabletts nicht.
/// Für sie schaltet TouchBridge beim Radieren per Tastenkürzel um: E = Radiergummi, danach P = Stift.
@MainActor
final class ToolSwitcher {
    struct Target: Equatable {
        let name: String
        let eraserKey: CGKeyCode
        let penKey: CGKeyCode
    }

    private static let miro = Target(name: "Miro", eraserKey: CGKeyCode(kVK_ANSI_E), penKey: CGKeyCode(kVK_ANSI_P))
    private static let goodnotes = Target(name: "Goodnotes", eraserKey: CGKeyCode(kVK_ANSI_E), penKey: CGKeyCode(kVK_ANSI_P))
    private static let browsers: Set<String> = [
        "com.apple.Safari", "com.google.Chrome", "org.mozilla.firefox", "com.microsoft.edgemac",
        "company.thebrowser.Browser", "com.brave.Browser", "com.vivaldi.Vivaldi", "com.operasoftware.Opera",
    ]

    private let source = CGEventSource(stateID: .hidSystemState)
    private var switched: Target?

    /// Vor dem ersten Radier-Ereignis aufrufen.
    func beginErase() {
        guard switched == nil, let target = currentTarget() else { return }
        press(target.eraserKey)
        switched = target
        Diag.log.notice("Radierer per Kürzel in \(target.name, privacy: .public)")
    }

    /// Nach dem letzten Radier-Ereignis aufrufen: zurück zum Stift.
    func endErase() {
        guard let target = switched else { return }
        press(target.penKey)
        switched = nil
    }

    private func currentTarget() -> Target? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let name = app.localizedName ?? ""
        let bundle = app.bundleIdentifier ?? ""
        let ax = AXUIElementCreateApplication(app.processIdentifier)
        // Tippt man gerade Text, würde das Kürzel als Buchstabe landen
        if isTextInputFocused(ax) { return nil }
        if name.localizedCaseInsensitiveContains("goodnotes") || bundle.localizedCaseInsensitiveContains("goodnotes") {
            return Self.goodnotes
        }
        if name.localizedCaseInsensitiveContains("miro") || bundle == "com.electron.realtimeboard" {
            return Self.miro
        }
        if Self.browsers.contains(bundle), let title = windowTitle(ax), title.localizedCaseInsensitiveContains("miro") {
            return Self.miro
        }
        return nil
    }

    private func isTextInputFocused(_ app: AXUIElement) -> Bool {
        guard let focused = attribute(app, kAXFocusedUIElementAttribute),
              CFGetTypeID(focused) == AXUIElementGetTypeID() else { return false }
        let element = focused as! AXUIElement
        let role = attribute(element, kAXRoleAttribute) as? String ?? ""
        return ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"].contains(role)
    }

    private func windowTitle(_ app: AXUIElement) -> String? {
        guard let window = attribute(app, kAXFocusedWindowAttribute),
              CFGetTypeID(window) == AXUIElementGetTypeID() else { return nil }
        return attribute(window as! AXUIElement, kAXTitleAttribute) as? String
    }

    private func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    private func press(_ key: CGKeyCode) {
        for down in [true, false] {
            guard let ev = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down) else { continue }
            ev.flags = []
            ev.post(tap: .cghidEventTap)
        }
    }
}
