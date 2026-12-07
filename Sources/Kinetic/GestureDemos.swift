import SwiftUI

// Animierte Erklärungen aller Gesten im Bauhaus-Stil.
// Finger = blauer Kreis, Stift = schwarzer Balken mit Spitze (breites Ende gelb), Hand = gelbe Halbscheibe.

// MARK: - Zeitfunktionen

private func clamp01(_ v: Double) -> Double { min(1, max(0, v)) }
/// 0…1 zwischen den Zeitpunkten a und b
private func seg(_ t: Double, _ a: Double, _ b: Double) -> Double { clamp01((t - a) / (b - a)) }
private func smooth(_ x: Double) -> Double { x * x * (3 - 2 * x) }
private func lerp(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }
/// Ein- und Ausblenden am Anfang und Ende jeder Schleife
private func envelope(_ t: Double) -> Double { seg(t, 0, 0.08) * (1 - seg(t, 0.88, 0.98)) }

// MARK: - Zeichenhilfe

struct DemoCanvas {
    var ctx: GraphicsContext
    let size: CGSize

    var u: CGFloat { min(size.width, size.height) }
    func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * size.width, y: y * size.height) }

    func circle(_ c: CGPoint, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
    }

    func finger(_ c: CGPoint, pressed: Bool, alpha: Double = 1) {
        let r = u * 0.07
        if pressed {
            ctx.fill(circle(c, r), with: .color(Bauhaus.blue.opacity(alpha)))
            ctx.stroke(circle(c, r), with: .color(Bauhaus.ink.opacity(alpha)), lineWidth: 2)
        } else {
            ctx.stroke(circle(c, r), with: .color(Bauhaus.blue.opacity(alpha)),
                       style: StrokeStyle(lineWidth: 2.5, dash: [4, 3]))
        }
    }

    func ripple(_ c: CGPoint, _ k: Double) {
        guard k > 0, k < 1 else { return }
        ctx.stroke(circle(c, u * 0.07 * (1 + 2.2 * k)), with: .color(Bauhaus.ink.opacity((1 - k) * 0.8)), lineWidth: 2)
    }

    /// Kontextmenü: weißer Kasten mit drei Balken, der erste rot.
    func menu(at origin: CGPoint, appear k: Double) {
        guard k > 0 else { return }
        let w = u * 0.55
        let h = u * 0.42
        var c = ctx
        c.opacity = k
        let rect = CGRect(x: origin.x, y: origin.y, width: w, height: h * k)
        c.fill(Path(rect), with: .color(Bauhaus.surface))
        c.stroke(Path(rect), with: .color(Bauhaus.ink), lineWidth: 2)
        for i in 0..<3 {
            let y = origin.y + h * (0.2 + 0.28 * Double(i))
            guard y < rect.maxY - 4 else { continue }
            let bar = CGRect(x: origin.x + w * 0.12, y: y, width: w * (i == 0 ? 0.76 : 0.6 - 0.1 * Double(i)), height: h * 0.12)
            c.fill(Path(bar), with: .color(i == 0 ? Bauhaus.red : Bauhaus.ink))
        }
    }

    /// Stift: von der aufliegenden Spitze aus nach `angle` ausgerichtet.
    func pen(tip: CGPoint, angle: Double, thickDown: Bool, alpha: Double = 1) {
        var c = ctx
        c.opacity = alpha
        c.translateBy(x: tip.x, y: tip.y)
        c.rotate(by: .radians(angle))
        let L = u * 0.62
        let h = u * 0.075
        let tipLen = u * 0.1
        func cone(from x0: CGFloat, to x1: CGFloat) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: x0, y: 0))
            p.addLine(to: CGPoint(x: x1, y: -h / 2))
            p.addLine(to: CGPoint(x: x1, y: h / 2))
            p.closeSubpath()
            return p
        }
        if thickDown {
            c.fill(Path(CGRect(x: 0, y: -h * 0.62, width: tipLen * 0.8, height: h * 1.24)), with: .color(Bauhaus.yellow))
            c.stroke(Path(CGRect(x: 0, y: -h * 0.62, width: tipLen * 0.8, height: h * 1.24)), with: .color(Bauhaus.ink), lineWidth: 2)
            c.fill(Path(CGRect(x: tipLen * 0.8, y: -h / 2, width: L - tipLen * 1.8, height: h)), with: .color(Bauhaus.ink))
            c.fill(cone(from: L, to: L - tipLen), with: .color(Bauhaus.ink))
        } else {
            c.fill(cone(from: 0, to: tipLen), with: .color(Bauhaus.ink))
            c.fill(Path(CGRect(x: tipLen, y: -h / 2, width: L - tipLen * 1.8, height: h)), with: .color(Bauhaus.ink))
            let cap = CGRect(x: L - tipLen * 0.8, y: -h * 0.62, width: tipLen * 0.8, height: h * 1.24)
            c.fill(Path(cap), with: .color(Bauhaus.yellow))
            c.stroke(Path(cap), with: .color(Bauhaus.ink), lineWidth: 2)
        }
    }

    /// Flache Hand als gelbe Halbscheibe mit schwarzem Rand.
    func palm(_ c: CGPoint, alpha: Double = 1) {
        let r = u * 0.17
        var p = Path()
        p.addArc(center: c, radius: r, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        p.closeSubpath()
        var g = ctx
        g.opacity = alpha
        g.fill(p, with: .color(Bauhaus.yellow))
        g.stroke(p, with: .color(Bauhaus.ink), lineWidth: 2)
    }

    /// Kleine Komposition: gelber Kreis, rotes Quadrat, blaues Dreieck.
    func composition(center: CGPoint, size s: CGFloat, angle: Double = 0) {
        var c = ctx
        c.translateBy(x: center.x, y: center.y)
        c.rotate(by: .radians(angle))
        c.fill(Path(ellipseIn: CGRect(x: -s * 0.5, y: -s * 0.5, width: s * 0.62, height: s * 0.62)), with: .color(Bauhaus.yellow))
        c.fill(Path(CGRect(x: -s * 0.05, y: -s * 0.12, width: s * 0.55, height: s * 0.55)), with: .color(Bauhaus.red))
        var tri = Path()
        tri.move(to: CGPoint(x: -s * 0.5, y: s * 0.48))
        tri.addLine(to: CGPoint(x: -s * 0.2, y: -s * 0.05))
        tri.addLine(to: CGPoint(x: s * 0.1, y: s * 0.48))
        tri.closeSubpath()
        c.fill(tri, with: .color(Bauhaus.blue))
        c.stroke(Path(CGRect(x: -s * 0.5, y: -s * 0.5, width: s, height: s)), with: .color(Bauhaus.ink), lineWidth: 2)
    }

    /// Handschrift-Linie (normiert 0…1) als Punktfolge.
    func scribble(from k0: Double = 0, to k1: Double, y0: Double = 0.55, amplitude: Double = 0.16) -> Path {
        var path = Path()
        let steps = 80
        var first = true
        for i in 0...steps {
            let k = Double(i) / Double(steps)
            guard k >= k0, k <= k1 else { continue }
            let x = 0.14 + 0.72 * k
            let y = y0 - amplitude * sin(k * .pi * 5) * (0.6 + 0.4 * cos(k * .pi * 2))
            let pt = p(x, y)
            if first { path.move(to: pt); first = false } else { path.addLine(to: pt) }
        }
        return path
    }

    func scribblePoint(_ k: Double, y0: Double = 0.55, amplitude: Double = 0.16) -> CGPoint {
        p(0.14 + 0.72 * k, y0 - amplitude * sin(k * .pi * 5) * (0.6 + 0.4 * cos(k * .pi * 2)))
    }
}

