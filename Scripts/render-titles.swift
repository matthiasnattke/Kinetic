// Setzt Überschriften für die App-Store-Bilder als PNG mit transparentem Hintergrund.
// Core Text wählt für jede Schrift (Arabisch, Hebräisch, Thai, CJK …) die passende Ersatzschrift und
// setzt Rechts-nach-links richtig – was PIL ohne libraqm nicht kann.
//   swift Scripts/render-titles.swift jobs.json
// jobs.json: [{"text": "…", "size": 112, "minSize": 72, "width": 2600, "color": [26,26,26], "out": "x.png"}]
// Passt der Text nicht in eine Zeile, wird er bis minSize verkleinert, danach zweizeilig gesetzt.
import AppKit

struct Job: Decodable { let text: String; let size: CGFloat; let minSize: CGFloat; let width: CGFloat; let color: [CGFloat]; let out: String }

func font(_ size: CGFloat) -> NSFont {
    NSFont(name: "Futura-Bold", size: size) ?? .systemFont(ofSize: size, weight: .heavy)
}

func attributed(_ job: Job, _ size: CGFloat) -> NSAttributedString {
    let p = NSMutableParagraphStyle()
    p.alignment = .center
    p.baseWritingDirection = .natural
    p.lineHeightMultiple = 1.05
    let c = NSColor(srgbRed: job.color[0] / 255, green: job.color[1] / 255, blue: job.color[2] / 255, alpha: 1)
    return NSAttributedString(string: job.text, attributes: [.font: font(size), .foregroundColor: c, .paragraphStyle: p])
}

let jobs = try JSONDecoder().decode([Job].self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
for job in jobs {
    var size = job.size
    var text = attributed(job, size)
    // Rand für Überhänge der Ersatzschriften (Griechisch, Kyrillisch …)
    let fit = job.width * 0.9
    while text.size().width > fit && size > job.minSize { size -= 2; text = attributed(job, size) }
    let bounds = text.boundingRect(with: NSSize(width: job.width, height: 10_000), options: [.usesLineFragmentOrigin, .usesFontLeading])
    let w = Int(job.width), h = Int(ceil(bounds.height)) + 8
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    text.draw(with: NSRect(x: 0, y: 4, width: job.width, height: CGFloat(h) - 8), options: [.usesLineFragmentOrigin, .usesFontLeading])
    NSGraphicsContext.restoreGraphicsState()
    try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: job.out))
}
