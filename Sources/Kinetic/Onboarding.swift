import SwiftUI
import Combine
import KineticCore

/// Einmalige Einführung beim ersten Start – auf dem Touch-Display, mit großen Flächen zum Antippen.
struct OnboardingView: View {
    @ObservedObject var controller: TouchController
    let onFinish: () -> Void

    // Startseite per Startoption wählbar (-onboardingPage N), zum Prüfen der Gestaltung
    @AccessibilityFocusState private var titleFocused: Bool
    @State private var page = Page(rawValue: UserDefaults.standard.integer(forKey: "onboardingPage")) ?? .welcome
    private let refresh = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    enum Page: Int, CaseIterable {
        case welcome, permissions, connection, calibration, practice, pen, gestures, spaceMouse

        var color: Color {
            switch self {
            case .welcome, .calibration: Bauhaus.red
            case .permissions, .pen: Bauhaus.yellow
            case .connection, .practice, .gestures: Bauhaus.blue
            case .spaceMouse: Bauhaus.ink
            }
        }
    }

    var body: some View {
        pageView
            .font(Bauhaus.text(13))
            .id(controller.textScale)  // Schriften neu aufbauen
            .frame(minWidth: 980, minHeight: 680)
            .onReceive(refresh) { _ in controller.refreshPermissions() }
    }

