// Nimmt ein einzelnes Fenster als Video auf (ScreenCaptureKit), unabhängig davon, was davor liegt,
// wo der Mauszeiger ist oder ob gerade jemand am Mac arbeitet. Ohne Mauszeiger, 60 fps, H.264.
//   record-window <Fensternummer> <Sekunden> <Ausgabe.mov>
// Braucht die Erlaubnis „Bildschirmaufnahme“ (wie screencapture).
import AppKit
import AVFoundation
import ScreenCaptureKit

_ = NSApplication.shared  // verbindet mit dem Fensterserver, bevor ScreenCaptureKit ihn braucht

final class Recorder: NSObject, SCStreamOutput {
    let writer: AVAssetWriter
    let input: AVAssetWriterInput
    var started = false

    init(url: URL, width: Int, height: Int) throws {
        try? FileManager.default.removeItem(at: url)
        writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 20_000_000],
        ])
        input.expectsMediaDataInRealTime = true
        writer.add(input)
        writer.startWriting()
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, buffer.isValid,
              let info = CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
              let raw = info.first?[.status] as? Int, SCFrameStatus(rawValue: raw) == .complete else { return }
        if !started { writer.startSession(atSourceTime: buffer.presentationTimeStamp); started = true }
        if input.isReadyForMoreMediaData { input.append(buffer) }
    }
}

let args = CommandLine.arguments
guard args.count == 4, let windowID = UInt32(args[1]), let seconds = Double(args[2]) else {
    FileHandle.standardError.write("record-window <Fensternummer> <Sekunden> <Ausgabe.mov>\n".data(using: .utf8)!)
    exit(2)
}

Task {
    do {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        guard let window = content.windows.first(where: { $0.windowID == windowID }) else {
            FileHandle.standardError.write("Fenster \(windowID) nicht gefunden\n".data(using: .utf8)!); exit(1)
        }
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let scale = CGFloat(filter.pointPixelScale)
        let config = SCStreamConfiguration()
        config.width = Int(window.frame.width * scale) / 2 * 2
        config.height = Int(window.frame.height * scale) / 2 * 2
        config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
        config.showsCursor = false
        config.ignoreShadowsSingleWindow = true
        config.pixelFormat = kCVPixelFormatType_32BGRA
        let recorder = try Recorder(url: URL(fileURLWithPath: args[3]), width: config.width, height: config.height)
        let stream = SCStream(filter: filter, configuration: config, delegate: nil)
        try stream.addStreamOutput(recorder, type: .screen, sampleHandlerQueue: DispatchQueue(label: "frames"))
        try await stream.startCapture()
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
        try await stream.stopCapture()
        recorder.input.markAsFinished()
        await recorder.writer.finishWriting()
        exit(recorder.writer.status == .completed ? 0 : 1)
    } catch {
        FileHandle.standardError.write("\(error)\n".data(using: .utf8)!); exit(1)
    }
}
RunLoop.main.run()
