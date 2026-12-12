// Route K: joins trimmed segments into one rep (VIDEO_PRODUCTION.md step 5), video only, no re-encode.
// usage: swift Tools/clipgen/join.swift <out.mp4> <seg.mp4> <start-s> <end-s> [<seg.mp4> <start-s> <end-s> ...]
import AVFoundation
import Foundation

let args = Array(CommandLine.arguments.dropFirst())
let dst = URL(fileURLWithPath: args[0])
try? FileManager.default.removeItem(at: dst)
let sema = DispatchSemaphore(value: 0)
Task {
    do {
        let comp = AVMutableComposition()
        guard let track = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { fatalError() }
        var cursor = CMTime.zero
        var i = 1
        while i + 2 < args.count + 1 {
            let asset = AVURLAsset(url: URL(fileURLWithPath: args[i]))
            guard let src = try await asset.loadTracks(withMediaType: .video).first else { fatalError("no video in \(args[i])") }
            if cursor == .zero { track.preferredTransform = try await src.load(.preferredTransform) }
            let a = CMTime(seconds: Double(args[i + 1])!, preferredTimescale: 600)
            let b = CMTime(seconds: Double(args[i + 2])!, preferredTimescale: 600)
            try track.insertTimeRange(CMTimeRange(start: a, end: b), of: src, at: cursor)
            cursor = cursor + (b - a)
            i += 3
        }
        guard let export = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetPassthrough) else { fatalError() }
        export.outputURL = dst; export.outputFileType = .mp4
        await export.export()
        if let e = export.error { throw e }
        print(String(format: "joined %.2f s → %@", cursor.seconds, dst.path))
    } catch { print("join failed: \(error)"); exit(1) }
    sema.signal()
}
sema.wait()
