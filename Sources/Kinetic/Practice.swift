import AppKit
import SwiftUI
import KineticCore

// MARK: - Übungstafel für Stift und Hand

/// Drei Felder zum Ausprobieren: nachzeichnen, wegradieren, wegwischen.
/// Die Tafel reagiert so, wie die Enden eingestellt sind.
struct PenPracticeBoard: View {
    @ObservedObject var controller: TouchController
    var height: CGFloat = 280
    var showsHeader = true

    @State private var strokes = PracticeStroke.samples()
    @State private var current: PracticeStroke?
    @State private var tool: BoardTool?
    @State private var lastPoint: CGPoint?
    @State private var eraserAt: CGPoint?
    @State private var trail: [CGPoint] = []
    @State private var lastUsed: String?
    @State private var praised = false
    /// Felder, deren Vorlage schon ganz weggeräumt ist
    @State private var cleared: Set<Int> = []

    enum BoardTool: Equatable {
        case write, operate, erasePen, erasePalm

        var radius: CGFloat { self == .erasePalm ? 42 : 14 }
        var label: String {
            switch self {
            case .write: "schreibt"
            case .operate: "bedient – zeichnet nicht"
            case .erasePen: "radiert"
            case .erasePalm: "wischt weg"
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                if showsHeader {
                    VStack(alignment: .leading, spacing: 4) {
                        Rubric("Ausprobieren", color: Bauhaus.blue)
                        Text("Übungstafel").font(Bauhaus.display(22)).foregroundStyle(Bauhaus.ink)
                    }
                }
                Spacer()
                Button("Neu befüllen") {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        strokes = PracticeStroke.samples()
                        lastUsed = nil
                        praised = false
                        cleared = []
                    }
                }
                .bauhausSecondaryButton()
            }

