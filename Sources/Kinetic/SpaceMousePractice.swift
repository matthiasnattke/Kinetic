import KineticCore
import SwiftUI

/// Übungsfeld für die SpaceMouse: kleine Aufgaben für Kappe und Tasten. Solange es offen ist und
/// Kinetic vorne liegt, gehen die Bewegungen hierher statt an andere Fenster.
struct SpaceMousePractice: View {
    @ObservedObject var controller: TouchController
    var listWidth: CGFloat = 230
    var stageHeight: CGFloat = 320
    var showsHeader = true
    @StateObject private var model = SpaceMousePracticeModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                if showsHeader {
                    VStack(alignment: .leading, spacing: 4) {
                        Rubric(String(localized: "Ausprobieren"), color: Bauhaus.blue)
                        Text("Übungsfeld").font(Bauhaus.display(22)).foregroundStyle(Bauhaus.ink).accessibilityAddTraits(.isHeader)
                    }
                }
                Spacer()
                Text("\(model.done.count) von \(SpaceMouseLesson.allCases.count) geschafft")
                    .font(Bauhaus.heading(13)).foregroundStyle(Bauhaus.soft)
                Button("Von vorn") { withAnimation { model.restart() } }
                    .bauhausSecondaryButton()
            }
            HStack(alignment: .top, spacing: 16) {
                VStack(spacing: 6) {
                    ForEach(SpaceMouseLesson.allCases) { lessonRow($0) }
                }
                .frame(width: listWidth)
                .accessibilityElement(children: .contain)
                stage
            }
        }
        .onAppear {
            controller.spaceMousePractice(true)
            model.buttonNames = { [controller] i in SpaceMouseSettingsView.label(controller.spaceMouse.action(forButton: i)) }
        }
        .onDisappear { controller.spaceMousePractice(false) }
        .onReceive(controller.spaceMouseFeed) { model.handle($0) }
    }

    private func lessonRow(_ lesson: SpaceMouseLesson) -> some View {
        let done = model.done.contains(lesson)
        return Button {
            withAnimation(.spring(duration: 0.3)) { model.select(lesson) }
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    Rectangle().fill(done ? lesson.color : Color.clear)
                    Rectangle().stroke(Bauhaus.ink, lineWidth: 2)
                    if done {
                        Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(Bauhaus.onColor(lesson.color))
                    }
                }
                .frame(width: 20, height: 20)
                VStack(alignment: .leading, spacing: 1) {
                    Caps(lesson.title).font(Bauhaus.display(12)).tracking(1).foregroundStyle(Bauhaus.ink)
                    Text(lesson.how).font(Bauhaus.text(11)).foregroundStyle(Bauhaus.soft)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 10).fill(model.lesson == lesson ? Bauhaus.surface.opacity(0.75) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(done ? String(localized: "Geschafft") : "")
        .accessibilityAddTraits(model.lesson == lesson ? .isSelected : [])
    }

    private var stage: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.lesson.task).font(Bauhaus.display(16)).foregroundStyle(Bauhaus.ink)
                    Text(model.lesson.detail).font(Bauhaus.text(12)).foregroundStyle(Bauhaus.soft)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                MotionTimeline(still: model.lesson.demo.period * 0.45) { time in
                    FixedCanvas { ctx, size in
                        let demo = model.lesson.demo
                        let t = (time / demo.period).truncatingRemainder(dividingBy: 1)
                        demo.draw(DemoCanvas(ctx: ctx, size: size), t)
                    }
                }
                .frame(width: 96, height: 56)
                .background(Bauhaus.paper)
                .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 1.5))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(Bauhaus.surface.opacity(0.75))

            Rectangle().fill(Bauhaus.ink).frame(height: 1.5)

            GeometryReader { geo in
                FixedCanvas { ctx, size in model.draw(ctx, size: size) }
                        .accessibilityElement()
                        .accessibilityLabel("Übungsfeld")
                        .accessibilityValue(model.lesson.task)
                    .onAppear { model.size = geo.size }
                    .onChange(of: geo.size) { _, s in model.size = s }
            }
            .keepsLeftToRight()
            .clipped()

            Rectangle().fill(Bauhaus.ink).frame(height: 1.5)

            Text(model.feedback.isEmpty ? " " : model.feedback)
                .accessibilityHidden(model.feedback.isEmpty)
                .font(Bauhaus.heading(14))
                .foregroundStyle(model.feedbackGood ? Bauhaus.blue : Bauhaus.redText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                .background(Bauhaus.surface.opacity(0.75))
                .animation(.easeInOut(duration: 0.2), value: model.feedback)
        }
        .frame(height: stageHeight)
        .accessibilityElement(children: .contain)
        .onChange(of: model.feedback) { _, new in Access.announce(new) }
        .onChange(of: model.lesson) { _, new in Access.announce(new.task) }
        .background(Bauhaus.paper)
        .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 2))
        .clipped()
    }
}