    private var pageView: some View {
        ZStack {
            BauhausBackdrop(variant: page.rawValue)
                .animation(.easeInOut(duration: 0.6), value: page)

            HStack(spacing: 0) {
                artPanel
                    .frame(width: 380)
                VStack(alignment: .leading, spacing: 0) {
                    // Kein Scrollen: passt eine Seite nicht, wird sie als Ganzes verkleinert.
                    // Mit großer Schrift wäre das widersinnig – dann scrollt sie.
                    Group {
                        if controller.textScale == .normal {
                            ScaleToFit { paddedContent }
                        } else {
                            ScrollView { paddedContent.frame(maxWidth: .infinity, alignment: .leading) }
                        }
                    }
                    .id(page)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                            removal: .opacity))
                    footer
                        .padding(.horizontal, 44)
                        .padding(.vertical, 28)
                }
                .bauhausGlass(in: RoundedRectangle(cornerRadius: 34))
                .padding(24)
            }
        }
    }

    // MARK: Bildspalte

    private var artPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(String(format: "%02d", page.rawValue + 1))
                .font(Bauhaus.condensed(150))
                .foregroundStyle(Bauhaus.ink)
                .contentTransition(.numericText())
                .padding(.top, 30)
            Rectangle().fill(Bauhaus.ink).frame(width: 120, height: 6)
            Spacer()
            OnboardingArt(page: page, connected: controller.isConnected)
                .frame(height: 300)
                .id(page)
                .transition(.scale(scale: 0.8).combined(with: .opacity))
            Spacer()
        }
        .padding(.leading, 48)
        .padding(.trailing, 12)
        .accessibilityHidden(true)
        .animation(.spring(duration: 0.5), value: page)
    }

    // MARK: Inhalt je Seite

    private var paddedContent: some View {
        content
            .padding(.top, 56)
            .padding(.horizontal, 44)
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case .welcome:
            VStack(alignment: .leading, spacing: 34) {
                header(String(localized: "Willkommen"), String(localized: "Die Tafel wird zum Mac."),
                       String(localized: "Kinetic macht dein Touch-Display zu einem großen Trackpad mit Stift."))
                HStack(spacing: 16) {
                    FeatureTile(shape: .circle, color: Bauhaus.blue, title: String(localized: "Finger"), text: String(localized: "tippen, scrollen, zoomen, drehen"))
                    FeatureTile(shape: .triangle, color: Bauhaus.ink, title: String(localized: "Stift"), text: String(localized: "feines Ende schreibt, breites radiert"))
                    FeatureTile(shape: .halfDisc, color: Bauhaus.yellow, title: String(localized: "Hand"), text: String(localized: "wischt weg wie ein Schwamm"))
                }
                HStack(spacing: 14) {
                    Button("Einfachen Modus verwenden") { WindowManager.shared.startEasyMode(controller) }
                        .bauhausSecondaryButton(large: true)
                        .accessibilityHint("Große Knöpfe, wenig Text. Ein Finger tippt und blättert, mehr nicht – nichts löst sich aus Versehen aus.")
                    Text("Große Knöpfe, wenig Text. Ein Finger tippt und blättert, mehr nicht – nichts löst sich aus Versehen aus.")
                        .font(Bauhaus.text(14)).foregroundStyle(Bauhaus.soft)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityHidden(true)
                }
            }
        case .permissions:
            VStack(alignment: .leading, spacing: 26) {
                header(String(localized: "Zwei Erlaubnisse"), String(localized: "Kurz freigeben."),
                       String(localized: "macOS fragt einmal nach, bevor eine App Berührungen lesen und in Klicks verwandeln darf."))
                PermissionRow(color: Bauhaus.red, title: String(localized: "Eingabeüberwachung"),
                              text: String(localized: "damit Kinetic die Tafel lesen darf"),
                              granted: controller.hasInputMonitoring) { controller.requestInputMonitoring() }
                PermissionRow(color: Bauhaus.blue, title: String(localized: "Bedienungshilfen"),
                              text: String(localized: "damit aus Berührungen Klicks, Striche und Gesten werden"),
                              granted: controller.hasAccessibility) { controller.requestAccessibility() }
                if !controller.hasInputMonitoring || !controller.hasAccessibility {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Kinetic fehlt in der Liste? Zieh die App aus dem Finder hinein oder füge sie mit + hinzu. Ältere Einträge wie TouchBridge, Gestenwerk oder Kinetik kannst du mit − entfernen.")
                            .font(Bauhaus.text(14))
                            .foregroundStyle(Bauhaus.soft)
                            .fixedSize(horizontal: false, vertical: true)
                        Button("Kinetic im Finder zeigen") { controller.revealAppInFinder() }
                            .bauhausSecondaryButton()
                    }
                }
            }
        case .connection:
            VStack(alignment: .leading, spacing: 26) {
                header(String(localized: "Verbindung"), controller.isConnected ? String(localized: "Tafel gefunden.") : String(localized: "Tafel suchen …"),
                       controller.isConnected
                           ? String(localized: "Das Display ist verbunden und Kinetic hat es übernommen.")
                           : String(localized: "Ist das USB-Kabel des Displays am Mac?"))
                HStack(spacing: 12) {
                    Rectangle().fill(controller.isConnected ? Bauhaus.blue : Bauhaus.red).frame(width: 14, height: 14)
                    Text(controller.statusText).font(Bauhaus.heading(15)).foregroundStyle(Bauhaus.ink)
                }
                ForeignDriverCard(controller: controller)
                if !controller.isConnected {
                    Button("Erneut suchen") { controller.updateDisplay() }
                        .bauhausSecondaryButton(large: true)
                }
            }
        case .calibration:
            if controller.isCalibrated || controller.usesModelCalibration {
                calibrationCheck
            } else {
                calibrationControls
            }
        case .practice:
            VStack(alignment: .leading, spacing: 18) {
                header(String(localized: "Gesten üben"), String(localized: "Probier jede Geste einmal."),
                       String(localized: "Sieben kleine Aufgaben – jede klappt nur mit der richtigen Geste. Du musst nicht alle schaffen."))
                GesturePractice(listWidth: 210, stageHeight: 330, showsHeader: false)
            }
        case .pen:
            PenSettingsView(controller: controller, showsPractice: false)
        case .gestures:
            VStack(alignment: .leading, spacing: 22) {
                header(String(localized: "Gesten"), String(localized: "Das kann die Tafel."),
                       String(localized: "Alle Gesten und das Übungsfeld findest du jederzeit wieder unter „Gesten und Einstellungen …“ im Menü."))
                GestureGallery(cardHeight: 84, minCardWidth: 140)
            }
        case .spaceMouse:
            VStack(alignment: .leading, spacing: 18) {
                header("SpaceMouse", String(localized: "Auch die 3D-Maus macht mit."),
                       String(localized: "Die Kappe scrollt, zoomt und dreht, die Tasten schalten Kinetic. In 3D-Programmen bleibt sie, wie sie war."))
                SpaceMousePractice(controller: controller, listWidth: 200, stageHeight: 300, showsHeader: false)
            }
        }
    }

    /// Die SpaceMouse-Seite gibt es nur, wenn eine angeschlossen ist.
    private var pages: [Page] {
        Page.allCases.filter { $0 != .spaceMouse || controller.spaceMouseDevice != nil }
    }

    /// Nach der Kalibrierung (oder mit Grundkalibrierung des Modells): kompakter Status und gleich ausprobieren.
    private var calibrationCheck: some View {
        VStack(alignment: .leading, spacing: 16) {
            Rubric(String(localized: "Kalibrierung"), color: page.color)
            Text(controller.isCalibrated ? "Trifft alles?" : "Dein Modell ist bekannt.")
                .font(Bauhaus.display(38))
                .foregroundStyle(Bauhaus.ink)
                .accessibilityAddTraits(.isHeader)
            Text(controller.isCalibrated
                 ? "Probier Stift und Hand aus. Liegt etwas daneben, kalibriere einfach noch einmal. Die Gesten kommen im nächsten Schritt."
                 : "Kinetic bringt eine Grundkalibrierung mit. Probier Stift und Hand aus – liegt etwas daneben, kalibriere selbst.")
                .font(Bauhaus.text(15))
                .foregroundStyle(Bauhaus.soft)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 12) {
                Rectangle().fill(controller.isCalibrated ? Bauhaus.blue : Bauhaus.yellow).frame(width: 14, height: 14)
                Text(controller.calibrationText).font(Bauhaus.heading(14)).foregroundStyle(Bauhaus.ink)
                Spacer()
                Button(controller.isCalibrated ? "Noch einmal kalibrieren" : "Selbst kalibrieren") {
                    controller.startCalibration()
                }
                .bauhausSecondaryButton()
            }
            PenPracticeBoard(controller: controller, height: 200, showsHeader: false)
        }
    }

    private var calibrationControls: some View {
            VStack(alignment: .leading, spacing: 26) {
                if controller.usesModelCalibration {
                    header(String(localized: "Kalibrierung"), String(localized: "Dein Modell ist bekannt."),
                           String(localized: "Kinetic bringt für \(controller.profile?.name ?? String(localized: "diese Tafel")) eine Grundkalibrierung mit. Probiere es unten aus: Liegt der Strich genau unter der Spitze und trifft der Finger, kannst du weiter. Sonst kalibriere – fünf Kreuze, fünf Tipps."))
                } else {
                    header(String(localized: "Kalibrierung"), String(localized: "Fünf Kreuze, fünf Tipps."),
                           String(localized: "Damit der Strich genau unter der Spitze liegt. Tippe jeweils in die Mitte des Kreuzes und halte kurz. Mit Esc brichst du ab."))
                }
                HStack(spacing: 12) {
                    Rectangle().fill(controller.isCalibrated ? Bauhaus.blue : controller.usesModelCalibration ? Bauhaus.yellow : Bauhaus.red)
                        .frame(width: 14, height: 14)
                    Text(controller.calibrationText).font(Bauhaus.heading(15)).foregroundStyle(Bauhaus.ink)
                }
                Button(controller.isCalibrated ? "Noch einmal kalibrieren" : controller.usesModelCalibration ? "Trotzdem kalibrieren" : "Kalibrierung starten") {
                    controller.startCalibration()
                }
                .bauhausButton(Bauhaus.blue, large: true)
            }
    }

    private func header(_ rubric: String, _ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Rubric(rubric, color: page.color == Bauhaus.yellow ? Bauhaus.ink : page.color)
            Text(title)
                .font(Bauhaus.display(46))
                .foregroundStyle(Bauhaus.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($titleFocused)
                .fixedSize(horizontal: false, vertical: true)
            Text(text)
                .font(Bauhaus.text(18))
                .foregroundStyle(Bauhaus.soft)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 560, alignment: .leading)
        }
    }

    // MARK: Fußzeile

    private var footer: some View {
        VStack(alignment: .trailing, spacing: 18) {
            if page == pages.last {
                Toggle("Mit dem Mac starten", isOn: $controller.launchAtLogin)
                    .toggleStyle(BauhausCheckbox())
                    .fixedSize()
            }
            footerButtons
        }
    }

    private var footerButtons: some View {
        HStack(spacing: 18) {
            HStack(spacing: 8) {
                ForEach(Array(pages.enumerated()), id: \.element) { i, p in
                    Button { go(to: p) } label: {
                        Rectangle()
                            .fill(p == page ? p.color : Bauhaus.ink.opacity(0.18))
                            .frame(width: p == page ? 34 : 14, height: 14)
                            .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: p == page ? 2 : 1))
                            // größere Trefferfläche als das sichtbare Quadrat
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(stepLabel(i))
                    .accessibilityAddTraits(p == page ? .isSelected : [])
                }
            }
            .animation(.spring(duration: 0.35), value: page)
            Spacer()
            let index = pages.firstIndex(of: page) ?? 0
            if index > 0 {
                Button("Zurück") { go(to: pages[index - 1]) }
                    .keyboardShortcut(.leftArrow, modifiers: .command)
                    .bauhausSecondaryButton(large: true)
            }
            if index >= pages.count - 1 {
                Button("Los geht’s") { onFinish() }
                    .keyboardShortcut(.defaultAction)
                    .bauhausButton(Bauhaus.red, large: true)
            } else {
                Button(page == .welcome ? "Einrichten" : "Weiter") {
                    go(to: pages[index + 1])
                }
                .keyboardShortcut(.defaultAction)
                .bauhausButton(page == .welcome ? Bauhaus.red : Bauhaus.ink, large: true)
            }
        }
    }

    private func go(to p: Page) {
        withAnimation(.spring(duration: 0.5)) { page = p }
        titleFocused = true
        Access.announce(stepLabel(pages.firstIndex(of: p) ?? 0))
    }

    private func stepLabel(_ i: Int) -> String { String(localized: "Schritt \(i + 1) von \(pages.count)") }
}