// MARK: - Gesten

struct GestureDemo: Identifiable {
    enum Group: String, CaseIterable {
        case oneFinger = "Ein Finger"
        case twoFingers = "Zwei Finger"
        case penAndHand = "Stift und Hand"
        case spaceMouse = "SpaceMouse"

        var title: String {
            switch self {
            case .oneFinger: String(localized: "Ein Finger")
            case .twoFingers: String(localized: "Zwei Finger")
            case .penAndHand: String(localized: "Stift und Hand")
            case .spaceMouse: "SpaceMouse"
            }
        }

        var color: Color {
            switch self {
            case .oneFinger: Bauhaus.red
            case .twoFingers: Bauhaus.blue
            case .penAndHand: Bauhaus.yellow
            case .spaceMouse: Bauhaus.ink
            }
        }
    }

    let id: String
    let group: Group
    let title: String
    let effect: String
    var period = 3.0
    let draw: (DemoCanvas, Double) -> Void

    static let all: [GestureDemo] = [tap, doubleTap, hold, drag, twoFingerTap, scroll, zoom, rotate, penWrite, penErase, palmWipe]

    static let tap = GestureDemo(id: "tap", group: .oneFinger, title: String(localized: "Tippen"), effect: String(localized: "Klick")) { d, t in
        let a = envelope(t)
        let rect = CGRect(x: d.size.width * 0.3, y: d.size.height * 0.36, width: d.size.width * 0.4, height: d.size.height * 0.28)
        let flash = seg(t, 0.36, 0.4) * (1 - seg(t, 0.56, 0.7))
        d.ctx.fill(Path(rect), with: .color(Bauhaus.paper))
        d.ctx.fill(Path(rect), with: .color(Bauhaus.red.opacity(flash)))
        d.ctx.stroke(Path(rect), with: .color(Bauhaus.ink), lineWidth: 2)
        let approach = smooth(seg(t, 0.08, 0.33))
        let leave = smooth(seg(t, 0.55, 0.8))
        let pos = d.p(lerp(lerp(0.66, 0.5, approach), 0.66, leave), lerp(lerp(0.86, 0.5, approach), 0.86, leave))
        let pressed = t >= 0.35 && t < 0.5
        d.ripple(d.p(0.5, 0.5), seg(t, 0.35, 0.7))
        d.finger(pos, pressed: pressed, alpha: a)
    }