            GeometryReader { geo in
                let size = geo.size
                Canvas { ctx, size in draw(ctx, size: size) }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0, coordinateSpace: .local)
                            .onChanged { changed($0.location, size: size) }
                            .onEnded { _ in ended() }
                    )
            }
            .frame(height: height)
            .background(Bauhaus.paper)
            .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 2))
            .overlay(alignment: .top) { zoneLabels.padding(.top, 10) }

            Text(lastUsed ?? "Probiere jedes Feld mit dem passenden Ende aus – oder stelle oben um und probiere erneut.")
                .font(Bauhaus.heading(13))
                .foregroundStyle(lastUsed == nil ? Bauhaus.ink.opacity(0.55) : praised ? Bauhaus.blue : Bauhaus.red)
                .fixedSize(horizontal: false, vertical: true)
                .animation(.easeInOut(duration: 0.2), value: lastUsed)
        }
    }

    private var zoneLabels: some View {
        HStack(spacing: 0) {
            zoneLabel(1, "Feines Ende", "nachzeichnen", Bauhaus.ink)
            zoneLabel(2, "Breites Ende", "wegradieren", Bauhaus.yellow)
            zoneLabel(3, "Flache Hand", "wegwischen", Bauhaus.blue)
        }
        .allowsHitTesting(false)
    }

    private func zoneLabel(_ n: Int, _ title: String, _ task: String, _ color: Color) -> some View {
        HStack(spacing: 8) {
            Text("\(n)")
                .font(Bauhaus.display(13))
                .foregroundStyle(color == Bauhaus.yellow ? Bauhaus.ink : .white)
                .frame(width: 22, height: 22)
                .background(Circle().fill(color))
                .overlay(Circle().stroke(Bauhaus.ink, lineWidth: 1.5))
            VStack(alignment: .leading, spacing: 0) {
                Text(title.uppercased()).font(Bauhaus.display(11)).tracking(1).foregroundStyle(Bauhaus.ink)
                Text(task).font(.system(size: 11)).foregroundStyle(Bauhaus.ink.opacity(0.6))
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Zeichnen

    private func draw(_ ctx: GraphicsContext, size: CGSize) {
        // Feldtrenner
        for f in [1.0 / 3, 2.0 / 3] {
            var p = Path()
            p.move(to: CGPoint(x: size.width * f, y: 12))
            p.addLine(to: CGPoint(x: size.width * f, y: size.height - 12))
            ctx.stroke(p, with: .color(Bauhaus.ink.opacity(0.18)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 6]))
        }
        for s in strokes + (current.map { [$0] } ?? []) {
            ctx.stroke(s.path(in: size), with: .color(s.color),
                       style: StrokeStyle(lineWidth: s.width, lineCap: .round, lineJoin: .round,
                                          dash: s.dashed ? [0.1, 9] : []))
        }
        if trail.count > 1 {
            var p = Path()
            p.addLines(trail)
            ctx.stroke(p, with: .color(Bauhaus.blue.opacity(0.35)), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [6, 6]))
        }
        if let e = eraserAt, let tool, tool == .erasePen || tool == .erasePalm {
            let r = tool.radius
            let rect = CGRect(x: e.x - r, y: e.y - r, width: r * 2, height: r * 2)
            ctx.fill(Path(ellipseIn: rect), with: .color((tool == .erasePalm ? Bauhaus.yellow : Bauhaus.red).opacity(0.25)))
            ctx.stroke(Path(ellipseIn: rect), with: .color(Bauhaus.ink.opacity(0.6)), lineWidth: 1.5)
        }
    }

    // MARK: Eingabe

    private func changed(_ location: CGPoint, size: CGSize) {
        let p = CGPoint(x: min(max(location.x, 0), size.width), y: min(max(location.y, 0), size.height))
        // Werkzeug zu Strichbeginn bestimmen; ein später gemeldetes Radieren gewinnt.
        let now = currentTool()
        if tool == nil || (now == .erasePen || now == .erasePalm) && tool != now {
            if tool == .write, let c = current, c.points.count > 1 { strokes.append(c) }
            current = nil
            tool = now
        }
        guard let tool else { return }
        switch tool {
        case .write:
            if current == nil {
                current = PracticeStroke(points: [], color: Bauhaus.ink, width: 4)
            }
            let n = CGPoint(x: p.x / size.width, y: p.y / size.height)
            current?.points.append(n)
        case .operate:
            trail.append(p)
        case .erasePen, .erasePalm:
            eraserAt = p
            erase(from: lastPoint ?? p, to: p, radius: tool.radius, size: size)
        }
        lastPoint = p
    }

    private func ended() {
        if let c = current, c.points.count > 1 { strokes.append(c) }
        if let tool {
            lastUsed = "Dein letzter Strich: \(contactName) \(tool.label)."
            praised = false
            checkCleared(by: tool)
        }
        current = nil
        tool = nil
        lastPoint = nil
        eraserAt = nil
        withAnimation(.easeOut(duration: 0.4)) { trail = [] }
    }

    /// Ist ein Feld leer geräumt: loben. Mit dem „anderen“ Werkzeug geschafft, kommt die Vorlage
    /// wieder, damit man es auch mit dem eigentlich gemeinten probieren kann.
    private func checkCleared(by tool: BoardTool) {
        guard tool == .erasePen || tool == .erasePalm else { return }
        for zone in [2, 3] where !cleared.contains(zone) {
            let left = strokes.filter { $0.zone == zone }.reduce(0) { $0 + $1.points.count }
            guard Double(left) < Double(PracticeStroke.sampleCount(zone: zone)) * 0.08 else { continue }
            cleared.insert(zone)
            praised = true
            let intended: BoardTool = zone == 2 ? .erasePen : .erasePalm
            if tool == intended {
                lastUsed = zone == 2
                    ? "Sauber wegradiert – genau dafür ist das breite Ende da."
                    : "Weggewischt wie mit einem Schwamm – perfekt."
            } else {
                lastUsed = zone == 2
                    ? "Klappt auch mit der Hand – super! Der Kritzel kommt wieder: Probier jetzt das breite Ende des Stifts."
                    : "Gut radiert! Die Linien kommen wieder: Wisch sie jetzt mit der flachen Hand weg."
                restore(zone: zone)
            }
        }
    }

    private func restore(zone: Int) {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.4))
            withAnimation(.easeInOut(duration: 0.4)) {
                strokes.removeAll { $0.zone == zone }
                strokes.append(contentsOf: PracticeStroke.samples().filter { $0.zone == zone })
                cleared.remove(zone)
            }
        }
    }

    private var recentContact: ContactKind? {
        Date().timeIntervalSince(controller.lastContactTime) < 1.5 ? controller.lastContact : nil
    }

    private var contactName: String {
        switch recentContact {
        case .thinPen: "Das feine Ende"
        case .thickPen: "Das breite Ende"
        case .finger: "Der Finger"
        case .palm: "Die Hand"
        case nil: "Die Maus"
        }
    }

    private func currentTool() -> BoardTool {
        switch controller.strokeTool {
        case .erasePalm: return .erasePalm
        case .erasePen: return .erasePen
        case .write: break
        }
        func map(_ f: PenFunction) -> BoardTool {
            switch f {
            case .write: .write
            case .erase: .erasePen
            case .operate: .operate
            }
        }
        switch recentContact {
        case .thinPen: return map(controller.thinPenFunction)
        case .thickPen: return map(controller.thickPenFunction)
        case .finger: return .operate
        case .palm: return controller.palmErases ? .erasePalm : .operate
        case nil: return .write
        }
    }

    /// Löscht alles, was dem Weg des Radierers näher als `radius` kommt, und teilt Striche dabei auf.
    private func erase(from a: CGPoint, to b: CGPoint, radius: CGFloat, size: CGSize) {
        var result: [PracticeStroke] = []
        for s in strokes {
            guard s.erasable else { result.append(s); continue }
            var run: [CGPoint] = []
            var touched = false
            for n in s.points {
                let pt = CGPoint(x: n.x * size.width, y: n.y * size.height)
                if distance(pt, segment: a, b) < radius + s.width / 2 {
                    touched = true
                    if run.count > 1 { result.append(s.with(points: run)) }
                    run = []
                } else {
                    run.append(n)
                }
            }
            if !touched { result.append(s) }
            else if run.count > 1 { result.append(s.with(points: run)) }
        }
        strokes = result
    }

    private func distance(_ p: CGPoint, segment a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = b.x - a.x, dy = b.y - a.y
        let len2 = dx * dx + dy * dy
        let t = len2 == 0 ? 0 : max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2))
        return hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy))
    }
}