/// Ankreuzfeld im Bauhaus-Stil: Quadrat mit Tuschrand, angekreuzt gelb gefüllt.
private struct BauhausCheckbox: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 10) {
                Rectangle()
                    .fill(configuration.isOn ? Bauhaus.yellow : Color.clear)
                    .frame(width: 24, height: 24)
                    .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 2))
                    .overlay {
                        if configuration.isOn {
                            Image(systemName: "checkmark").font(.system(size: 14, weight: .heavy)).foregroundStyle(Bauhaus.black)
                        }
                    }
                configuration.label
                    .font(Bauhaus.heading(17))
                    .foregroundStyle(Bauhaus.ink)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

private struct FeatureTile: View {
    enum Form { case circle, triangle, halfDisc }
    let shape: Form
    let color: Color
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Group {
                switch shape {
                case .circle: Circle().fill(color).overlay(Circle().stroke(Bauhaus.ink, lineWidth: 2))
                case .triangle: Triangle().fill(color)
                case .halfDisc: HalfDisc().fill(color).overlay(HalfDisc().stroke(Bauhaus.ink, lineWidth: 2)).padding(.top, 14)
                }
            }
            .frame(width: 56, height: 50)
            Caps(title).font(Bauhaus.display(18)).tracking(1.2).foregroundStyle(Bauhaus.ink)
            Text(text).font(Bauhaus.text(14)).foregroundStyle(Bauhaus.soft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 190, alignment: .topLeading)
        .bauhausGlass(in: RoundedRectangle(cornerRadius: 24))
        .accessibilityElement(children: .combine)
    }
}

