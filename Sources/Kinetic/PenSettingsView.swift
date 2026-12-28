import SwiftUI
import KineticCore

/// Was jedes Stiftende tut und ob die flache Hand radiert.
/// Setzt man ein Ende auf die Tafel, leuchtet es in der Grafik auf.
struct PenSettingsView: View {
    @ObservedObject var controller: TouchController
    var showsPractice = true
    @State private var glow: ContactKind?
    @State private var glowTask: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 6) {
                Rubric(String(localized: "Zwei Enden, zwei Werkzeuge"), color: Bauhaus.red)
                Text("Der Stift")
                    .font(Bauhaus.display(30))
                    .foregroundStyle(Bauhaus.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("Die Tafel erkennt, welches Ende aufliegt. Lege fest, was jedes Ende tut – und setze es zum Ausprobieren einfach auf.")
                    .font(Bauhaus.text(14))
                    .foregroundStyle(Bauhaus.soft)
                    .fixedSize(horizontal: false, vertical: true)
            }

            PenIllustration(highlight: glow)
                .frame(height: 110)
                // Die Spitze zeigt zur Karte „Feines Ende“ – in Rechts-nach-links-Sprachen steht sie rechts
                .scaleEffect(x: AppLayout.direction == .rightToLeft ? -1 : 1)

            HStack(alignment: .top, spacing: 18) {
                EndSetting(title: String(localized: "Feines Ende"), detail: String(localized: "dünne Spitze"), color: Bauhaus.ink,
                           selection: $controller.thinPenFunction, active: glow == .thinPen)
                EndSetting(title: String(localized: "Breites Ende"), detail: String(localized: "dicke Rückseite"), color: Bauhaus.yellow,
                           selection: $controller.thickPenFunction, active: glow == .thickPen)
            }

            Text(glowText)
                .font(Bauhaus.heading(14))
                .foregroundStyle(glow == nil ? Bauhaus.soft : Bauhaus.redText)
                .animation(.easeInOut(duration: 0.2), value: glow)

            Rectangle().fill(Bauhaus.ink).frame(height: 2)

            HStack(alignment: .center, spacing: 20) {
                HalfDisc()
                    .fill(Bauhaus.yellow)
                    .overlay(HalfDisc().stroke(Bauhaus.ink, lineWidth: 2))
                    .frame(width: 72, height: 36)
                    .scaleEffect(glow == .palm ? 1.15 : 1)
                    .animation(.spring(duration: 0.3), value: glow)
                VStack(alignment: .leading, spacing: 6) {
                    Text("FLACHE HAND").font(Bauhaus.display(16)).tracking(1.2).foregroundStyle(Bauhaus.ink)
                        .accessibilityLabel(String(localized: "FLACHE HAND").localizedCapitalized)
                        .accessibilityAddTraits(.isHeader)
                    Toggle("Wischen radiert – wie ein Schwamm an der Tafel", isOn: $controller.palmErases)
                        .toggleStyle(.switch)
                        .tint(Bauhaus.blue)
                    Text("Nur aufgelegt löscht die Hand nichts; erst Wischen radiert.")
                        .font(Bauhaus.text(12)).foregroundStyle(Bauhaus.soft)
                }
            }

            Rectangle().fill(Bauhaus.ink).frame(height: 2)

            if showsPractice {
                PenPracticeBoard(controller: controller)
                Rectangle().fill(Bauhaus.ink).frame(height: 2)
            }

            VStack(alignment: .leading, spacing: 8) {
                Legend(color: Bauhaus.ink, title: String(localized: "Schreiben"), text: String(localized: "zeichnet einen Strich."))
                Legend(color: Bauhaus.red, title: String(localized: "Radieren"), text: String(localized: "löscht. In Miro und Goodnotes schaltet Kinetic dafür per Tastenkürzel um (E = Radiergummi, danach P = Stift)."))
                Legend(color: Bauhaus.blue, title: String(localized: "Bedienen"), text: String(localized: "klickt, zieht und scrollt wie ein Finger."))
            }
        }
        .onChange(of: controller.lastContactTime) { _, _ in
            glow = controller.lastContact
            Access.announce(glowText)
            glowTask?.cancel()
            glowTask = Task {
                try? await Task.sleep(for: .seconds(2.5))
                if !Task.isCancelled { glow = nil }
            }
        }
    }

    private var glowText: String {
        switch glow {
        case .thinPen: String(localized: "Erkannt: feines Ende")
        case .thickPen: String(localized: "Erkannt: breites Ende")
        case .finger: String(localized: "Erkannt: Finger")
        case .palm: String(localized: "Erkannt: flache Hand")
        case nil: String(localized: "Setze ein Stiftende auf die Tafel – es leuchtet hier auf.")
        }
    }
}

