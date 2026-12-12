// Ship encoding for form clips (VIDEO_PRODUCTION.md step 5): video only (generated audio stripped),
// HEVC, the source size (720×1280 finals, 360×640 drafts), trimmed to at most 4.97 s, bitrate sized so a
// 5 s 720p clip lands under 500 KB.
// usage: swift Tools/clipgen/encode.swift <in.mp4> <out.mov>
import AVFoundation
import Foundation

let args = CommandLine.arguments
let src = URL(fileURLWithPath: args[1]), dst = URL(fileURLWithPath: args[2])
try? FileManager.default.removeItem(at: dst)
let asset = AVURLAsset(url: src)
let sema = DispatchSemaphore(value: 0)
Task {
    do {
        guard let track = try await asset.loadTracks(withMediaType: .video).first else { fatalError("no video track") }
        let size = try await track.load(.naturalSize).applying(try await track.load(.preferredTransform))
        let w = Int(abs(size.width)), h = Int(abs(size.height))
        let maxSeconds = 4.97
        let reader = try AVAssetReader(asset: asset)
        reader.timeRange = CMTimeRange(start: .zero, duration: CMTime(seconds: maxSeconds, preferredTimescale: 600))
        let out = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        reader.add(out)
        let writer = try AVAssetWriter(outputURL: dst, fileType: .mov)
        let bitrate = w * h >= 720 * 1280 ? 640_000 : 320_000
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: w, AVVideoHeightKey: h,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: bitrate]])
        input.expectsMediaDataInRealTime = false
        writer.add(input)
        reader.startReading(); writer.startWriting(); writer.startSession(atSourceTime: .zero)
        while let sample = out.copyNextSampleBuffer() {
            while !input.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 2_000_000) }
            input.append(sample)
        }
        input.markAsFinished()
        await writer.finishWriting()
        let bytes = (try FileManager.default.attributesOfItem(atPath: dst.path)[.size] as? Int) ?? 0
        print("encoded \(dst.lastPathComponent): \(w)x\(h), \(bytes / 1000) KB, no audio")
    } catch { print("encode failed: \(error)") }
    sema.signal()
}
sema.wait()