    static let doubleTap = GestureDemo(id: "doubleTap", group: .oneFinger, title: String(localized: "Doppeltippen"), effect: String(localized: "Doppelklick – öffnet")) { d, t in
        let a = envelope(t)
        let open = smooth(seg(t, 0.52, 0.68)) * (1 - seg(t, 0.86, 0.95))
        let item = CGRect(x: d.size.width * 0.5 - d.u * 0.13, y: d.size.height * 0.5 - d.u * 0.13, width: d.u * 0.26, height: d.u * 0.26)
        d.ctx.fill(Path(item), with: .color(Bauhaus.yellow))
        d.ctx.stroke(Path(item), with: .color(Bauhaus.ink), lineWidth: 2)
        if open > 0 {
            let w = lerp(d.u * 0.26, d.size.width * 0.8, open)
            let h = lerp(d.u * 0.26, d.size.height * 0.76, open)
            let r = CGRect(x: d.size.width / 2 - w / 2, y: d.size.height / 2 - h / 2, width: w, height: h)
            var c = d.ctx
            c.opacity = open
            c.fill(Path(r), with: .color(Bauhaus.surface))
            c.stroke(Path(r), with: .color(Bauhaus.ink), lineWidth: 2)
            c.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height * 0.16)), with: .color(Bauhaus.red))
        }
        let c = d.p(0.5, 0.5)
        d.ripple(c, seg(t, 0.22, 0.42))
        d.ripple(c, seg(t, 0.38, 0.58))
        let pressed = (t >= 0.22 && t < 0.29) || (t >= 0.38 && t < 0.45)
        d.finger(c, pressed: pressed, alpha: a * (1 - open))
    }

    static let hold = GestureDemo(id: "hold", group: .oneFinger, title: String(localized: "Halten"), effect: String(localized: "Rechtsklick nach ½ Sekunde")) { d, t in
        let a = envelope(t)
        let c = d.p(0.36, 0.5)
        let k = seg(t, 0.15, 0.55)
        if t >= 0.15, k < 1 {
            var arc = Path()
            arc.addArc(center: c, radius: d.u * 0.13, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * k), clockwise: false)
            d.ctx.stroke(arc, with: .color(Bauhaus.red), style: StrokeStyle(lineWidth: 4, lineCap: .butt))
        }
        d.menu(at: CGPoint(x: c.x + d.u * 0.12, y: c.y - d.u * 0.06), appear: smooth(seg(t, 0.55, 0.65)) * a)
        d.finger(c, pressed: t >= 0.15 && t < 0.78, alpha: a)
    }

    static let drag = GestureDemo(id: "drag", group: .oneFinger, title: String(localized: "Ziehen"), effect: String(localized: "Verschieben und Markieren")) { d, t in
        let a = envelope(t)
        var track = Path()
        track.move(to: d.p(0.12, 0.72))
        track.addLine(to: d.p(0.88, 0.72))
        d.ctx.stroke(track, with: .color(Bauhaus.ink), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
        let k = smooth(seg(t, 0.25, 0.7))
        let x = lerp(0.26, 0.74, k)
        let s = d.u * 0.26
        let center = d.p(x, 0.45)
        let sq = CGRect(x: center.x - s / 2, y: center.y - s / 2, width: s, height: s)
        d.ctx.fill(Path(sq), with: .color(Bauhaus.red))
        d.ctx.stroke(Path(sq), with: .color(Bauhaus.ink), lineWidth: 2)
        d.finger(center, pressed: t >= 0.18 && t < 0.78, alpha: a)
    }

    static let twoFingerTap = GestureDemo(id: "twoFingerTap", group: .twoFingers, title: String(localized: "Zwei Finger tippen"), effect: String(localized: "Rechtsklick")) { d, t in
        let a = envelope(t)
        let c1 = d.p(0.3, 0.52)
        let c2 = d.p(0.44, 0.48)
        d.ripple(c1, seg(t, 0.3, 0.6))
        d.ripple(c2, seg(t, 0.3, 0.6))
        let pressed = t >= 0.3 && t < 0.4
        d.finger(c1, pressed: pressed, alpha: a)
        d.finger(c2, pressed: pressed, alpha: a)
        d.menu(at: CGPoint(x: c2.x + d.u * 0.14, y: c2.y - d.u * 0.18), appear: smooth(seg(t, 0.42, 0.52)) * a)
    }

    static let scroll = GestureDemo(id: "scroll", group: .twoFingers, title: String(localized: "Zwei Finger schieben"), effect: String(localized: "Scrollen – mit Schwung"), period: 3.4) { d, t in
        let a = envelope(t)
        let page = CGRect(x: d.size.width * 0.24, y: d.size.height * 0.08, width: d.size.width * 0.52, height: d.size.height * 0.84)
        let drag = smooth(seg(t, 0.15, 0.5)) * 0.42
        let coast = (1 - pow(1 - seg(t, 0.5, 0.85), 3)) * 0.3
        let offset = (drag + coast) * Double(page.height)
        d.ctx.fill(Path(page), with: .color(Bauhaus.surface))
        var inner = d.ctx
        inner.clip(to: Path(page))
        let lengths = [0.8, 0.55, 0.9, 0.45, 0.7, 0.85, 0.5, 0.75, 0.6, 0.9, 0.4, 0.7, 0.8, 0.55, 0.65, 0.85]
        let spacing = Double(page.height) * 0.12
        for (i, l) in lengths.enumerated() {
            let y = Double(page.minY) + spacing * (Double(i) + 0.8) - offset
            let color: Color = i % 5 == 2 ? Bauhaus.red : (i % 7 == 4 ? Bauhaus.yellow : Bauhaus.ink)
            let h = i % 5 == 2 ? spacing * 0.45 : spacing * 0.22
            inner.fill(Path(CGRect(x: Double(page.minX) + Double(page.width) * 0.1, y: y, width: Double(page.width) * 0.8 * l, height: h)),
                       with: .color(color))
        }
        d.ctx.stroke(Path(page), with: .color(Bauhaus.ink), lineWidth: 2)
        let fy = lerp(0.74, 0.32, smooth(seg(t, 0.15, 0.5)))
        let on = t >= 0.15 && t < 0.5
        let fa = a * (t < 0.5 ? 1 : 1 - seg(t, 0.5, 0.6))
        d.finger(d.p(0.44, fy), pressed: on, alpha: fa)
        d.finger(d.p(0.57, fy + 0.02), pressed: on, alpha: fa)
    }

    static let zoom = GestureDemo(id: "zoom", group: .twoFingers, title: String(localized: "Auseinanderziehen"), effect: String(localized: "Zoomen")) { d, t in
        let a = envelope(t)
        let k = smooth(seg(t, 0.2, 0.65))
        let c = d.p(0.5, 0.5)
        d.composition(center: c, size: d.u * lerp(0.45, 0.85, k))
        let r = d.u * lerp(0.16, 0.42, k)
        let dir = CGPoint(x: cos(-0.6), y: sin(-0.6))
        let on = t >= 0.18 && t < 0.72
        d.finger(CGPoint(x: c.x - dir.x * r, y: c.y - dir.y * r), pressed: on, alpha: a)
        d.finger(CGPoint(x: c.x + dir.x * r, y: c.y + dir.y * r), pressed: on, alpha: a)
    }

    static let rotate = GestureDemo(id: "rotate", group: .twoFingers, title: String(localized: "Drehen"), effect: String(localized: "Drehen, z. B. Bilder in Vorschau")) { d, t in
        let a = envelope(t)
        let k = smooth(seg(t, 0.2, 0.68))
        let angle = k * .pi / 2.4
        let c = d.p(0.5, 0.5)
        d.composition(center: c, size: d.u * 0.55, angle: angle)
        let r = d.u * 0.36
        let base = -0.5
        let on = t >= 0.18 && t < 0.74
        var arc = Path()
        arc.addArc(center: c, radius: r, startAngle: .radians(base), endAngle: .radians(base + angle), clockwise: false)
        d.ctx.stroke(arc, with: .color(Bauhaus.blue.opacity(0.5 * a)), style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
        d.finger(CGPoint(x: c.x + cos(base + angle) * r, y: c.y + sin(base + angle) * r), pressed: on, alpha: a)
        d.finger(CGPoint(x: c.x - cos(base + angle) * r, y: c.y - sin(base + angle) * r), pressed: on, alpha: a)
    }

    static let penWrite = GestureDemo(id: "penWrite", group: .penAndHand, title: String(localized: "Feines Ende"), effect: String(localized: "Schreiben (einstellbar)"), period: 3.4) { d, t in
        let a = envelope(t)
        let k = smooth(seg(t, 0.1, 0.75))
        var c = d.ctx
        c.opacity = a
        c.stroke(d.scribble(to: k), with: .color(Bauhaus.red), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
        d.pen(tip: d.scribblePoint(k), angle: -0.85, thickDown: false, alpha: a)
    }

    static let penErase = GestureDemo(id: "penErase", group: .penAndHand, title: String(localized: "Breites Ende"), effect: String(localized: "Radieren (einstellbar)"), period: 3.4) { d, t in
        let k = smooth(seg(t, 0.15, 0.72))
        let restore = seg(t, 0.84, 0.98)
        d.ctx.drawLayer { layer in
            layer.stroke(d.scribble(to: 1), with: .color(Bauhaus.red), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            if restore == 0, k > 0 {
                layer.blendMode = .destinationOut
                layer.stroke(d.scribble(to: k), with: .color(.black), style: StrokeStyle(lineWidth: d.u * 0.16, lineCap: .round, lineJoin: .round))
            }
        }
        if restore > 0 {
            var c = d.ctx
            c.opacity = 1 - restore
            c.fill(Path(CGRect(origin: .zero, size: d.size)), with: .color(Bauhaus.paper))
        }
        let a = seg(t, 0.05, 0.15) * (1 - seg(t, 0.74, 0.84))
        d.pen(tip: d.scribblePoint(k), angle: -0.85, thickDown: true, alpha: a)
    }

    static let palmWipe = GestureDemo(id: "palmWipe", group: .penAndHand, title: String(localized: "Flache Hand"), effect: String(localized: "Wegwischen wie mit einem Schwamm"), period: 3.6) { d, t in
        let k = seg(t, 0.15, 0.75)
        let restore = seg(t, 0.84, 0.98)
        func palmPoint(_ k: Double) -> CGPoint {
            d.p(lerp(0.12, 0.88, k), 0.55 + 0.14 * sin(k * .pi * 3))
        }
        var wipe = Path()
        let steps = Int(max(1, k * 60))
        for i in 0...steps {
            let pt = palmPoint(k * Double(i) / Double(steps))
            if i == 0 { wipe.move(to: pt) } else { wipe.addLine(to: pt) }
        }
        d.ctx.drawLayer { layer in
            let style = StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
            layer.stroke(d.scribble(to: 1, y0: 0.38, amplitude: 0.1), with: .color(Bauhaus.red), style: style)
            layer.stroke(d.scribble(to: 1, y0: 0.68, amplitude: 0.1), with: .color(Bauhaus.blue), style: style)
            if restore == 0, k > 0 {
                layer.blendMode = .destinationOut
                layer.stroke(wipe, with: .color(.black), style: StrokeStyle(lineWidth: d.u * 0.4, lineCap: .round, lineJoin: .round))
            }
        }
        if restore > 0 {
            var c = d.ctx
            c.opacity = 1 - restore
            c.fill(Path(CGRect(origin: .zero, size: d.size)), with: .color(Bauhaus.paper))
        }
        let a = seg(t, 0.05, 0.15) * (1 - seg(t, 0.75, 0.85))
        d.palm(palmPoint(k), alpha: a)
    }
}

// MARK: - Ansichten

struct GestureCard: View {
    let demo: GestureDemo
    var height: CGFloat = 150

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TimelineView(.animation) { timeline in
                FixedCanvas { ctx, size in
                    let t = (timeline.date.timeIntervalSinceReferenceDate / demo.period).truncatingRemainder(dividingBy: 1)
                    demo.draw(DemoCanvas(ctx: ctx, size: size), t)
                }
            }
            .frame(height: height)
            .background(Bauhaus.paper)
            .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 2))
            .overlay(alignment: .topLeading) {
                Rectangle().fill(demo.group.color).frame(width: 14, height: 14)
                    .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 2))
            }
            Text(demo.title.uppercased())
                .font(Bauhaus.display(14))
                .tracking(1.2)
                .foregroundStyle(Bauhaus.ink)
            Text(demo.effect)
                .font(.system(size: 13))
                .foregroundStyle(Bauhaus.ink.opacity(0.7))
        }
        .accessibilityElement(children: .combine)
    }
}

struct GestureGallery: View {
    var cardHeight: CGFloat = 150
    var minCardWidth: CGFloat = 210
    var groups: [GestureDemo.Group] = [.oneFinger, .twoFingers, .penAndHand]

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            ForEach(groups, id: \.self) { group in
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        Rectangle().fill(group.color).frame(width: 18, height: 18)
                            .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 2))
                        Text(group.title.uppercased())
                            .font(Bauhaus.display(18))
                            .tracking(1.6)
                            .foregroundStyle(Bauhaus.ink)
                        Rectangle().fill(Bauhaus.ink).frame(height: 2)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: minCardWidth), spacing: 22, alignment: .top)], alignment: .leading, spacing: 22) {
                        ForEach((GestureDemo.all + GestureDemo.spaceMouseAll).filter { $0.group == group }) { demo in
                            GestureCard(demo: demo, height: cardHeight)
                        }
                    }
                }
            }
        }
    }
}