struct PracticeStroke {
    var points: [CGPoint]   // normiert 0…1
    var color: Color
    var width: CGFloat
    var dashed = false
    var erasable = true
    /// Übungsfeld der Vorlage (1 nachzeichnen, 2 radieren, 3 wischen), nil für eigene Striche
    var zone: Int?

    static func sampleCount(zone: Int) -> Int {
        samples().filter { $0.zone == zone }.reduce(0) { $0 + $1.points.count }
    }

    func with(points: [CGPoint]) -> PracticeStroke {
        var s = self
        s.points = points
        return s
    }

    func path(in size: CGSize) -> Path {
        var p = Path()
        p.addLines(points.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) })
        return p
    }

    static func samples() -> [PracticeStroke] {
        func curve(_ x0: Double, _ x1: Double, step: Double = 0.003, _ y: (Double) -> Double) -> [CGPoint] {
            stride(from: 0.0, through: 1.0, by: step / (x1 - x0)).map { t in
                CGPoint(x: x0 + (x1 - x0) * t, y: y(t))
            }
        }
        let guide = curve(0.05, 0.28) { 0.6 + 0.16 * sin($0 * .pi * 3) }
        let scribble = curve(0.38, 0.62, step: 0.0015) { 0.6 + 0.17 * sin($0 * .pi * 14) + 0.04 * sin($0 * .pi * 3) }
        let colors = [Bauhaus.blue, Bauhaus.red, Bauhaus.ink]
        let waves = [0.42, 0.62, 0.82].enumerated().map { i, y in
            PracticeStroke(points: curve(0.71, 0.95) { y + 0.05 * sin($0 * .pi * 4 + Double(i)) },
                           color: colors[i], width: 6, zone: 3)
        }
        return [PracticeStroke(points: guide, color: Bauhaus.ink.opacity(0.4), width: 5, dashed: true, erasable: false, zone: 1),
                PracticeStroke(points: scribble, color: Bauhaus.red, width: 5, zone: 2)] + waves
    }
}

