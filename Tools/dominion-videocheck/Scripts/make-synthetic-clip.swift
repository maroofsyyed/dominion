// Renders a ghost-coach reference trace (Packages/FormEngine/.../Resources/Ghost/<id>.json) to a 720×1280
// HEVC clip on the graphite background: a synthetic clip for testing the QA gate. Not a form video.
// usage: swift Scripts/make-synthetic-clip.swift <trace.json> <out.mov>
import AVFoundation
import CoreGraphics
import Foundation

struct Trace: Decodable { struct F: Decodable { var t: Double; var p: [String: [Double]] }; var frames: [F] }
let args = CommandLine.arguments
let trace = try JSONDecoder().decode(Trace.self, from: Data(contentsOf: URL(fileURLWithPath: args[1])))
let out = URL(fileURLWithPath: args[2]); try? FileManager.default.removeItem(at: out)
let W = 720, H = 1280
let writer = try AVAssetWriter(outputURL: out, fileType: .mov)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: W, AVVideoHeightKey: H,
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 600_000]])
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H])
writer.add(input); writer.startWriting(); writer.startSession(atSourceTime: .zero)
let bones = [("leftShoulder","leftHip"),("leftHip","leftKnee"),("leftKnee","leftAnkle"),("leftShoulder","leftElbow"),("leftElbow","leftWrist"),
             ("rightHip","rightKnee"),("rightKnee","rightAnkle")]
for (i, f) in trace.frames.enumerated() {
    var pb: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
    guard let buffer = pb else { continue }
    CVPixelBufferLockBaseAddress(buffer, [])
    let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: W, height: H, bitsPerComponent: 8,
                        bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    ctx.setFillColor(CGColor(red: 0.13, green: 0.13, blue: 0.13, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
    ctx.setStrokeColor(CGColor(red: 0.85, green: 0.85, blue: 0.85, alpha: 1)); ctx.setLineWidth(28); ctx.setLineCap(.round)
    func pt(_ n: String) -> CGPoint? { f.p[n].map { CGPoint(x: $0[0] * Double(W), y: (1 - $0[1]) * Double(H)) } }
    for (a, b) in bones { if let p = pt(a), let q = pt(b) { ctx.move(to: p); ctx.addLine(to: q); ctx.strokePath() } }
    if let n = pt("nose") { ctx.setFillColor(CGColor(red: 0.85, green: 0.85, blue: 0.85, alpha: 1)); ctx.fillEllipse(in: CGRect(x: n.x - 30, y: n.y - 30, width: 60, height: 60)) }
    CVPixelBufferUnlockBaseAddress(buffer, [])
    while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.005) }
    adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: 30))
}
input.markAsFinished()
let done = DispatchSemaphore(value: 0); writer.finishWriting { done.signal() }; done.wait()
print("wrote \(out.path) (\(trace.frames.count) frames)")