private struct Legend: View {
    let color: Color
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Rectangle().fill(color).frame(width: 10, height: 10)
            (Text(title).font(Bauhaus.display(13)) + Text(": " + text).font(Bauhaus.text(13)))
                .foregroundStyle(Bauhaus.soft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct EndSetting: View {
    let title: String
    let detail: String
    let color: Color
    @Binding var selection: PenFunction
    let active: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Rectangle().fill(color).frame(width: 14, height: 14)
                    .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 2))
                Caps(title).font(Bauhaus.display(14)).tracking(1).foregroundStyle(Bauhaus.ink)
                Text(detail).font(Bauhaus.text(12)).foregroundStyle(Bauhaus.soft)
            }
            ChoiceBar(title: title, values: PenFunction.allCases, selection: $selection) {
                switch $0 {
                case .write: String(localized: "Schreiben")
                case .erase: String(localized: "Radieren")
                case .operate: String(localized: "Bedienen")
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bauhausGlass(in: RoundedRectangle(cornerRadius: 18), tint: active ? Bauhaus.red : nil)
        .animation(.easeInOut(duration: 0.2), value: active)
    }
}

struct HalfDisc: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addArc(center: CGPoint(x: rect.midX, y: rect.maxY), radius: min(rect.width / 2, rect.height),
                 startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        p.closeSubpath()
        return p
    }
}

/// Liegender Stift: links das feine Ende (schwarze Spitze), rechts das breite (gelbes Quadrat).
struct PenIllustration: View {
    var highlight: ContactKind?

    var body: some View {
        FixedCanvas { ctx, size in
            let midY = size.height / 2
            let left = 50.0
            let right = size.width - 50
            let tipLen = 70.0
            let h = 30.0

            // Roter Kreis hinter dem erkannten Ende
            if highlight == .thinPen {
                ctx.fill(Path(ellipseIn: CGRect(x: left - 34, y: midY - 46, width: 92, height: 92)), with: .color(Bauhaus.red))
            }
            if highlight == .thickPen {
                ctx.fill(Path(ellipseIn: CGRect(x: right - 64, y: midY - 46, width: 92, height: 92)), with: .color(Bauhaus.red))
            }

            var cone = Path()
            cone.move(to: CGPoint(x: left, y: midY))
            cone.addLine(to: CGPoint(x: left + tipLen, y: midY - h / 2))
            cone.addLine(to: CGPoint(x: left + tipLen, y: midY + h / 2))
            cone.closeSubpath()
            ctx.fill(cone, with: .color(Bauhaus.ink))

            ctx.fill(Path(CGRect(x: left + tipLen, y: midY - h / 2, width: right - left - tipLen - 46, height: h)),
                     with: .color(Bauhaus.ink))
            // Blaues Griffband
            ctx.fill(Path(CGRect(x: left + tipLen + 30, y: midY - h / 2, width: 60, height: h)), with: .color(Bauhaus.blue))

            let cap = CGRect(x: right - 46, y: midY - h * 0.7, width: 46, height: h * 1.4)
            ctx.fill(Path(cap), with: .color(Bauhaus.yellow))
            ctx.stroke(Path(cap), with: .color(Bauhaus.ink), lineWidth: 3)
        }
        .animation(.easeInOut(duration: 0.25), value: highlight)
        .accessibilityElement()
        .accessibilityLabel("Stift mit feinem Ende links und breitem Ende rechts")
    }
}