// MARK: - Gesten-Übungsfeld

/// Kleine Aufgaben, die nur mit der richtigen Geste gelingen. Die Fläche empfängt dieselben
/// Ereignisse wie jede andere App – was hier klappt, klappt auch in Miro oder Vorschau.
struct GesturePractice: View {
    var listWidth: CGFloat = 230
    var stageHeight: CGFloat = 340
    var showsHeader = true
    /// Ohne Erklärzeile in der Aufgabenliste – die Bühne erklärt ja auch
    var compactList = false
    @StateObject private var model = GesturePracticeModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                if showsHeader {
                    VStack(alignment: .leading, spacing: 4) {
                        Rubric("Ausprobieren", color: Bauhaus.blue)
                        Text("Übungsfeld").font(Bauhaus.display(22)).foregroundStyle(Bauhaus.ink)
                    }
                }
                Spacer()
                Text("\(model.done.count) von \(GestureLesson.allCases.count) geschafft")
                    .font(Bauhaus.heading(13)).foregroundStyle(Bauhaus.ink.opacity(0.7))
                Button("Von vorn") { withAnimation { model.restart() } }
                    .bauhausSecondaryButton()
            }

            HStack(alignment: .top, spacing: 16) {
                VStack(spacing: 6) {
                    ForEach(GestureLesson.allCases) { lesson in
                        lessonRow(lesson)
                    }
                }
                .frame(width: listWidth)

                stage
            }
        }
    }

    private func lessonRow(_ lesson: GestureLesson) -> some View {
        let done = model.done.contains(lesson)
        let selected = model.lesson == lesson
        return Button {
            withAnimation(.spring(duration: 0.3)) { model.select(lesson) }
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    Rectangle().fill(done ? lesson.color : Color.clear)
                    Rectangle().stroke(Bauhaus.ink, lineWidth: 2)
                    if done {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(lesson.color == Bauhaus.yellow ? Bauhaus.ink : .white)
                    }
                }
                .frame(width: 20, height: 20)
                VStack(alignment: .leading, spacing: 1) {
                    Text(lesson.title.uppercased()).font(Bauhaus.display(12)).tracking(1).foregroundStyle(Bauhaus.ink)
                    if !compactList {
                        Text(lesson.how).font(.system(size: 11)).foregroundStyle(Bauhaus.ink.opacity(0.6))
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 10).fill(selected ? Color.white.opacity(0.75) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var stage: some View {
        ZStack(alignment: .topLeading) {
            GeometryReader { geo in
                Canvas { ctx, size in model.draw(ctx, size: size) }
                    .onAppear { model.size = geo.size }
                    .onChange(of: geo.size) { _, s in model.size = s }
            }
            GeometryReader { geo in
                GestureCatcher(layoutSize: geo.size) { model.handle($0) }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(model.lesson.task).font(Bauhaus.display(17)).foregroundStyle(Bauhaus.ink)
                Text(model.lesson.detail).font(.system(size: 12)).foregroundStyle(Bauhaus.ink.opacity(0.65))
            }
            .padding(14)
            .allowsHitTesting(false)

            if let demo = model.lesson.demo {
                TimelineView(.animation) { tl in
                    Canvas { ctx, size in
                        let t = (tl.date.timeIntervalSinceReferenceDate / demo.period).truncatingRemainder(dividingBy: 1)
                        demo.draw(DemoCanvas(ctx: ctx, size: size), t)
                    }
                }
                .frame(width: 120, height: 84)
                .background(Bauhaus.paper)
                .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 1.5))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(12)
                .allowsHitTesting(false)
            }

            Text(model.feedback)
                .font(Bauhaus.heading(14))
                .foregroundStyle(model.feedbackGood ? Bauhaus.blue : Bauhaus.red)
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .allowsHitTesting(false)
                .animation(.easeInOut(duration: 0.2), value: model.feedback)
        }
        .frame(height: stageHeight)
        .background(Bauhaus.paper)
        .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 2))
        .clipped()
    }
}

