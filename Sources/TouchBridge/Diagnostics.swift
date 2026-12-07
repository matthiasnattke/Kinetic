import Foundation
import os
import TouchBridgeCore

/// Protokoll für Gerätetests. Mitlesen:
/// log stream --predicate 'subsystem == "de.nattke.TouchBridge"' --level debug
enum Diag {
    static let log = Logger(subsystem: "de.nattke.TouchBridge", category: "device")

    /// Pro Berührung (Aufsetzen bis Loslassen): Dauer, Pakete/s, Druck, Kontaktgröße, Zittern im Stillstand.
    final class TouchSession {
        private var startTime: Double?
        private var lastTime = 0.0
        private var reports = 0
        private var xs: [Double] = []
        private var ys: [Double] = []
        private var pressures: [Double] = []
        private var widths: [Double] = []
        private var maxFingers = 0
        private var otherIDs: [UInt8: Int] = [:]

        func other(reportID: UInt8) { otherIDs[reportID, default: 0] += 1 }

        func report(_ r: TouchReport, at t: Double) {
            let down = r.contacts.filter(\.tip)
            if startTime == nil, !down.isEmpty { startTime = t }
            guard startTime != nil else { return }
            reports += 1
            lastTime = t
            maxFingers = max(maxFingers, down.count)
            if let c = down.first {
                xs.append(c.x); ys.append(c.y)
                if let p = c.pressure { pressures.append(p) }
                if let w = c.width { widths.append(w) }
            }
        }

        /// Aufrufen, wenn ein Frame ohne Finger ankommt.
        func lifted() {
            guard let s = startTime else { return }
            let dur = max(lastTime - s, 0.001)
            func r(_ v: [Double]) -> String {
                guard let lo = v.min(), let hi = v.max() else { return "–" }
                return String(format: "%.3f…%.3f", lo, hi)
            }
            func sd(_ v: [Double]) -> Double {
                guard v.count > 1 else { return 0 }
                let m = v.reduce(0, +) / Double(v.count)
                return (v.map { ($0 - m) * ($0 - m) }.reduce(0, +) / Double(v.count)).squareRoot()
            }
            // Gesprungene Strecke zwischen zwei Paketen (größter Schritt) in Display-Anteilen
            var maxStep = 0.0
            for i in 1..<max(xs.count, 1) {
                maxStep = max(maxStep, ((xs[i] - xs[i - 1]) * (xs[i] - xs[i - 1]) + (ys[i] - ys[i - 1]) * (ys[i] - ys[i - 1])).squareRoot())
            }
            let others = otherIDs.sorted { $0.key < $1.key }.map { "ID \($0.key): \($0.value)" }.joined(separator: ", ")
            log.notice("""
            Berührung \(String(format: "%.2f s", dur), privacy: .public) · \(self.reports, privacy: .public) Pakete = \(Int(Double(self.reports) / dur), privacy: .public)/s \
            · Finger max \(self.maxFingers, privacy: .public) · Druck \(r(self.pressures), privacy: .public) · Breite \(r(self.widths), privacy: .public) \
            · Streuung x/y \(String(format: "%.4f/%.4f", sd(self.xs), sd(self.ys)), privacy: .public) · größter Sprung \(String(format: "%.4f", maxStep), privacy: .public) \
            · andere Reports: \(others.isEmpty ? "keine" : others, privacy: .public)
            """)
            startTime = nil; reports = 0; maxFingers = 0
            xs.removeAll(); ys.removeAll(); pressures.removeAll(); widths.removeAll(); otherIDs.removeAll()
        }
    }

    /// Zählt Reports und fasst sie einmal pro Sekunde zusammen (Rate, Finger, Druck, Kontaktgröße).
    final class ReportStats {
        private var start = ProcessInfo.processInfo.systemUptime
        private var reports = 0
        private var frames = 0
        private var maxFingers = 0
        private var pressures: [Double] = []
        private var widths: [Double] = []
        private var heights: [Double] = []

        func report(_ r: TouchReport) {
            reports += 1
            for c in r.contacts where c.tip {
                if let p = c.pressure { pressures.append(p) }
                if let w = c.width { widths.append(w) }
                if let h = c.height { heights.append(h) }
            }
            flushIfDue()
        }

        func frame(_ contacts: [TouchContact]) {
            frames += 1
            maxFingers = max(maxFingers, contacts.count)
        }

        private func flushIfDue() {
            let now = ProcessInfo.processInfo.systemUptime
            guard now - start >= 1 else { return }
            func range(_ v: [Double]) -> String {
                guard let lo = v.min(), let hi = v.max() else { return "–" }
                return String(format: "%.3f…%.3f", lo, hi)
            }
            let secs = now - start
            log.notice("""
            Reports/s \(Int(Double(self.reports) / secs)) · Frames/s \(Int(Double(self.frames) / secs)) · max. Finger \(self.maxFingers, privacy: .public) \
            · Druck \(range(self.pressures), privacy: .public) · Breite \(range(self.widths), privacy: .public) · Höhe \(range(self.heights), privacy: .public)
            """)
            start = now
            reports = 0; frames = 0; maxFingers = 0
            pressures.removeAll(keepingCapacity: true)
            widths.removeAll(keepingCapacity: true)
            heights.removeAll(keepingCapacity: true)
        }
    }
}
