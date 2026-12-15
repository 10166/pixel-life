import Foundation
import WorldCore

/// Only the game's own synthesised notes and short, mono Score cues enter
/// a film. There is no connection to a music player, microphone or audio tap.
public struct FilmSound {
    private var samples: [Double]

    public init(frames: Int) {
        samples = [Double](repeating:0,count:max(0,min(24*180,frames))*FilmEncoder.samplesPerFrame)
    }

    public mutating func note(_ midi: Int, at start: Double, duration: Double, gain: Double, held: Bool) {
        guard start.isFinite, duration.isFinite, gain.isFinite, start>=0, start<180, (1...127).contains(midi), duration>0, duration<180, abs(gain)<=2 else { return }
        let pitch = 440*pow(2,Double(midi-69)/12)
        let rate = Double(Score.rate)
        let offset = Int(start*rate)
        let count = min(Int(duration*rate),samples.count-offset)
        guard count>0 else { return }
        for i in 0..<count {
            let t = Double(i)/rate
            let phase = t*2*Double.pi*pitch
            let envelope = held ? sin(.pi*Double(i)/Double(count)) : min(1,t*95)*exp(-t*2.9)
            let ring = held ? 0.28*sin(phase*1.003) : 0.24*sin(2.01*phase)*exp(-t*6)
            samples[offset+i] += gain*envelope*(sin(phase)+ring)
        }
    }

    public mutating func place(_ wav: Data, at start: Double, volume: Double) {
        guard start.isFinite, volume.isFinite, start>=0, start<180, abs(volume)<=2 else { return }
        let offset = Int(start*Double(Score.rate))
        let count = min((wav.count-44)/2,samples.count-offset)
        guard count>0 else { return }
        wav.withUnsafeBytes { bytes in
            for i in 0..<count {
                let sample = bytes.loadUnaligned(fromByteOffset:44+i*2,as:Int16.self)
                samples[offset+i] += Double(Int16(littleEndian:sample))*volume/32768
            }
        }
    }

    public func pcm() -> [Int16] {
        let peak = samples.reduce(0.0) { max($0,abs($1)) }
        let gain = min(1.4,0.82/max(0.001,peak))
        return samples.enumerated().map { index, sample in
            let tail = min(1,Double(samples.count-index)/Double(Score.rate))
            return Int16(sample*32767*gain*tail).littleEndian
        }
    }
}