enum GestureLesson: String, CaseIterable, Identifiable {
    case tap, doubleTap, drag, rightClick, scroll, zoom, rotate

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tap: "Tippen"
        case .doubleTap: "Doppeltippen"
        case .drag: "Ziehen"
        case .rightClick: "Rechtsklick"
        case .scroll: "Scrollen"
        case .zoom: "Zoomen"
        case .rotate: "Drehen"
        }
    }

    var how: String {
        switch self {
        case .tap: "ein Finger, kurz"
        case .doubleTap: "ein Finger, zweimal schnell"
        case .drag: "ein Finger, aufsetzen und schieben"
        case .rightClick: "zwei Finger tippen oder halten"
        case .scroll: "zwei Finger schieben"
        case .zoom: "zwei Finger auseinander"
        case .rotate: "zwei Finger drehen"
        }
    }

    var task: String {
        switch self {
        case .tap: "Tippe den roten Kreis an."
        case .doubleTap: "Öffne das gelbe Quadrat mit einem Doppeltipp."
        case .drag: "Zieh den blauen Kreis in den Ring."
        case .rightClick: "Öffne das Kontextmenü der Karte."
        case .scroll: "Scrolle bis zum roten Ziel."
        case .zoom: "Zieh das Quadrat auf Rahmengröße."
        case .rotate: "Dreh das Dreieck in den Umriss."
        }
    }

    var detail: String {
        switch self {
        case .tap: "Kurz aufsetzen und gleich wieder abheben – wie ein Mausklick."
        case .doubleTap: "Zweimal schnell an derselben Stelle."
        case .drag: "Finger auf den Kreis, ohne abzusetzen hinüberschieben."
        case .rightClick: "Zwei Finger gleichzeitig kurz tippen – oder einen Finger ½ Sekunde halten."
        case .scroll: "Zwei Finger nach oben schieben. Loslassen mit Schwung scrollt weiter."
        case .zoom: "Zwei Finger aufsetzen und auseinanderziehen, zusammen verkleinert."
        case .rotate: "Zwei Finger aufsetzen und wie einen Drehknopf im Uhrzeigersinn drehen."
        }
    }

    var color: Color {
        switch self {
        case .tap, .doubleTap, .drag: Bauhaus.red
        case .rightClick, .scroll, .zoom, .rotate: Bauhaus.blue
        }
    }

    var demo: GestureDemo? {
        switch self {
        case .tap: .tap
        case .doubleTap: .doubleTap
        case .drag: .drag
        case .rightClick: .twoFingerTap
        case .scroll: .scroll
        case .zoom: .zoom
        case .rotate: .rotate
        }
    }
}

/// Ereignis, wie es die Übungsfläche von macOS bekommt.
enum CaughtEvent {
    case down(CGPoint, clicks: Int)
    case drag(CGPoint)
    case up(CGPoint)
    case right(CGPoint)
    case scroll(dx: CGFloat, dy: CGFloat)
    case magnify(CGFloat)
    case rotate(CGFloat)
}

final class GesturePracticeModel: ObservableObject {
    @Published var lesson: GestureLesson = .tap
    @Published var done: Set<GestureLesson> = []
    @Published var feedback = ""
    @Published var feedbackGood = false

    @Published private var pulse = 0.0
    @Published private var dragPos: CGPoint?
    @Published private var grabbed = false
    @Published private var menuAt: CGPoint?
    @Published private var scrollOffset: CGFloat = 0
    @Published private var scale: CGFloat = 1
    @Published private var angle: Double = 0
    private var grabOffset = CGSize.zero
    private var advanceTask: Task<Void, Never>?
    var size = CGSize(width: 600, height: 340)

    private var center: CGPoint { CGPoint(x: size.width / 2, y: size.height / 2 + 14) }
    private var dragStart: CGPoint { CGPoint(x: size.width * 0.25, y: center.y) }
    private var dragTarget: CGPoint { CGPoint(x: size.width * 0.72, y: center.y) }
    private let barHeight: CGFloat = 54
    private let bars = 12
    private var viewport: CGRect { CGRect(x: size.width * 0.32, y: 80, width: size.width * 0.36, height: size.height - 100) }
    private var maxScroll: CGFloat { CGFloat(bars) * barHeight - viewport.height + 10 }
    private let zoomTarget: CGFloat = 2.5
    private let rotateTarget = 90.0

