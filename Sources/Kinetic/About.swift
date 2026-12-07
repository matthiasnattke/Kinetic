import SwiftUI

/// „Über Kinetic“: Version, Projektseite, Autor, Lizenz, Datenschutz – und der Stempel aus Brandenburg.
struct AboutView: View {
    static let projectURL = URL(string: "https://couch-blog.de/kinetic")!
    static let authorURL = URL(string: "https://couch-blog.de")!
    static let sourceURL = URL(string: "https://github.com/matthiasnattke/Kinetic")!
    static let licenseURL = URL(string: "https://github.com/matthiasnattke/Kinetic/blob/main/LICENSE")!

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 6) {
                Rubric(String(localized: "Über Kinetic"), color: Bauhaus.blue)
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(verbatim: "Kinetic").font(Bauhaus.display(30)).foregroundStyle(Bauhaus.ink)
                    Text(version).font(.system(size: 14, design: .monospaced)).foregroundStyle(Bauhaus.ink.opacity(0.6))
                }
                Text("Macht dein Touch-Display am Mac zu einem großen Trackpad mit Stift – für Tafeln und Flipcharts.")
                    .font(.system(size: 14))
                    .foregroundStyle(Bauhaus.ink.opacity(0.75))
            }

            HStack(alignment: .center, spacing: 28) {
                VStack(alignment: .leading, spacing: 12) {
                    row(Bauhaus.red, String(localized: "Projektseite"), "couch-blog.de/kinetic", Self.projectURL)
                    row(Bauhaus.yellow, String(localized: "Entwickelt von"), "Matthias Nattke · couch-blog.de", Self.authorURL)
                    row(Bauhaus.blue, String(localized: "Quellcode"), "github.com/matthiasnattke/Kinetic", Self.sourceURL)
                    row(Bauhaus.ink, String(localized: "Lizenz"), String(localized: "MIT – frei nutzbar, auch zum Weitergeben und Verändern"), Self.licenseURL)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                MadeInStamp(scale: 0.8)
                    .frame(width: 300)
            }

            Rectangle().fill(Bauhaus.ink).frame(height: 2)

            HStack(alignment: .top, spacing: 16) {
                note("hand.raised.fill", String(localized: "Datenschutz"),
                     String(localized: "Kinetic sammelt keine Daten und baut keine Netzwerkverbindung auf. Berührungen, Kalibrierung und Einstellungen bleiben auf deinem Mac."))
                note("c.circle.fill", String(localized: "Marken"),
                     String(localized: "Samsung und 3Dconnexion sind Marken ihrer Inhaber. Kinetic ist ein unabhängiges Projekt und steht in keiner Verbindung zu ihnen."))
            }
            Text(verbatim: "© 2026 Matthias Nattke")
                .font(.system(size: 12))
                .foregroundStyle(Bauhaus.ink.opacity(0.55))
        }
    }

    private var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return b.isEmpty ? v : "\(v) (\(b))"
    }

    private func row(_ color: Color, _ title: String, _ text: String, _ url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 12) {
                Rectangle().fill(color).frame(width: 12, height: 12)
                    .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 1.5))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title.uppercased()).font(Bauhaus.display(11)).tracking(1.2).foregroundStyle(Bauhaus.ink.opacity(0.6))
                    Text(text).font(.system(size: 14, weight: .medium)).foregroundStyle(Bauhaus.ink)
                }
                Image(systemName: "arrow.up.forward").font(.system(size: 11, weight: .bold)).foregroundStyle(Bauhaus.ink.opacity(0.5))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(url.absoluteString)
    }

    private func note(_ symbol: String, _ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(Bauhaus.ink)
            Text(text).font(.system(size: 13)).foregroundStyle(Bauhaus.ink.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(Bauhaus.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 14))
    }
}

/// „Proudly made in Germany · Brandenburg“ als Gummistempel: leicht schräg, doppelter Rand,
/// etwas abgenutzte Farbe – aber jeder Buchstabe gut lesbar. Farbe: Bauhaus-Rot.
struct MadeInStamp: View {
    var ink: Color = Bauhaus.red
    var scale: CGFloat = 1

    var body: some View {
        VStack(spacing: 6 * scale) {
            Text(verbatim: "PROUDLY MADE IN")
                .font(.system(size: 15 * scale, weight: .bold)).tracking(5 * scale)
            Text(verbatim: "GERMANY")
                .font(.custom("Futura-Bold", size: 46 * scale)).tracking(6 * scale)
            HStack(spacing: 12 * scale) {
                Rectangle().frame(width: 36 * scale, height: 2 * scale)
                Text(verbatim: "Brandenburg").font(.system(size: 26 * scale, weight: .semibold, design: .serif)).italic()
                Rectangle().frame(width: 36 * scale, height: 2 * scale)
            }
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 30 * scale).padding(.vertical, 16 * scale)
        .overlay(RoundedRectangle(cornerRadius: 12 * scale).strokeBorder(ink, lineWidth: 4 * scale))
        .padding(6 * scale)
        .overlay(RoundedRectangle(cornerRadius: 16 * scale).strokeBorder(ink, lineWidth: 1.5 * scale))
        // ein wenig abgenutzte Stempelfarbe, so leicht, dass alles lesbar bleibt
        .mask {
            FixedCanvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
                ctx.blendMode = .destinationOut
                for i in 0..<140 {
                    var x = UInt64(i &* 2_654_435_761) ^ 0x9E37_79B9_7F4A_7C15
                    x ^= x >> 31; x = x &* 0xBF58_476D_1CE4_E5B9; x ^= x >> 29
                    let px = CGFloat(x % 1000) / 1000 * size.width
                    let py = CGFloat((x >> 20) % 1000) / 1000 * size.height
                    let r = CGFloat(0.6 + Double((x >> 40) % 100) / 100 * 1.6) * scale
                    ctx.fill(Path(ellipseIn: CGRect(x: px - r, y: py - r, width: 2 * r, height: 2 * r)),
                             with: .color(.white.opacity(0.55)))
                }
            }
        }
        .rotationEffect(.degrees(-4))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Proudly made in Germany, Brandenburg"))
    }
}