enum SpaceMouseLesson: String, CaseIterable, Identifiable {
    case scroll, zoom, rotate, button1, button2

    var id: String { rawValue }

    var title: String {
        switch self {
        case .scroll: String(localized: "Scrollen")
        case .zoom: String(localized: "Zoomen")
        case .rotate: String(localized: "Drehen")
        case .button1: String(localized: "Taste 1")
        case .button2: String(localized: "Taste 2")
        }
    }

    var how: String {
        switch self {
        case .scroll: String(localized: "Kappe schieben")
        case .zoom: String(localized: "Kappe hochziehen")
        case .rotate: String(localized: "Kappe drehen")
        case .button1: String(localized: "linke Taste")
        case .button2: String(localized: "rechte Taste")
        }
    }

    var task: String {
        switch self {
        case .scroll: String(localized: "Scrolle bis zum roten Ziel.")
        case .zoom: String(localized: "Zieh das Quadrat auf Rahmengröße.")
        case .rotate: String(localized: "Dreh das Dreieck in den Umriss.")
        case .button1: String(localized: "Drück die linke Taste.")
        case .button2: String(localized: "Drück die rechte Taste.")
        }
    }

    var detail: String {
        switch self {
        case .scroll: String(localized: "Kappe leicht von dir weg schieben – je weiter, desto schneller. Loslassen hält an.")
        case .zoom: String(localized: "Kappe sanft hochziehen vergrößert, hineindrücken verkleinert. Bewertet wird beim Loslassen.")
        case .rotate: String(localized: "Kappe wie einen Drehknopf im Uhrzeigersinn drehen, dann loslassen.")
        case .button1, .button2: String(localized: "Im Übungsfeld schaltet sie nichts um – hier siehst du nur, was sie sonst tut.")
        }
    }

    var color: Color {
        switch self {
        case .scroll: Bauhaus.blue
        case .zoom: Bauhaus.red
        case .rotate: Bauhaus.yellow
        case .button1, .button2: Bauhaus.ink
        }
    }

    var demo: GestureDemo {
        switch self {
        case .scroll: .smScroll
        case .zoom: .smZoom
        case .rotate: .smRotate
        case .button1, .button2: .smButtons
        }
    }
}

@MainActor
final class SpaceMousePracticeModel: ObservableObject {
    @Published var lesson: SpaceMouseLesson = .scroll
    @Published var done: Set<SpaceMouseLesson> = []
    @Published var feedback = ""
    @Published var feedbackGood = false
    @Published private var scrollOffset: CGFloat = 0
    @Published private var scale: CGFloat = 1
    @Published private var angle: Double = 0
    @Published private var lit: Int?
    var size = CGSize(width: 600, height: 320)
    var buttonNames: (Int) -> String = { _ in "" }
    private var wrongWay: CGFloat = 0
    private var advanceTask: Task<Void, Never>?

    private let barHeight: CGFloat = 54
    private let bars = 12
    private var center: CGPoint { CGPoint(x: size.width / 2, y: size.height / 2) }
    private var viewport: CGRect { CGRect(x: size.width * 0.32, y: 12, width: size.width * 0.36, height: size.height - 24) }
    private var maxScroll: CGFloat { CGFloat(bars) * barHeight - viewport.height + 10 }
    private let zoomTarget: CGFloat = 2.2
    private let rotateTarget = 90.0
    /// Scroll-Weg der Kappe (Display-Anteile) in Punkte des Übungsfelds
    private let scrollScale: CGFloat = 900