private struct PermissionRow: View {
    let color: Color
    let title: String
    let text: String
    let granted: Bool
    let action: () -> Void

    var body: some View {
        HStack(spacing: 18) {
            ZStack {
                Circle().fill(granted ? Bauhaus.blue : color)
                Circle().stroke(Bauhaus.ink, lineWidth: 2)
                Image(systemName: granted ? "checkmark" : "lock.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 52, height: 52)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Caps(title).font(Bauhaus.display(16)).tracking(1).foregroundStyle(Bauhaus.ink)
                Text(text).font(Bauhaus.text(14)).foregroundStyle(Bauhaus.soft)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            if granted {
                Text("ERLAUBT").font(Bauhaus.display(14)).tracking(1.4).foregroundStyle(Bauhaus.blue)
                    .accessibilityLabel(String(localized: "ERLAUBT").localizedCapitalized)
            } else {
                Button("Erlauben …", action: action).bauhausButton(color)
                    .accessibilityLabel(Text(verbatim: "\(title): \(String(localized: "Erlauben …"))"))
            }
        }
        .padding(18)
        .bauhausGlass(in: RoundedRectangle(cornerRadius: 22))
        .animation(.spring(duration: 0.4), value: granted)
    }
}

/// Große, ruhig bewegte Komposition je Seite.
private struct OnboardingArt: View {
    let page: OnboardingView.Page
    let connected: Bool

    var body: some View {
        MotionTimeline(still: 2.6) { time in
            FixedCanvas { ctx, size in
                let s = min(size.width, size.height)
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                switch page {
                case .welcome: welcome(ctx, s, c, time)
                case .permissions: permissions(ctx, s, c, time)
                case .connection: connection(ctx, s, c, time)
                case .calibration: calibration(ctx, s, c, time)
                case .practice: practice(ctx, s, c, time)
                case .pen: pen(ctx, s, c, time)
                case .gestures: gestures(ctx, s, c, time)
                case .spaceMouse: spaceMouse(ctx, s, c, time)
                }
            }
        }
    }

    /// Tafel auf Rollständer (wie das App-Icon), ein roter Strich schreibt sich selbst.
    private func board(_ ctx: GraphicsContext, _ s: CGFloat, _ c: CGPoint) -> CGRect {
        let frame = CGRect(x: c.x - s * 0.46, y: c.y - s * 0.42, width: s * 0.92, height: s * 0.56)
        ctx.fill(Path(frame), with: .color(Bauhaus.surface))
        ctx.stroke(Path(frame), with: .color(Bauhaus.ink), lineWidth: 5)
        ctx.fill(Path(CGRect(x: c.x - 5, y: frame.maxY, width: 10, height: s * 0.28)), with: .color(Bauhaus.ink))
        ctx.fill(Path(CGRect(x: c.x - s * 0.26, y: frame.maxY + s * 0.28, width: s * 0.52, height: 10)), with: .color(Bauhaus.ink))
        for dx in [-0.24, 0.24] {
            let wc = CGPoint(x: c.x + s * dx, y: frame.maxY + s * 0.33)
            ctx.fill(Path(ellipseIn: CGRect(x: wc.x - 9, y: wc.y - 9, width: 18, height: 18)), with: .color(Bauhaus.ink))
        }
        return frame
    }

    private func welcome(_ ctx: GraphicsContext, _ s: CGFloat, _ c: CGPoint, _ time: Double) {
        let frame = board(ctx, s, c)
        let t = (time / 4).truncatingRemainder(dividingBy: 1)
        let k = min(1, t / 0.7)
        var path = Path()
        let steps = 90
        for i in 0...Int(Double(steps) * k) {
            let q = Double(i) / Double(steps)
            let x = frame.minX + frame.width * (0.12 + 0.72 * q)
            let y = frame.midY - frame.height * 0.18 * sin(q * .pi * 4) * (0.5 + 0.5 * cos(q * .pi))
            if i == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
        }
        var faded = ctx
        faded.opacity = t > 0.9 ? (1 - (t - 0.9) / 0.1) : 1
        faded.stroke(path, with: .color(Bauhaus.red), style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
        let dot = CGPoint(x: frame.maxX - frame.width * 0.12, y: frame.maxY - frame.height * 0.2)
        let pulse = 1 + 0.15 * sin(time * 3)
        let r = 14 * pulse
        ctx.fill(Path(ellipseIn: CGRect(x: dot.x - r, y: dot.y - r, width: 2 * r, height: 2 * r)), with: .color(Bauhaus.blue))
    }

    private func permissions(_ ctx: GraphicsContext, _ s: CGFloat, _ c: CGPoint, _ time: Double) {
        let swing = sin(time * 1.2) * 0.12
        var g = ctx
        g.translateBy(x: c.x, y: c.y)
        g.rotate(by: .radians(swing))
        g.fill(Path(ellipseIn: CGRect(x: -s * 0.42, y: -s * 0.42, width: s * 0.5, height: s * 0.5)), with: .color(Bauhaus.red))
        g.fill(Path(CGRect(x: -s * 0.02, y: -s * 0.1, width: s * 0.42, height: s * 0.42)), with: .color(Bauhaus.blue))
        // Schlüssel aus Grundformen
        g.stroke(Path(ellipseIn: CGRect(x: -s * 0.36, y: -s * 0.36, width: s * 0.22, height: s * 0.22)), with: .color(.white), lineWidth: 8)
        g.fill(Path(CGRect(x: -s * 0.14, y: -s * 0.27, width: s * 0.34, height: 8)), with: .color(.white))
        g.fill(Path(CGRect(x: s * 0.1, y: -s * 0.27, width: 8, height: s * 0.08)), with: .color(.white))
    }

    private func connection(_ ctx: GraphicsContext, _ s: CGFloat, _ c: CGPoint, _ time: Double) {
        let frame = board(ctx, s, c)
        let center = CGPoint(x: frame.midX, y: frame.midY)
        for i in 0..<3 {
            let k = ((time / 2.2) + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            let r = s * 0.08 + s * 0.4 * k
            ctx.stroke(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)),
                       with: .color((connected ? Bauhaus.blue : Bauhaus.red).opacity(1 - k)), lineWidth: 4)
        }
        ctx.fill(Path(ellipseIn: CGRect(x: center.x - 16, y: center.y - 16, width: 32, height: 32)),
                 with: .color(connected ? Bauhaus.blue : Bauhaus.red))
    }

    private func calibration(_ ctx: GraphicsContext, _ s: CGFloat, _ c: CGPoint, _ time: Double) {
        let rect = CGRect(x: c.x - s * 0.46, y: c.y - s * 0.32, width: s * 0.92, height: s * 0.64)
        ctx.fill(Path(rect), with: .color(Bauhaus.surface))
        ctx.stroke(Path(rect), with: .color(Bauhaus.ink), lineWidth: 5)
        let active = Int(time / 0.9) % Calibration.targets.count
        for (i, target) in Calibration.targets.enumerated() {
            let p = CGPoint(x: rect.minX + rect.width * target.x, y: rect.minY + rect.height * target.y)
            let arm: CGFloat = i == active ? 24 : 12
            var cross = Path()
            cross.move(to: CGPoint(x: p.x - arm, y: p.y))
            cross.addLine(to: CGPoint(x: p.x + arm, y: p.y))
            cross.move(to: CGPoint(x: p.x, y: p.y - arm))
            cross.addLine(to: CGPoint(x: p.x, y: p.y + arm))
            ctx.stroke(cross, with: .color(Bauhaus.ink), lineWidth: i == active ? 4 : 2)
            if i == active {
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 9, y: p.y - 9, width: 18, height: 18)), with: .color(Bauhaus.red))
            }
        }
    }

    private func pen(_ ctx: GraphicsContext, _ s: CGFloat, _ c: CGPoint, _ time: Double) {
        var g = ctx
        g.translateBy(x: c.x, y: c.y)
        g.rotate(by: .radians(-0.7 + sin(time * 0.8) * 0.15))
        let L = s * 0.95
        let h = s * 0.1
        var cone = Path()
        cone.move(to: CGPoint(x: -L / 2, y: 0))
        cone.addLine(to: CGPoint(x: -L / 2 + s * 0.18, y: -h / 2))
        cone.addLine(to: CGPoint(x: -L / 2 + s * 0.18, y: h / 2))
        cone.closeSubpath()
        g.fill(cone, with: .color(Bauhaus.ink))
        g.fill(Path(CGRect(x: -L / 2 + s * 0.18, y: -h / 2, width: L - s * 0.32, height: h)), with: .color(Bauhaus.ink))
        g.fill(Path(CGRect(x: -L / 2 + s * 0.28, y: -h / 2, width: s * 0.16, height: h)), with: .color(Bauhaus.blue))
        let cap = CGRect(x: L / 2 - s * 0.14, y: -h * 0.7, width: s * 0.14, height: h * 1.4)
        g.fill(Path(cap), with: .color(Bauhaus.yellow))
        g.stroke(Path(cap), with: .color(Bauhaus.ink), lineWidth: 4)
    }

    /// Zwei Finger ziehen einen blauen Kreis auf und lassen ihn wieder los.
    private func practice(_ ctx: GraphicsContext, _ s: CGFloat, _ c: CGPoint, _ time: Double) {
        let k = 0.5 + 0.5 * sin(time * 1.6)
        let r = s * (0.16 + 0.16 * k)
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(Bauhaus.blue))
        let target = s * 0.34
        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - target, y: c.y - target, width: 2 * target, height: 2 * target)),
                   with: .color(Bauhaus.ink), style: StrokeStyle(lineWidth: 4, dash: [10, 8]))
        let d = r * 0.9 + s * 0.06
        for sign in [-1.0, 1.0] {
            let p = CGPoint(x: c.x + sign * d * 0.7, y: c.y - sign * d * 0.7)
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 15, y: p.y - 15, width: 30, height: 30)), with: .color(Bauhaus.ink))
        }
    }

    private func gestures(_ ctx: GraphicsContext, _ s: CGFloat, _ c: CGPoint, _ time: Double) {
        let spread = 0.5 + 0.5 * sin(time * 1.4)
        let size = s * (0.45 + 0.25 * spread)
        var g = ctx
        g.translateBy(x: c.x, y: c.y)
        g.rotate(by: .radians(time * 0.25))
        g.fill(Path(ellipseIn: CGRect(x: -size * 0.5, y: -size * 0.5, width: size * 0.62, height: size * 0.62)), with: .color(Bauhaus.yellow))
        g.fill(Path(CGRect(x: -size * 0.05, y: -size * 0.12, width: size * 0.55, height: size * 0.55)), with: .color(Bauhaus.red))
        var tri = Path()
        tri.move(to: CGPoint(x: -size * 0.5, y: size * 0.48))
        tri.addLine(to: CGPoint(x: -size * 0.2, y: -size * 0.05))
        tri.addLine(to: CGPoint(x: size * 0.1, y: size * 0.48))
        tri.closeSubpath()
        g.fill(tri, with: .color(Bauhaus.blue))
        let r = s * (0.22 + 0.2 * spread)
        for sign in [-1.0, 1.0] {
            let p = CGPoint(x: c.x + sign * r * 0.8, y: c.y - sign * r * 0.6)
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 16, y: p.y - 16, width: 32, height: 32)), with: .color(Bauhaus.blue))
            ctx.stroke(Path(ellipseIn: CGRect(x: p.x - 16, y: p.y - 16, width: 32, height: 32)), with: .color(Bauhaus.ink), lineWidth: 3)
        }
    }
}

