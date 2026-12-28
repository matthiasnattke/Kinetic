import AppKit
import SwiftUI

/// Schreibrichtung der App-Sprache: Arabisch und Hebräisch spiegeln die Oberfläche (Text, Reihenfolge, Knöpfe).
enum AppLayout {
    static let direction: LayoutDirection = {
        let id = Bundle.main.preferredLocalizations.first ?? "en"
        return Locale.Language(identifier: id).characterDirection == .rightToLeft ? .rightToLeft : .leftToRight
    }()
}

extension View {
    /// Nicht spiegeln: Übungsflächen, Animationen und Zeichnungen zeigen echte Richtungen auf der Tafel –
    /// ein Wischen nach rechts bleibt nach rechts, auch auf Hebräisch.
    func keepsLeftToRight() -> some View { environment(\.layoutDirection, .leftToRight) }
}

/// Canvas, das in Rechts-nach-links-Sprachen nicht gespiegelt wird (siehe `keepsLeftToRight`).
struct FixedCanvas: View {
    let renderer: (inout GraphicsContext, CGSize) -> Void
    init(renderer: @escaping (inout GraphicsContext, CGSize) -> Void) { self.renderer = renderer }
    var body: some View { Canvas(renderer: renderer).keepsLeftToRight() }
}

/// Gestaltung im Bauhaus-Stil: Papier, Schwarz und die drei Grundfarben,
/// geometrische Formen, strenges Raster, Futura für Überschriften.
enum Bauhaus {
    // Papier und Tinte folgen dem Erscheinungsbild: hell wie Zeichenkarton, dunkel wie eine Schultafel
    static let paper = adaptive(light: (0.953, 0.933, 0.890), dark: (0.110, 0.114, 0.122))
    static let ink = adaptive(light: (0.10, 0.10, 0.10), dark: (0.925, 0.906, 0.867))
    /// Flächen für Karten, Tafeln und Auswahl: hell weiß, dunkel ein Ton über dem Papier
    static let surface = adaptive(light: (1, 1, 1), dark: (0.176, 0.180, 0.192))
    /// Festes Schwarz – für Schrift auf Gelb, das in beiden Erscheinungsbildern hell bleibt
    static let black = Color(red: 0.10, green: 0.10, blue: 0.10)
    static let red = adaptive(light: (0.851, 0.227, 0.169), dark: (0.918, 0.318, 0.259),
                              lightHC: (0.70, 0.10, 0.06), darkHC: (1, 0.50, 0.44))
    /// Rot für Schrift: im hellen Erscheinungsbild dunkler, damit auch kleine Schrift 4,5:1 erreicht
    static let redText = adaptive(light: (0.760, 0.170, 0.120), dark: (0.918, 0.318, 0.259),
                                  lightHC: (0.60, 0.06, 0.03), darkHC: (1, 0.58, 0.52))
    static let yellow = Color(red: 0.949, green: 0.718, blue: 0.020)
    static let blue = adaptive(light: (0.122, 0.373, 0.749), dark: (0.302, 0.529, 0.902),
                               lightHC: (0.04, 0.22, 0.55), darkHC: (0.53, 0.72, 1))
    /// Schrift für Erläuterungen: etwas leichter als Tinte, mindestens 4,5:1; mit „Kontrast erhöhen“ volle Tinte
    static let soft = adaptive(light: (0.10, 0.10, 0.10), dark: (0.925, 0.906, 0.867),
                               lightHC: (0, 0, 0), darkHC: (1, 1, 1), alpha: 0.72)
    static let rule = ink.opacity(0.14)

    /// Schriftfarbe auf einer Grundfarbe: Schwarz auf Gelb, Papier auf Tinte, sonst Weiß
    static func onColor(_ fill: Color) -> Color {
        if fill == yellow { return black }
        if fill == ink { return paper }
        return onAccent
    }
    /// Weiß; bei dunklem Erscheinungsbild mit erhöhtem Kontrast Schwarz, weil Rot und Blau dort heller sind
    private static let onAccent = adaptive(light: (1, 1, 1), dark: (1, 1, 1), darkHC: (0, 0, 0))

    typealias RGB = (Double, Double, Double)

