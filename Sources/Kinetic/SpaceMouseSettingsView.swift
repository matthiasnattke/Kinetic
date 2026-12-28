import AppKit
import KineticCore
import SwiftUI

/// Einstellungen für die SpaceMouse: was die Kappe tut, was die Tasten tun, wo Kinetic sich heraushält.
struct SpaceMouseSettingsView: View {
    @ObservedObject var controller: TouchController

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 6) {
                Rubric(String(localized: "Die 3D-Maus am Pult"), color: Bauhaus.red)
                Text("SpaceMouse")
                    .font(Bauhaus.display(30))
                    .foregroundStyle(Bauhaus.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("Die Kappe scrollt, zoomt und dreht – wie zwei Finger auf der Tafel. Die Tasten schalten Kinetic.")
                    .font(Bauhaus.text(14))
                    .foregroundStyle(Bauhaus.soft)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 12) {
                Rectangle().fill(statusColor).frame(width: 14, height: 14)
                Text(statusText).font(Bauhaus.heading(15)).foregroundStyle(Bauhaus.ink)
            }

            Toggle("Kappe und Tasten steuern Kinetic", isOn: $controller.spaceMouse.enabled)
                .toggleStyle(.switch).tint(Bauhaus.blue)

            SpaceMousePractice(controller: controller)

            GestureGallery(cardHeight: 130, minCardWidth: 220, groups: [.spaceMouse])

            Rectangle().fill(Bauhaus.ink).frame(height: 2)

            Text("KAPPE").font(Bauhaus.display(16)).tracking(1.2).foregroundStyle(Bauhaus.ink)
                .accessibilityLabel(String(localized: "KAPPE").localizedCapitalized)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 10) {
                gestureRow(String(localized: "Scrollen"), String(localized: "Kappe seitlich schieben"), color: Bauhaus.blue,
                           on: $controller.spaceMouse.scroll, invert: $controller.spaceMouse.invertScroll)
                gestureRow(String(localized: "Zoomen"), String(localized: "Kappe hochziehen oder hineindrücken"), color: Bauhaus.red,
                           on: $controller.spaceMouse.zoom, invert: $controller.spaceMouse.invertZoom)
                gestureRow(String(localized: "Drehen"), String(localized: "Kappe drehen"), color: Bauhaus.yellow,
                           on: $controller.spaceMouse.rotate, invert: $controller.spaceMouse.invertRotate)
            }
            HStack(spacing: 12) {
                Text("Tempo").accessibilityHidden(true).font(Bauhaus.heading(14)).foregroundStyle(Bauhaus.ink)
                Slider(value: $controller.spaceMouse.speed, in: 0.25...3) { Text("Tempo") }
                    .labelsHidden()
                    .accessibilityValue(String(format: "%.1f×", controller.spaceMouse.speed))
                    .tint(Bauhaus.blue)
                    .frame(maxWidth: 320)
                Text(String(format: "%.1f×", controller.spaceMouse.speed))
                    .font(.system(size: 13).monospacedDigit()).foregroundStyle(Bauhaus.soft)
            }
            Text("Es gilt immer nur eine Geste, bis die Kappe wieder losgelassen ist – so zoomt ein leichtes Drücken beim Scrollen nicht mit.")
                .font(Bauhaus.text(12)).foregroundStyle(Bauhaus.soft)
                .fixedSize(horizontal: false, vertical: true)

            Rectangle().fill(Bauhaus.ink).frame(height: 2)

            Text("TASTEN").font(Bauhaus.display(16)).tracking(1.2).foregroundStyle(Bauhaus.ink)
                .accessibilityLabel(String(localized: "TASTEN").localizedCapitalized)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .top, spacing: 18) {
                ForEach(0..<buttonCount, id: \.self) { i in
                    buttonSetting(i)
                }
            }
            Text("Drück eine Taste – sie leuchtet hier auf.")
                .font(Bauhaus.text(12)).foregroundStyle(Bauhaus.soft)

            Rectangle().fill(Bauhaus.ink).frame(height: 2)

            Text("3D-PROGRAMME").font(Bauhaus.display(16)).tracking(1.2).foregroundStyle(Bauhaus.ink)
                .accessibilityLabel(String(localized: "3D-PROGRAMME").localizedCapitalized)
                .accessibilityAddTraits(.isHeader)
            Text(controller.spaceMouseSource == .driver
                 ? "In diesen Programmen hält Kinetic sich heraus – dort arbeitet die SpaceMouse wie gewohnt mit dem 3Dconnexion-Treiber."
                 : "In diesen Programmen hält Kinetic sich heraus.")
                .font(Bauhaus.text(13)).foregroundStyle(Bauhaus.soft)
                .fixedSize(horizontal: false, vertical: true)
            FlowList(items: controller.spaceMouse.apps) { id in
                controller.spaceMouse.apps.removeAll { $0 == id }
            }
            HStack(spacing: 10) {
                Button("Programm hinzufügen …") { addApp() }.bauhausSecondaryButton()
                Button("Standardliste") { controller.spaceMouse.apps = SpaceMouseApps.defaults }.bauhausSecondaryButton()
            }
        }
    }

    private var buttonCount: Int {
        max(2, controller.spaceMouse.buttons.count, (controller.spaceMouseLastButton ?? 0) + 1)
    }

    private var statusText: String {
        if let app = controller.spaceMousePausedFor { return String(localized: "Pause – \(app) nutzt die SpaceMouse") }
        if !controller.spaceMouse.enabled { return String(localized: "Ausgeschaltet") }
        let via = controller.spaceMouseSource == .driver ? String(localized: "über den 3Dconnexion-Treiber") : String(localized: "direkt")
        if let name = controller.spaceMouseDevice { return String(localized: "\(name) verbunden · \(via)") }
        return controller.spaceMouseSource == .driver
            ? String(localized: "Bereit · über den 3Dconnexion-Treiber")
            : String(localized: "Keine SpaceMouse gefunden")
    }

    private var statusColor: Color {
        controller.spaceMousePausedFor != nil || !controller.spaceMouse.enabled ? Bauhaus.yellow
            : controller.spaceMouseDevice != nil || controller.spaceMouseSource == .driver ? Bauhaus.blue : Bauhaus.red
    }

    private func gestureRow(_ title: String, _ detail: String, color: Color,
                            on: Binding<Bool>, invert: Binding<Bool>) -> some View {
        HStack(spacing: 14) {
            Rectangle().fill(color).frame(width: 12, height: 12)
                .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 1.5))
            Toggle(isOn: on) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(Bauhaus.heading(14)).foregroundStyle(Bauhaus.ink)
                    Text(detail).font(Bauhaus.text(12)).foregroundStyle(Bauhaus.soft)
                }
            }
            .toggleStyle(.switch).tint(Bauhaus.blue)
            .frame(width: 320, alignment: .leading)
            Toggle("Richtung umkehren", isOn: invert)
                .toggleStyle(.checkbox)
                .accessibilityLabel(Text(verbatim: "\(title): \(String(localized: "Richtung umkehren"))"))
                .disabled(!on.wrappedValue)
        }
    }

    private func buttonSetting(_ i: Int) -> some View {
        let binding = Binding<SpaceMouseAction>(
            get: { controller.spaceMouse.action(forButton: i) },
            set: { a in
                var list = controller.spaceMouse.buttons
                while list.count <= i { list.append(.none) }
                list[i] = a
                controller.spaceMouse.buttons = list
            })
        let lit = controller.spaceMouseLastButton == i
        return VStack(alignment: .leading, spacing: 10) {
            Text("TASTE \(i + 1)").font(Bauhaus.display(14)).tracking(1).foregroundStyle(Bauhaus.ink)
                .accessibilityHidden(true)  // das Menü daneben heißt genauso
            Picker("Taste \(i + 1)", selection: binding) {
                ForEach(SpaceMouseAction.allCases, id: \.self) { Text(Self.label($0)).tag($0) }
            }
            .labelsHidden()
            .frame(maxWidth: 240)
        }
        .padding(14)
        .bauhausGlass(in: RoundedRectangle(cornerRadius: 18), tint: lit ? Bauhaus.red : nil)
        .animation(.easeInOut(duration: 0.2), value: lit)
    }

    static func label(_ a: SpaceMouseAction) -> String {
        switch a {
        case .none: String(localized: "Nichts")
        case .cycleMode: String(localized: "Modus wechseln")
        case .toggleTouch: String(localized: "Touch an/aus")
        case .calibrate: String(localized: "Kalibrieren")
        case .openSettings: String(localized: "Einstellungen öffnen")
        }
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.message = String(localized: "Programme wählen, in denen die SpaceMouse dem Programm gehört.")
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            if let id = Bundle(url: url)?.bundleIdentifier { controller.addSpaceMouseApp(bundleID: id) }
        }
    }
}

/// Einträge als Kärtchen nebeneinander, jedes mit Entfernen-Knopf.
private struct FlowList: View {
    let items: [String]
    let remove: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { id in
                HStack(spacing: 6) {
                    Text(Self.display(id)).font(Bauhaus.text(12)).foregroundStyle(Bauhaus.ink)
                        .lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 4)
                    Button { remove(id) } label: { Image(systemName: "minus.circle") }
                        .buttonStyle(.plain).foregroundStyle(Bauhaus.soft)
                        .accessibilityLabel("\(Self.display(id)) entfernen")
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(Capsule().fill(Bauhaus.surface.opacity(0.6)))
            }
        }
    }

    /// Installiertes Programm mit Namen zeigen, sonst die Kennung
    static func display(_ id: String) -> String {
        let trimmed = id.hasSuffix(".") ? String(id.dropLast()) : id
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: trimmed) {
            return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        }
        return id.hasSuffix(".") ? "\(trimmed) …" : id
    }
}