extension OnboardingArt {
    /// SpaceMouse, deren Kappe sich hebt und dreht, darüber kreisen die drei Grundformen.
    fileprivate func spaceMouse(_ ctx: GraphicsContext, _ s: CGFloat, _ c: CGPoint, _ time: Double) {
        var g = ctx
        g.translateBy(x: c.x - s / 2, y: c.y - s / 2)
        let dc = DemoCanvas(ctx: g, size: CGSize(width: s, height: s))
        let lift = sin(time * 1.3) * 0.8
        let twist = sin(time * 0.7) * 0.9
        dc.spaceMouse(at: CGPoint(x: s * 0.5, y: s * 0.72), width: s * 0.78, lift: lift, twist: twist,
                      button: Int(time / 1.6) % 4 == 0 ? 0 : nil)
        let colors = [Bauhaus.red, Bauhaus.yellow, Bauhaus.blue]
        for i in 0..<3 {
            let a = time * 0.6 + Double(i) * 2 * .pi / 3
            let p = CGPoint(x: s * 0.5 + cos(a) * s * 0.3, y: s * 0.22 + sin(a) * s * 0.09)
            let r = s * 0.06
            let rect = CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)
            let shape: Path = i == 0 ? Path(rect) : i == 1 ? Path(ellipseIn: rect) : {
                var t = Path()
                t.move(to: CGPoint(x: rect.midX, y: rect.minY))
                t.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                t.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
                t.closeSubpath()
                return t
            }()
            g.fill(shape, with: .color(colors[i]))
            g.stroke(shape, with: .color(Bauhaus.ink), lineWidth: 2)
        }
    }
}

/// Zeigt den Inhalt in natürlicher Größe; ist er höher als der Platz, wird er als Ganzes verkleinert –
/// so bleibt jede Seite ohne Scrollen vollständig sichtbar.
struct ScaleToFit<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var natural: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let scale = natural > geo.size.height && natural > 0 ? geo.size.height / natural : 1
            content
                .frame(width: geo.size.width / scale, alignment: .topLeading)
                .fixedSize(horizontal: false, vertical: true)
                .background(GeometryReader { g in Color.clear.preference(key: NaturalHeightKey.self, value: g.size.height) })
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .onPreferenceChange(NaturalHeightKey.self) { h in
            if abs(h - natural) > 1 { natural = h }
        }
    }
}

private struct NaturalHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}
