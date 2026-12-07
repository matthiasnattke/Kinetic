import SwiftUI

// Animationen für die SpaceMouse: Sockel mit zwei Tasten, darüber die Kappe – schräg von vorn gesehen.

private func clamp01(_ v: Double) -> Double { min(1, max(0, v)) }
private func seg(_ t: Double, _ a: Double, _ b: Double) -> Double { clamp01((t - a) / (b - a)) }
private func smooth(_ x: Double) -> Double { x * x * (3 - 2 * x) }
private func lerp(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }
/// Hin und zurück: 0 → 1 → 0 zwischen a und b
private func swing(_ t: Double, _ a: Double, _ b: Double) -> Double { sin(seg(t, a, b) * .pi) }

extension DemoCanvas {
    /// SpaceMouse zeichnen. `w`: Breite des Sockels. `shift`: Kappe verschoben (-1…1, x rechts, y nach hinten),
    /// `lift`: hochgezogen (+) oder gedrückt (-), `twist`: Drehung in Radiant, `button`: gedrückte Taste (0/1).
    func spaceMouse(at c: CGPoint, width w: CGFloat, shift: CGPoint = .zero, lift: Double = 0,
                    twist: Double = 0, button: Int? = nil) {
        // Sockel: flache Scheibe
        let baseTop = CGRect(x: c.x - w / 2, y: c.y - w * 0.12, width: w, height: w * 0.3)
        var body = Path()
        body.addRect(CGRect(x: baseTop.minX, y: baseTop.midY, width: w, height: w * 0.12))
        body.addEllipse(in: baseTop.offsetBy(dx: 0, dy: w * 0.12))
        ctx.fill(body, with: .color(Bauhaus.ink))
        ctx.fill(Path(ellipseIn: baseTop), with: .color(Color(white: 0.32)))
        ctx.stroke(Path(ellipseIn: baseTop), with: .color(Bauhaus.ink), lineWidth: 2)
        // Zwei Tasten links und rechts auf der Oberseite
        for (i, dx) in [-0.36, 0.36].enumerated() {
            let r = CGRect(x: c.x + w * dx - w * 0.07, y: baseTop.midY - w * 0.035, width: w * 0.14, height: w * 0.07)
            ctx.fill(Path(roundedRect: r, cornerRadius: w * 0.02), with: .color(button == i ? Bauhaus.red : Color(white: 0.55)))
            ctx.stroke(Path(roundedRect: r, cornerRadius: w * 0.02), with: .color(Bauhaus.ink), lineWidth: 1.5)
        }
        // Kappe: Zylinder
        let cw = w * 0.46
        let ch = w * 0.24
        let top = CGPoint(x: c.x + shift.x * w * 0.08,
                          y: baseTop.midY - ch - shift.y * w * 0.05 - lift * w * 0.08)
        let topRect = CGRect(x: top.x - cw / 2, y: top.y - cw * 0.14, width: cw, height: cw * 0.28)
        var cap = Path()
        cap.addRect(CGRect(x: topRect.minX, y: topRect.midY, width: cw, height: baseTop.midY - topRect.midY))
        cap.addEllipse(in: CGRect(x: topRect.minX, y: baseTop.midY - cw * 0.14, width: cw, height: cw * 0.28))
        ctx.fill(cap, with: .color(Bauhaus.blue))
        ctx.stroke(cap, with: .color(Bauhaus.ink), lineWidth: 2)
        ctx.fill(Path(ellipseIn: topRect), with: .color(Color(red: 0.45, green: 0.6, blue: 0.9)))
        ctx.stroke(Path(ellipseIn: topRect), with: .color(Bauhaus.ink), lineWidth: 2)
        // Marke auf der Kappe zeigt die Drehung
        let m = CGPoint(x: top.x + sin(twist) * cw * 0.36, y: top.y - cos(twist) * cw * 0.1)
        ctx.fill(circle(m, w * 0.03), with: .color(Bauhaus.yellow))
        ctx.stroke(circle(m, w * 0.03), with: .color(Bauhaus.ink), lineWidth: 1.2)
    }

