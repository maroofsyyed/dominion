import AVFoundation
import UIKit

/// The app's one map from moments to haptics and sounds (premium-experience "Haptics and sound map").
/// The voice is still the primary channel: haptics need the phone in hand or on a hard surface, and
/// sounds are short tones synthesised once at launch, so playing one costs nothing per frame.
@MainActor
final class Feedback {
    enum Moment {
        case cleanRep, fault, targetHit, bonusRep, restTenLeft, restOver, personalBest
        /// Taps on choices and toggles outside the workout.
        case selection
    }

    static let shared = Feedback()

    /// Settings → Haptics. On by default.
    static var hapticsKey: String { AppData.settingsKey("haptics") }
    static var hapticsOn: Bool {
        get { UserDefaults.standard.object(forKey: hapticsKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: hapticsKey) }
    }
    var hapticsOn: Bool { Self.hapticsOn }

    private let chime: AVAudioPlayer?
    private let tick: AVAudioPlayer?
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let notify = UINotificationFeedbackGenerator()
    private let select = UISelectionFeedbackGenerator()

    private init() {
        // A bright two-note chime (E6 then B6) and a short high tick, decaying quickly.
        chime = Self.player(Self.tones([(1318.5, 0, 0.45), (1975.5, 0.09, 0.5)], length: 0.6, volume: 0.35))
        tick = Self.player(Self.tones([(2093, 0, 0.06)], length: 0.08, volume: 0.25))
        chime?.prepareToPlay()
        tick?.prepareToPlay()
    }

    /// Call when a workout opens: builds the sounds (first use of `shared`) and wakes the haptic engine,
    /// so the first rep's frame doesn't pay for it.
    func prepare() {
        light.prepare()
        notify.prepare()
    }

    /// `soundOn` follows the coach's mute: a muted coach makes no sound at all.
    func play(_ moment: Moment, soundOn: Bool = true) {
        if hapticsOn {
            switch moment {
            case .cleanRep, .bonusRep: light.impactOccurred()
            case .fault: notify.notificationOccurred(.warning)
            case .targetHit, .restOver, .personalBest: notify.notificationOccurred(.success)
            case .restTenLeft: rigid.impactOccurred()
            case .selection: select.selectionChanged()
            }
        }
        guard soundOn else { return }
        switch moment {
        case .targetHit, .restOver: replay(chime)
        case .personalBest:
            replay(chime)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [chime] in chime?.currentTime = 0; chime?.play() }
        case .bonusRep: replay(tick)
        default: break
        }
    }

    private func replay(_ player: AVAudioPlayer?) {
        player?.currentTime = 0
        player?.play()
    }

    // MARK: - Synthesis

    private static func player(_ data: Data) -> AVAudioPlayer? {
        try? AVAudioPlayer(data: data, fileTypeHint: AVFileType.wav.rawValue)
    }

    /// Sine tones (frequency, start, decay time) mixed into a 16-bit mono WAV.
    private static func tones(_ notes: [(Double, Double, Double)], length: Double, volume: Double) -> Data {
        let rate = 44_100.0
        let count = Int(length * rate)
        var samples = [Int16](repeating: 0, count: count)
        for i in 0..<count {
            let t = Double(i) / rate
            var v = 0.0
            for (freq, start, decay) in notes where t >= start {
                let local = t - start
                let attack = min(1, local / 0.004)   // 4 ms attack, no click
                v += sin(2 * .pi * freq * local) * attack * exp(-local / (decay / 4))
            }
            samples[i] = Int16(max(-1, min(1, v * volume)) * Double(Int16.max))
        }
        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let bytes = count * 2
        data.append(contentsOf: Array("RIFF".utf8)); append(UInt32(36 + bytes))
        data.append(contentsOf: Array("WAVEfmt ".utf8)); append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
        append(UInt32(rate)); append(UInt32(rate) * 2); append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); append(UInt32(bytes))
        samples.forEach { append($0) }
        return data
    }
}