    /// `lightHC`/`darkHC`: Farbe bei „Kontrast erhöhen“; `alpha` gilt nur ohne erhöhten Kontrast.
    private static func adaptive(light: RGB, dark: RGB, lightHC: RGB? = nil, darkHC: RGB? = nil, alpha: Double = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [.aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua])
            let isHC = match == .accessibilityHighContrastAqua || match == .accessibilityHighContrastDarkAqua
            let isDark = match == .darkAqua || match == .accessibilityHighContrastDarkAqua
            let c = isDark ? (isHC ? darkHC ?? dark : dark) : (isHC ? lightHC ?? light : light)
            return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: isHC ? 1 : alpha)
        })
    }

    // Alle Schriften folgen der Schriftgröße aus „Barrierefreiheit“
    private static var scale: CGFloat { TextScale.current.factor }
    static func text(_ size: CGFloat) -> Font { .system(size: size * scale) }
    static func display(_ size: CGFloat) -> Font { .custom("Futura-Bold", fixedSize: size * scale) }
    static func heading(_ size: CGFloat) -> Font { .custom("Futura-Medium", fixedSize: size * scale) }
    static func condensed(_ size: CGFloat) -> Font { .custom("Futura-CondensedExtraBold", size: size) }
}

/// Großbuchstaben mit Sperrung – für kleine Rubriken.
struct Rubric: View {
    let text: String
    var color: Color = Bauhaus.ink

    init(_ text: String, color: Color = Bauhaus.ink) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text.uppercased())
            .font(Bauhaus.heading(12))
            .tracking(2.4)
            .foregroundStyle(color == Bauhaus.red ? Bauhaus.redText : color)
            .accessibilityLabel(text)
    }
}

/// Papiergrund mit feinem Raster.
struct PaperBackground: View {
    var grid: CGFloat = 32

    var body: some View {
        FixedCanvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Bauhaus.paper))
            var lines = Path()
            var x: CGFloat = 0
            while x <= size.width {
                lines.move(to: CGPoint(x: x, y: 0))
                lines.addLine(to: CGPoint(x: x, y: size.height))
                x += grid
            }
            var y: CGFloat = 0
            while y <= size.height {
                lines.move(to: CGPoint(x: 0, y: y))
                lines.addLine(to: CGPoint(x: size.width, y: y))
                y += grid
            }
            ctx.stroke(lines, with: .color(Bauhaus.ink.opacity(0.045)), lineWidth: 1)
        }
    }
}

/// Kräftige Schaltfläche: farbiges Rechteck, schwarzer Rand, Futura.
struct BauhausButtonStyle: ButtonStyle {
    var fill: Color = Bauhaus.red
    var foreground: Color = .white
    var large = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Bauhaus.display(large ? 22 : 15))
            .tracking(1)
            .foregroundStyle(foreground)
            .padding(.horizontal, large ? 34 : 20)
            .padding(.vertical, large ? 16 : 10)
            .background(Rectangle().fill(fill))
            .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 2))
            .offset(x: configuration.isPressed ? 3 : 0, y: configuration.isPressed ? 3 : 0)
            .background(Rectangle().fill(Bauhaus.ink).offset(x: 4, y: 4))
            .contentShape(Rectangle())
    }
}

/// Dekorative Komposition aus Kreis, Quadrat und Dreieck.
struct BauhausComposition: View {
    var body: some View {
        FixedCanvas { ctx, size in
            let s = min(size.width, size.height)
            let o = CGPoint(x: (size.width - s) / 2, y: (size.height - s) / 2)
            ctx.fill(Path(ellipseIn: CGRect(x: o.x + s * 0.08, y: o.y + s * 0.08, width: s * 0.56, height: s * 0.56)),
                     with: .color(Bauhaus.yellow))
            ctx.fill(Path(CGRect(x: o.x + s * 0.42, y: o.y + s * 0.40, width: s * 0.46, height: s * 0.46)),
                     with: .color(Bauhaus.red))
            var tri = Path()
            tri.move(to: CGPoint(x: o.x + s * 0.10, y: o.y + s * 0.92))
            tri.addLine(to: CGPoint(x: o.x + s * 0.36, y: o.y + s * 0.46))
            tri.addLine(to: CGPoint(x: o.x + s * 0.62, y: o.y + s * 0.92))
            tri.closeSubpath()
            ctx.fill(tri, with: .color(Bauhaus.blue))
            var bar = Path()
            bar.move(to: CGPoint(x: o.x, y: o.y + s * 0.92))
            bar.addLine(to: CGPoint(x: o.x + s, y: o.y + s * 0.92))
            ctx.stroke(bar, with: .color(Bauhaus.ink), lineWidth: max(2, s * 0.02))
        }
    }
}

// MARK: - Liquid Glass

extension View {
    /// Glasfläche über dem Bauhaus-Grund (macOS 26+), sonst matte Fläche. Mit „Transparenz reduzieren“
    /// oder „Kontrast erhöhen“ eine deckende Fläche mit klarem Rand.
    func bauhausGlass<S: Shape>(in shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(BauhausGlass(shape: shape, tint: tint, interactive: interactive))
    }