    func select(_ l: SpaceMouseLesson) {
        advanceTask?.cancel()
        lesson = l
        feedback = ""
        scrollOffset = 0
        scale = 1
        angle = 0
        lit = nil
        wrongWay = 0
    }

    func restart() {
        done = []
        select(.scroll)
    }

    private func say(_ text: String, good: Bool = false) {
        feedback = text
        feedbackGood = good
    }

    private func succeed(_ text: String) {
        say(text, good: true)
        withAnimation(.spring(duration: 0.35)) { _ = done.insert(lesson) }
        advanceTask?.cancel()
        let current = lesson
        advanceTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.8))
            guard let self, !Task.isCancelled, self.lesson == current else { return }
            let all = SpaceMouseLesson.allCases
            let start = all.firstIndex(of: current) ?? 0
            if let next = (1...all.count).map({ all[(start + $0) % all.count] }).first(where: { !self.done.contains($0) }) {
                withAnimation(.spring(duration: 0.35)) { self.select(next) }
            } else {
                self.say(String(localized: "Alles geschafft – die SpaceMouse ist startklar."), good: true)
            }
        }
    }

    func handle(_ e: SpaceMouseFeed) {
        switch (lesson, e) {
        case let (.scroll, .gesture(.scroll(_, dy, phase))):
            let next = scrollOffset - dy * scrollScale
            if next < 0 { wrongWay += -next }
            scrollOffset = min(max(next, 0), maxScroll)
            if scrollOffset >= maxScroll - 2 {
                succeed(String(localized: "Angekommen! So scrollst du durch Seiten, Tafelbilder und PDFs."))
            } else if phase == .ended, wrongWay > 30, scrollOffset < 5 {
                say(String(localized: "Andersherum schieben – oder unter „Kappe“ die Richtung umkehren."))
            } else if phase == .began {
                wrongWay = 0
                if !feedbackGood { say("") }
            }

        case let (.zoom, .gesture(.magnify(m, phase))):
            let maxScale = max(zoomTarget + 0.4, (min(size.width, size.height) - 8) / 60)
            scale = min(max(scale * (1 + m), 0.4), maxScale)
            guard phase == .ended else {
                if !feedbackGood { say("") }
                return
            }
            if abs(scale - zoomTarget) < 0.3 {
                withAnimation(.spring(duration: 0.3)) { scale = zoomTarget }
                succeed(String(localized: "Passt! So zoomst du in Karten, Bilder und Miro."))
            } else if scale > zoomTarget {
                say(String(localized: "Etwas zu groß – Kappe kurz hineindrücken."))
            } else {
                say(String(localized: "Noch etwas größer – Kappe nochmal hochziehen."))
            }

        case let (.rotate, .gesture(.rotate(deg, phase))):
            angle -= deg
            guard phase == .ended else {
                if !feedbackGood { say("") }
                return
            }
            let norm = (angle.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
            let off = norm - rotateTarget
            if abs(off) < 14 {
                withAnimation(.spring(duration: 0.3)) { angle = rotateTarget }
                succeed(String(localized: "Gedreht! Funktioniert z. B. in Vorschau und Fotos."))
            } else if off > 0 && off < 180 {
                say(String(localized: "Ein Stück zu weit – dreh etwas zurück."))
            } else {
                say(String(localized: "Noch weiter drehen, bis die rote Spitze im Umriss liegt."))
            }

        case let (_, .button(i)):
            withAnimation(.spring(duration: 0.25)) { lit = i }
            let name = buttonNames(i)
            let n = i + 1
            let free = name == String(localized: "Nichts")
            let plain = free ? String(localized: "Taste \(n) ist frei – belegen kannst du sie unten.")
                             : String(localized: "Taste \(n) macht sonst: \(name).")
            if (lesson == .button1 && i == 0) || (lesson == .button2 && i == 1) {
                succeed(plain)
            } else if lesson == .button1 || lesson == .button2 {
                say(free ? String(localized: "Das war Taste \(n) – sie ist frei, belegen kannst du sie unten.")
                         : String(localized: "Das war Taste \(n) – sie macht sonst: \(name)."))
            } else {
                say(plain, good: true)
            }

        default:
            break
        }
    }

    // MARK: Zeichnen

    func draw(_ ctx: GraphicsContext, size: CGSize) {
        let c = center
        switch lesson {
        case .scroll:
            let v = viewport
            var inner = ctx
            inner.clip(to: Path(v))
            let palette = [Bauhaus.blue, Bauhaus.yellow, Bauhaus.ink, Bauhaus.blue.opacity(0.6), Bauhaus.yellow.opacity(0.6)]
            for i in 0..<bars {
                let y = v.minY + 5 + CGFloat(i) * barHeight - scrollOffset
                let last = i == bars - 1
                let r = CGRect(x: v.minX + 10, y: y, width: v.width - 20, height: barHeight - 10)
                inner.fill(Path(r), with: .color(last ? Bauhaus.red : palette[i % palette.count].opacity(0.85)))
                if last {
                    inner.draw(Text("ZIEL").font(Bauhaus.display(16)).foregroundColor(.white), at: CGPoint(x: r.midX, y: r.midY))
                }
            }
            ctx.stroke(Path(v), with: .color(Bauhaus.ink), lineWidth: 2.5)
            let track = CGRect(x: v.maxX + 10, y: v.minY, width: 6, height: v.height)
            ctx.fill(Path(track), with: .color(Bauhaus.ink.opacity(0.12)))
            let k = maxScroll > 0 ? scrollOffset / maxScroll : 0
            ctx.fill(Path(CGRect(x: track.minX, y: track.minY, width: 6, height: track.height * k)), with: .color(Bauhaus.red))

        case .zoom:
            let target = 60 * zoomTarget
            ctx.stroke(Path(CGRect(x: c.x - target / 2, y: c.y - target / 2, width: target, height: target)),
                       with: .color(Bauhaus.ink), style: StrokeStyle(lineWidth: 2.5, dash: [8, 6]))
            let s = 60 * scale
            let rect = CGRect(x: c.x - s / 2, y: c.y - s / 2, width: s, height: s)
            ctx.fill(Path(rect), with: .color(Bauhaus.red.opacity(0.9)))
            ctx.stroke(Path(rect), with: .color(Bauhaus.ink), lineWidth: 2)

        case .rotate:
            func triangle(_ deg: Double) -> Path {
                var p = Path()
                p.move(to: CGPoint(x: 0, y: -70))
                p.addLine(to: CGPoint(x: 52, y: 45))
                p.addLine(to: CGPoint(x: -52, y: 45))
                p.closeSubpath()
                return p.applying(CGAffineTransform(rotationAngle: deg * .pi / 180).concatenating(CGAffineTransform(translationX: c.x, y: c.y)))
            }
            ctx.stroke(triangle(rotateTarget), with: .color(Bauhaus.ink), style: StrokeStyle(lineWidth: 2.5, dash: [8, 6]))
            ctx.fill(triangle(angle), with: .color(Bauhaus.yellow))
            ctx.stroke(triangle(angle), with: .color(Bauhaus.ink), lineWidth: 2.5)
            let tip = CGPoint(x: 0, y: -50).applying(CGAffineTransform(rotationAngle: angle * .pi / 180))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x + tip.x - 8, y: c.y + tip.y - 8, width: 16, height: 16)), with: .color(Bauhaus.red))

        case .button1, .button2:
            let w = min(size.width * 0.5, size.height * 1.3)
            let d = DemoCanvas(ctx: ctx, size: size)
            d.spaceMouse(at: CGPoint(x: c.x, y: c.y + w * 0.12), width: w, button: lit)
            let target = lesson == .button1 ? 0 : 1
            let tx = c.x + w * (target == 0 ? -0.36 : 0.36)
            d.arrow(from: CGPoint(x: tx, y: c.y - w * 0.34), to: CGPoint(x: tx, y: c.y + w * 0.02),
                    color: Bauhaus.red, alpha: done.contains(lesson) ? 0.25 : 1)
        }
    }
}
