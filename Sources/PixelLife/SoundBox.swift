import AppKit
import AVFAudio
import WorldCore

/// Detect onsets against the recent loudness of the user-selected track.
/// Decay is in seconds, so switching from 24 to 6 fps does not change the beat.
struct EnergyFollower {
    private var floor = 0.15
    private var level = 0.0
    private var previous = 0.0

    mutating func sample(dB: Double, at time: Double) -> Double {
        let dt = previous == 0 ? 1.0/15 : max(0,min(1,time-previous))
        previous = time
        let energy = dB.isFinite ? pow(10,min(0,dB)/20) : 0
        floor += (energy-floor)*(1-exp(-dt/1.3))
        // Relative transients make quieter passages playable as well. Leave
        // a floor under the gain so a silent room or dither won't trigger it.
        let gain = 1/max(0.035,floor*0.8)
        let accent = energy > 0.012 ? min(1,(energy-floor)*gain) : 0
        level = max(level*exp(-dt/0.25),accent)
        return level
    }
}

@MainActor
final class SoundBox {
    private var effects: AVAudioPlayer?
    private var music: AVAudioPlayer?
    private var follower = EnergyFollower()
    private var source: (any RhythmSource)?
    private var meter: RhythmMeter?
    private var lastBuffer = 0.0
    private(set) var rhythm: RhythmState = .off
    var changed: (() -> Void)?
    private(set) var title: String = ""
    var isPlaying: Bool { music?.isPlaying == true }
    func play(_ data: Data) {
        effects?.stop()
        effects = try? AVAudioPlayer(data:data)
        effects?.volume = 0.56
        effects?.play()
    }
    func chime(_ era: Era, alternative: Bool) { play(Score.chime(era,alternative:alternative)) }
    func spell(_ spell: Spell) { play(Score.spell(spell)) }
    func stopEffects() { effects?.stop(); effects = nil }
    func startRhythm(_ connection: any RhythmSource) {
        stopMusic()
        let meter = RhythmMeter()
        source = connection
        self.meter = meter
        rhythm = .requesting
        changed?()
        connection.start(meter) { [weak self,weak meter] state in
            // A cancelled system prompt can return after a new session began.
            guard let self, let meter, self.meter === meter else { return }
            if state == .active {
                self.rhythm = .active
                self.lastBuffer = ProcessInfo.processInfo.systemUptime
                self.changed?()
            } else {
                self.stopRhythm(state)
            }
        }
    }
    func stopRhythm(_ state: RhythmState = .off) {
        guard source != nil || rhythm != state else { return }
        let old = source
        meter?.cancel()
        meter = nil
        source = nil
        rhythm = state
        follower = EnergyFollower()
        old?.stop()
        changed?()
    }
    func stopMusic() {
        stopRhythm()
        let hasTrack = music != nil
        music?.stop()
        music = nil
        title = ""
        follower = EnergyFollower()
        if hasTrack { changed?() }
    }
    func stop() { stopEffects(); stopMusic() }
    func chooseMusic() throws {
        let panel = NSOpenPanel()
        panel.message = "播放一首本地音乐，居民会跟着节拍跳舞"
        panel.allowedContentTypes = [.audio]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        stopMusic()
        let player = try AVAudioPlayer(contentsOf:url)
        player.isMeteringEnabled = true
        player.volume = 0.65
        guard player.play() else { throw CocoaError(.fileReadCorruptFile) }
        title = url.deletingPathExtension().lastPathComponent
        music = player
        changed?()
    }
    func beat(at time: Double = ProcessInfo.processInfo.systemUptime) -> Double {
        if let meter, rhythm == .active {
            let power = meter.read()
            if power != nil { lastBuffer = time }
            if time-lastBuffer > 10 { stopRhythm(.noSignal); return 0 }
            return follower.sample(dB:power ?? -160,at:time)
        }
        guard let music else { return 0 }
        guard music.isPlaying else { stopMusic(); return 0 }
        music.updateMeters()
        let power = (0..<max(1,music.numberOfChannels))
            .map { Double(music.averagePower(forChannel:$0)) }.max() ?? -160
        return follower.sample(dB:power,at:time)
    }
}