    /// Hauptschaltfläche: getöntes Liquid Glass in einer Grundfarbe.
    func bauhausButton(_ color: Color = Bauhaus.red, large: Bool = false) -> some View {
        modifier(BauhausButton(color: color, large: large))
    }

    /// Nebenschaltfläche: klares Glas.
    func bauhausSecondaryButton(large: Bool = false) -> some View {
        modifier(BauhausButton(color: nil, large: large))
    }
}

private struct BauhausGlass<S: Shape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    let shape: S
    let tint: Color?
    let interactive: Bool

    func body(content: Content) -> some View {
        if reduceTransparency || contrast == .increased {
            content.background(shape.fill(Bauhaus.surface))
                .overlay(shape.stroke(tint ?? Bauhaus.ink, lineWidth: tint == nil ? 1.5 : 4).allowsHitTesting(false))
        } else if #available(macOS 26.0, *) {
            let base: Glass = tint.map { Glass.regular.tint($0.opacity(0.55)) } ?? .regular
            content.glassEffect(interactive ? base.interactive() : base, in: shape)
        } else {
            content.background(shape.fill(.ultraThinMaterial))
                .overlay(shape.stroke(Bauhaus.ink.opacity(0.12), lineWidth: 1).allowsHitTesting(false))
        }
    }
}

private struct BauhausButton: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    let color: Color?
    let large: Bool

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *), !reduceTransparency, contrast != .increased {
            content.buttonStyle(GlassTintButtonStyle(color: color, large: large))
        } else {
            let fill = color ?? Bauhaus.paper
            content.buttonStyle(BauhausButtonStyle(fill: fill, foreground: color.map(Bauhaus.onColor) ?? Bauhaus.ink, large: large))
        }
    }
}

/// Schaltfläche aus Liquid Glass, wahlweise in einer Grundfarbe getönt (macOS 26+).
@available(macOS 26.0, *)
struct GlassTintButtonStyle: ButtonStyle {
    let color: Color?
    var large = false

    func makeBody(configuration: Configuration) -> some View {
        let text: Color = color.map(Bauhaus.onColor) ?? Bauhaus.ink
        configuration.label
            .font(color == nil ? Bauhaus.heading(large ? 18 : 14) : Bauhaus.display(large ? 20 : 15))
            .tracking(0.6)
            .foregroundStyle(text)
            .padding(.horizontal, large ? 30 : 18)
            .padding(.vertical, large ? 15 : 9)
            .background {
                if let color {
                    // Kräftige, leicht durchscheinende Grundfarbe unter dem Glas
                    Capsule().fill(LinearGradient(colors: [color.opacity(0.92), color.opacity(0.72)],
                                                  startPoint: .top, endPoint: .bottom))
                }
            }
            .contentShape(Capsule())
            .glassEffect(.regular.interactive(), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

/// Großflächige Formen hinter dem Glas – sie geben dem Glas Farbe und Tiefe.
struct BauhausBackdrop: View {
    var variant = 0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                PaperBackground()
                switch variant % 3 {
                case 0:
                    Circle().fill(Bauhaus.yellow).frame(width: h * 0.7).position(x: w * 0.88, y: h * 0.12)
                    Rectangle().fill(Bauhaus.red).frame(width: h * 0.34, height: h * 0.34).position(x: w * 0.06, y: h * 0.86)
                    Triangle().fill(Bauhaus.blue).frame(width: h * 0.4, height: h * 0.36).position(x: w * 0.72, y: h * 0.96)
                case 1:
                    Circle().fill(Bauhaus.blue).frame(width: h * 0.6).position(x: w * 0.04, y: h * 0.1)
                    Rectangle().fill(Bauhaus.yellow).frame(width: h * 0.42, height: h * 0.42).position(x: w * 0.96, y: h * 0.7)
                    Triangle().fill(Bauhaus.red).frame(width: h * 0.3, height: h * 0.27).position(x: w * 0.5, y: h * 1.0)
                default:
                    Circle().fill(Bauhaus.red).frame(width: h * 0.5).position(x: w * 0.92, y: h * 0.92)
                    Rectangle().fill(Bauhaus.blue).frame(width: h * 0.3, height: h * 0.3).position(x: w * 0.1, y: h * 0.08)
                    Triangle().fill(Bauhaus.yellow).frame(width: h * 0.42, height: h * 0.38).position(x: w * 0.02, y: h * 0.78)
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