    /// Pfeil mit Spitze
    func arrow(from a: CGPoint, to b: CGPoint, color: Color = Bauhaus.red, alpha: Double = 1) {
        guard alpha > 0 else { return }
        var p = Path()
        p.move(to: a)
        p.addLine(to: b)
        let ang = atan2(b.y - a.y, b.x - a.x)
        let l = u * 0.06
        p.move(to: b)
        p.addLine(to: CGPoint(x: b.x - l * cos(ang - 0.5), y: b.y - l * sin(ang - 0.5)))
        p.move(to: b)
        p.addLine(to: CGPoint(x: b.x - l * cos(ang + 0.5), y: b.y - l * sin(ang + 0.5)))
        ctx.stroke(p, with: .color(color.opacity(alpha)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
    }

    /// Seite mit Zeilen, um `offset` (Anteil der Seitenhöhe) nach oben gescrollt
    func page(_ rect: CGRect, offset: Double) {
        ctx.fill(Path(rect), with: .color(Bauhaus.surface))
        var inner = ctx
        inner.clip(to: Path(rect))
        let spacing = Double(rect.height) * 0.14
        for i in 0..<16 {
            let y = Double(rect.minY) + spacing * (Double(i) + 0.7) - offset * Double(rect.height)
            let red = i % 5 == 2
            let lengths = [0.8, 0.55, 0.9, 0.45, 0.7, 0.85, 0.5, 0.75]
            inner.fill(Path(CGRect(x: Double(rect.minX) + Double(rect.width) * 0.12, y: y,
                                   width: Double(rect.width) * 0.76 * lengths[i % lengths.count],
                                   height: spacing * (red ? 0.45 : 0.22))),
                       with: .color(red ? Bauhaus.red : Bauhaus.ink))
        }
        ctx.stroke(Path(rect), with: .color(Bauhaus.ink), lineWidth: 2)
    }
}

extension GestureDemo {
    static let spaceMouseAll: [GestureDemo] = [smScroll, smZoom, smRotate, smButtons]

    /// Kappe nach vorn schieben → Seite scrollt
    static let smScroll = GestureDemo(id: "smScroll", group: .spaceMouse, title: String(localized: "Kappe schieben"), effect: String(localized: "Scrollen"), period: 3.6) { d, t in
        let k = swing(t, 0.1, 0.8)
        let w = d.size.width * 0.42
        let c = d.p(0.27, 0.62)
        d.spaceMouse(at: c, width: w, shift: CGPoint(x: 0, y: k))
        d.arrow(from: CGPoint(x: c.x, y: c.y - w * 0.5), to: CGPoint(x: c.x, y: c.y - w * 0.78), alpha: k)
        let scrolled = smooth(seg(t, 0.1, 0.8)) * 0.55
        d.page(CGRect(x: d.size.width * 0.58, y: d.size.height * 0.1, width: d.size.width * 0.34, height: d.size.height * 0.8),
               offset: scrolled)
    }

    /// Kappe hochziehen vergrößert, hineindrücken verkleinert
    static let smZoom = GestureDemo(id: "smZoom", group: .spaceMouse, title: String(localized: "Hochziehen · Drücken"), effect: String(localized: "Zoomen"), period: 4) { d, t in
        let up = swing(t, 0.08, 0.46)
        let down = swing(t, 0.54, 0.92)
        let w = d.size.width * 0.42
        let c = d.p(0.27, 0.64)
        d.spaceMouse(at: c, width: w, lift: up - 0.8 * down)
        let ax = c.x + w * 0.58
        d.arrow(from: CGPoint(x: ax, y: c.y - w * 0.2), to: CGPoint(x: ax, y: c.y - w * 0.5), alpha: up)
        d.arrow(from: CGPoint(x: ax, y: c.y - w * 0.5), to: CGPoint(x: ax, y: c.y - w * 0.2), color: Bauhaus.blue, alpha: down)
        let grown = smooth(seg(t, 0.08, 0.46)) * 0.5 - smooth(seg(t, 0.54, 0.92)) * 0.5
        d.composition(center: d.p(0.75, 0.5), size: d.u * lerp(0.5, 0.85, grown + 0.0))
    }

    /// Kappe drehen → Bild dreht sich
    static let smRotate = GestureDemo(id: "smRotate", group: .spaceMouse, title: String(localized: "Kappe drehen"), effect: String(localized: "Drehen"), period: 3.6) { d, t in
        let k = smooth(seg(t, 0.12, 0.7))
        let back = smooth(seg(t, 0.78, 0.95))
        let angle = (k - back) * .pi / 2.4
        let w = d.size.width * 0.42
        let c = d.p(0.27, 0.62)
        d.spaceMouse(at: c, width: w, twist: angle * 1.6)
        var arc = Path()
        let top = CGPoint(x: c.x, y: c.y - w * 0.36)
        arc.addArc(center: top, radius: w * 0.32, startAngle: .radians(-.pi * 0.85), endAngle: .radians(-.pi * 0.15), clockwise: false)
        d.ctx.stroke(arc, with: .color(Bauhaus.red.opacity(seg(t, 0.1, 0.2) * (1 - seg(t, 0.7, 0.8)))),
                     style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        d.composition(center: d.p(0.75, 0.5), size: d.u * 0.6, angle: angle)
    }

    /// Tasten schalten Kinetic – hier: Modus wechseln
    static let smButtons = GestureDemo(id: "smButtons", group: .spaceMouse, title: String(localized: "Tasten"), effect: String(localized: "Kinetic schalten, z. B. Modus wechseln"), period: 4.2) { d, t in
        let w = d.size.width * 0.42
        let c = d.p(0.27, 0.62)
        let step = Int(t * 3) % 3
        let pressed = (t * 3).truncatingRemainder(dividingBy: 1) < 0.25
        d.spaceMouse(at: c, width: w, button: pressed ? 0 : nil)
        // Drei Modi: Automatisch, Bedienen, Zeichnen
        let colors = [Bauhaus.red, Bauhaus.blue, Bauhaus.yellow]
        for i in 0..<3 {
            let r = CGRect(x: d.size.width * 0.6, y: d.size.height * (0.16 + 0.26 * Double(i)), width: d.size.width * 0.3, height: d.size.height * 0.18)
            let on = i == step
            d.ctx.fill(Path(r), with: .color(on ? colors[i] : Bauhaus.surface))
            d.ctx.stroke(Path(r), with: .color(Bauhaus.ink), lineWidth: on ? 2.5 : 1.5)
        }
    }
}
