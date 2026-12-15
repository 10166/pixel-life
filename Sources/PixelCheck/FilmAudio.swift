import Foundation
import WorldCore
import PixelArt

/// A small accompaniment around the actual two-tone calls from the game.
/// One timeline for music, rain, impact, transitions and picture (1,000
/// samples per frame). The desktop app never starts this soundtrack.
struct FilmAudio {
    static let samplesPerFrame = Score.rate / Int(Cinema.rate)
    private var mix = FilmSound(frames:Cinema.frameCount)

    init() {
        let roots = [40,45,47,42,40,45,47,52,35,45,40]
        let notes = [
            [64,66,71,76],[69,71,76,78],[66,71,73,76],[59,66,71,73],
            [64,71,76,78],[64,69,71,76],[66,71,73,78],[71,76,78,83],
            [47,54,59,66],[57,64,69,71],[59,64,71,76]
        ]
        var origin = 0.0
        for (i, shot) in Cinema.shots.enumerated() {
            let duration = Double(shot.frames)/Double(Cinema.rate)
            if let cue = shot.cue { mix.place(Score.chime(cue),at:origin+shot.beat,volume:0.82) }
            if i == 1 {
                mix.place(Score.spell(.rain),at:origin+0.08,volume:0.92)
                for n in 0..<6 { mix.place(Score.spell(.wind),at:origin+Double(n)*0.68,volume:0.36) }
            }
            if i == 7 {
                for n in 0..<4 {
                    mix.place(Score.spell(.wind),at:origin+1.0+Double(n)*0.22,volume:0.85)
                }
            }
            if i == 8 {
                mix.place(Score.spell(.wind),at:origin+0.55,volume:1.3)
                mix.place(Score.spell(.meteor),at:origin+1.18,volume:0.85)
            }
            let tail = i == Cinema.shots.count-1 ? -0.2 : 1.1
            if i != 8 {
                mix.note(roots[i],at:origin,duration:duration+tail,gain:0.042,held:true)
                mix.note(roots[i]+7,at:origin+0.23,duration:duration+tail-0.23,gain:0.018,held:true)
            }
            let steps = [0,2,1,3,2,1,0,1]
            for n in 0..<steps.count {
                let offset = Double(n)*duration/Double(steps.count)
                if (i == 8 && n > 0) || (i == 10 && n > 5) { break }
                if shot.cue != nil && abs(offset - shot.beat-0.25)<0.57 { continue }
                mix.note(notes[i][steps[n]],at:origin+offset+0.09,duration:2.2,
                     gain:n.isMultiple(of:2) ? 0.063 : 0.043,held:false)
            }
            origin += duration
        }
    }

    func pcm() -> [Int16] { mix.pcm() }
}