    func select(_ l: GestureLesson) {
        advanceTask?.cancel()
        lesson = l
        resetScene()
    }

    func restart() {
        done = []
        select(.tap)
    }

    private func resetScene() {
        feedback = ""
        dragPos = nil
        grabbed = false
        menuAt = nil
        scrollOffset = 0
        scale = 1
        angle = 0
        pulse = 0
    }

    private func say(_ text: String, good: Bool = false) {
        feedback = text
        feedbackGood = good
    }

    private func succeed(_ text: String) {
        guard !done.contains(lesson) || feedback != text else { return }
        say(text, good: true)
        withAnimation(.spring(duration: 0.35)) { done.insert(lesson); pulse = 1 }
        advanceTask?.cancel()
        let current = lesson
        advanceTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.6))
            guard let self, !Task.isCancelled, self.lesson == current else { return }
            let all = GestureLesson.allCases
            let start = all.firstIndex(of: current) ?? 0
            let next = (1...all.count).map { all[(start + $0) % all.count] }.first { !self.done.contains($0) }
            if let next {
                withAnimation(.spring(duration: 0.35)) { self.select(next) }
            } else {
                self.say("Alles geschafft – du kennst jetzt jede Geste.", good: true)
            }
        }
    }

    // MARK: Ereignisse

    func handle(_ e: CaughtEvent) {
        switch (lesson, e) {
        case let (.tap, .down(p, clicks)):
            if hypot(p.x - center.x, p.y - center.y) < 54 { succeed("Klick! Genau so tippst du Schaltflächen an.") }
            else if clicks == 1 { say("Knapp daneben – mitten in den Kreis.") }

        case let (.doubleTap, .down(p, clicks)):
            let inside = abs(p.x - center.x) < 55 && abs(p.y - center.y) < 55
            if inside && clicks >= 2 { succeed("Geöffnet! So öffnest du Dateien und Ordner.") }
            else if inside { say("Einmal getippt – jetzt schneller zweimal.") }
            else { say("Auf das Quadrat tippen.") }

        case let (.drag, .down(p, _)):
            let pos = dragPos ?? dragStart
            if hypot(p.x - pos.x, p.y - pos.y) < 40 {
                grabbed = true
                grabOffset = CGSize(width: pos.x - p.x, height: pos.y - p.y)
                say("Gegriffen – jetzt schieben, ohne abzusetzen.", good: true)
            } else { say("Setz den Finger auf den blauen Kreis.") }
        case let (.drag, .drag(p)):
            guard grabbed else { return }
            dragPos = CGPoint(x: p.x + grabOffset.width, y: p.y + grabOffset.height)
        case (.drag, .up):
            guard grabbed else { return }
            grabbed = false
            let pos = dragPos ?? dragStart
            if hypot(pos.x - dragTarget.x, pos.y - dragTarget.y) < 34 {
                withAnimation(.spring(duration: 0.3)) { dragPos = dragTarget }
                succeed("Abgelegt! So verschiebst du Fenster, Karten und Dateien.")
            } else { say("Losgelassen – noch nicht im Ring. Nochmal greifen.") }

        case let (.rightClick, .right(p)):
            withAnimation(.spring(duration: 0.25)) { menuAt = p }
            succeed("Menü offen! Rechtsklick ohne Maus.")
        case (.rightClick, .down):
            if menuAt == nil { say("Das war ein normaler Tipp. Zwei Finger gleichzeitig – oder einen halten.") }
            else { withAnimation { menuAt = nil } }

        case let (.scroll, .scroll(_, dy)):
            scrollOffset = min(max(scrollOffset - dy, 0), maxScroll)
            if scrollOffset >= maxScroll - 2 { succeed("Angekommen! Mit Schwung geht es noch schneller.") }
        case (.scroll, .down):
            say("Mit zwei Fingern schieben, nicht mit einem.")

        case let (.zoom, .magnify(m)):
            scale = min(max(scale * (1 + m), 0.4), 4)
            if abs(scale - zoomTarget) < 0.18 {
                withAnimation(.spring(duration: 0.3)) { scale = zoomTarget }
                succeed("Passt! So zoomst du in Karten, Bilder und Miro.")
            } else if scale > zoomTarget { say("Zu groß – Finger etwas zusammen.") }
        case (.zoom, .down):
            say("Zwei Finger gleichzeitig aufsetzen.")

        case let (.rotate, .rotate(r)):
            angle -= Double(r)
            let norm = (angle.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
            if abs(norm - rotateTarget) < 9 {
                withAnimation(.spring(duration: 0.3)) { angle = rotateTarget }
                succeed("Gedreht! Funktioniert z. B. in Vorschau und Fotos.")
            }
        case (.rotate, .down):
            say("Zwei Finger aufsetzen und drehen.")

        default:
            break
        }
    }

    // MARK: Zeichnen

    func draw(_ ctx: GraphicsContext, size: CGSize) {
        let c = center
        let isDone = done.contains(lesson)
        switch lesson {
        case .tap:
            let r = 44.0 * (1 + 0.15 * pulse)
            if isDone {
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r - 14, y: c.y - r - 14, width: (r + 14) * 2, height: (r + 14) * 2)),
                           with: .color(Bauhaus.red.opacity(0.35)), lineWidth: 4)
            }
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(Bauhaus.red))
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(Bauhaus.ink), lineWidth: 2.5)

        case .doubleTap:
            let rect = CGRect(x: c.x - 45, y: c.y - 45, width: 90, height: 90)
            if isDone {
                // aufgeklappt: Rahmen mit Inhalt
                ctx.stroke(Path(rect.insetBy(dx: -20, dy: -20)), with: .color(Bauhaus.ink), lineWidth: 2.5)
                ctx.fill(Path(rect.insetBy(dx: -20, dy: -20).divided(atDistance: 22, from: .minYEdge).slice), with: .color(Bauhaus.yellow))
                for i in 0..<3 {
                    ctx.fill(Path(CGRect(x: rect.minX - 6, y: rect.minY + 16 + CGFloat(i) * 22, width: 80 - CGFloat(i) * 18, height: 8)),
                             with: .color(Bauhaus.ink.opacity(0.7)))
                }
            } else {
                ctx.fill(Path(rect), with: .color(Bauhaus.yellow))
                ctx.stroke(Path(rect), with: .color(Bauhaus.ink), lineWidth: 2.5)
            }

        case .drag:
            let t = dragTarget
            ctx.stroke(Path(ellipseIn: CGRect(x: t.x - 38, y: t.y - 38, width: 76, height: 76)),
                       with: .color(Bauhaus.ink), style: StrokeStyle(lineWidth: 2.5, dash: [6, 6]))
            var arrow = Path()
            arrow.move(to: CGPoint(x: dragStart.x + 50, y: c.y))
            arrow.addLine(to: CGPoint(x: t.x - 52, y: c.y))
            ctx.stroke(arrow, with: .color(Bauhaus.ink.opacity(0.2)), style: StrokeStyle(lineWidth: 2, dash: [2, 8]))
            let p = dragPos ?? dragStart
            let r = grabbed ? 34.0 : 30.0
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(Bauhaus.blue))
            ctx.stroke(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(Bauhaus.ink), lineWidth: 2.5)

        case .rightClick:
            let card = CGRect(x: c.x - 110, y: c.y - 60, width: 220, height: 120)
            ctx.fill(Path(card), with: .color(.white))
            ctx.stroke(Path(card), with: .color(Bauhaus.ink), lineWidth: 2.5)
            ctx.fill(Path(CGRect(x: card.minX, y: card.minY, width: 12, height: card.height)), with: .color(Bauhaus.blue))
            for i in 0..<3 {
                ctx.fill(Path(CGRect(x: card.minX + 28, y: card.minY + 26 + CGFloat(i) * 26, width: 150 - CGFloat(i) * 40, height: 9)),
                         with: .color(Bauhaus.ink.opacity(0.25)))
            }
            if let m = menuAt {
                let menu = CGRect(x: min(m.x, size.width - 170), y: min(m.y, size.height - 128), width: 160, height: 118)
                ctx.fill(Path(roundedRect: menu, cornerRadius: 10), with: .color(.white))
                ctx.stroke(Path(roundedRect: menu, cornerRadius: 10), with: .color(Bauhaus.ink), lineWidth: 2)
                for (i, w) in [96.0, 120, 80, 104].enumerated() {
                    let y = menu.minY + 16 + CGFloat(i) * 25
                    if i == 0 {
                        ctx.fill(Path(CGRect(x: menu.minX + 6, y: y - 6, width: menu.width - 12, height: 21)), with: .color(Bauhaus.blue))
                    }
                    ctx.fill(Path(CGRect(x: menu.minX + 16, y: y, width: w, height: 8)),
                             with: .color(i == 0 ? .white : Bauhaus.ink.opacity(0.55)))
                }
            }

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
            // Fortschrittsbalken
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
            ctx.fill(Path(rect), with: .color(Bauhaus.blue.opacity(0.9)))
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
        }
    }
}

/// Fängt Maus-, Scroll-, Zoom- und Drehereignisse für das Übungsfeld ab.
struct GestureCatcher: NSViewRepresentable {
    /// Größe im SwiftUI-Layout – wird die Seite verkleinert dargestellt, rechnet die Ansicht darauf um
    var layoutSize: CGSize = .zero
    let onEvent: (CaughtEvent) -> Void

    func makeNSView(context: Context) -> CatcherView {
        let v = CatcherView()
        v.onEvent = onEvent
        v.layoutSize = layoutSize
        return v
    }

    func updateNSView(_ v: CatcherView, context: Context) {
        v.onEvent = onEvent
        v.layoutSize = layoutSize
    }

    final class CatcherView: NSView {
        var onEvent: ((CaughtEvent) -> Void)?
        var layoutSize: CGSize = .zero

        override var isFlipped: Bool { true }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        private func point(_ e: NSEvent) -> CGPoint {
            let p = convert(e.locationInWindow, from: nil)
            guard layoutSize.width > 0, layoutSize.height > 0, bounds.width > 0, bounds.height > 0 else { return p }
            return CGPoint(x: p.x * layoutSize.width / bounds.width, y: p.y * layoutSize.height / bounds.height)
        }

        override func mouseDown(with e: NSEvent) { onEvent?(.down(point(e), clicks: e.clickCount)) }
        override func mouseDragged(with e: NSEvent) { onEvent?(.drag(point(e))) }
        override func mouseUp(with e: NSEvent) { onEvent?(.up(point(e))) }
        override func rightMouseDown(with e: NSEvent) { onEvent?(.right(point(e))) }
        override func scrollWheel(with e: NSEvent) {
            let k: CGFloat = e.hasPreciseScrollingDeltas ? 1 : 10
            onEvent?(.scroll(dx: e.scrollingDeltaX * k, dy: e.scrollingDeltaY * k))
        }
        override func magnify(with e: NSEvent) { onEvent?(.magnify(e.magnification)) }
        override func rotate(with e: NSEvent) { onEvent?(.rotate(CGFloat(e.rotation))) }
    }
}

// MARK: - Ausprobieren im Onboarding

/// Nach der Kalibrierung: Stift-Tafel oder Gesten-Übungsfeld zum Ausprobieren.
struct PracticeSwitcher: View {
    @ObservedObject var controller: TouchController
    var showsHeader = true
    @State private var kind = Kind.pen

    enum Kind: String, CaseIterable {
        case pen = "Stift & Hand"
        case gestures = "Gesten"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                if showsHeader {
                    VStack(alignment: .leading, spacing: 4) {
                        Rubric("Ausprobieren", color: Bauhaus.blue)
                        Text("Trifft alles?").font(Bauhaus.display(22)).foregroundStyle(Bauhaus.ink)
                    }
                }
                Spacer()
                Picker("Übung", selection: $kind) {
                    ForEach(Kind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 240)
            }
            switch kind {
            case .pen: PenPracticeBoard(controller: controller, height: 200, showsHeader: false)
            case .gestures: GesturePractice(listWidth: 170, stageHeight: 250, showsHeader: false, compactList: true)
            }
        }
    }
}
