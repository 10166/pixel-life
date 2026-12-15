import AppKit
import SwiftUI
import WorldCore
import PixelArt

@MainActor final class Duet: ObservableObject {
    let epoch: Int
    let began: Double
    let previousBest: Int
    private(set) var song = ValleySong()
    @Published private(set) var cue = ValleySong().cue(at:0)
    private var last = -1
    var best: Int { max(previousBest,song.count) }
    var finished: Bool { cue.done }

    init(_ world: World, began: Double) {
        epoch = world.epoch
        self.began = began
        previousBest = (world.economy.chorus ?? 0).nonzeroBitCount
    }

    func advance(_ seconds: Double) -> Bool {
        let next = song.cue(at:seconds)
        if next != cue { cue = next }
        guard (1...3).contains(next.beat) else { return false }
        let index = next.bar*4+next.beat-1
        guard index > last else { return false }
        last = index
        // A late frame must not play a delayed cluster of missed beats.
        return seconds - (ValleySong.start + Double(index)*ValleySong.step) < 0.19
    }

    func hit(_ seconds: Double) -> Bool {
        let old = song.attempts
        let answered = song.tap(at:seconds)
        if song.attempts != old { cue = song.cue(at:seconds) }
        return answered
    }
}

extension Host {
    var canSing: Bool { world.disaster == nil && pendingImpact == nil && currentFlight?.action != .launch }

    func startDuet(at instant: Double? = nil) {
        guard canSing else { return }
        disarm()
        choosePage(.watch)
        frameTile(ValleySong.tile)
        streetMusic = StreetMusic()
        duet = Duet(world,began:instant ?? now)
    }

    func endDuet() {
        guard duet != nil else { return }
        duet = nil
        audio.stopEffects()
    }

    func respond(at instant: Double? = nil) {
        guard let duet, !duet.finished, section == .watch, world.epoch == duet.epoch, canSing else { return }
        if duet.hit((instant ?? now)-duet.began), prefs.sound && !prefs.quiet {
            audio.play(Score.knock(world.era,reply:true))
        }
    }

    /// Local window events only. Holding the space bar never answers a
    /// second bar. While the user reads the result the village resumes.
    func duetKey(_ event: NSEvent) -> Bool {
        guard let duet, !duet.finished, event.type == .keyDown, event.keyCode == 49,
              event.window === inspector, inspector?.isKeyWindow == true, section == .watch,
              event.modifierFlags.intersection([.command,.option,.control,.shift]).isEmpty else { return false }
        if !event.isARepeat { respond(at:event.timestamp) }
        return true
    }

    func updateDuet(_ scene: inout SceneInput, at instant: Double) {
        guard let duet else {
            // A learned pause returns to the windows every so often. Never
            // animate a second time over ceremonies or reduced motion.
            if world.economy.chorus != nil && world.era >= .electric && !scene.reduced && world.disaster == nil &&
                !prefs.quiet && !scene.launch && scene.ceremony == nil && scene.meeting == nil && scene.music == nil {
                let t = scene.time.truncatingRemainder(dividingBy:65)
                scene.chorus = t >= 9 && t < 9.32
            }
            return
        }
        guard canSing, duet.epoch == world.epoch, section == .watch else { endDuet(); return }
        guard !duet.finished else { return }
        let seconds = instant-duet.began
        if duet.advance(seconds), prefs.sound && !prefs.quiet {
            audio.play(Score.knock(world.era,reply:false))
        }
        if duet.finished {
            if world.answer(duet.song) { persist() }
            return
        }
        if !prefs.quiet { scene.valleySong(world,at:seconds,replies:duet.song.answers,lastHit:duet.song.lastReply) }
    }
}

struct RhythmBoard: View {
    @ObservedObject var host: Host
    @ObservedObject var duet: Duet

    private var cue: ValleySong.Cue { duet.cue }
    private var answer: Bool { cue.feedback == .answered }
    private var score: Int { duet.song.count }

    private var status: String {
        if cue.done {
            if score == 0 { return "再等半拍，让第四盏灯先亮起来。" }
            return host.world.era >= .electric ? "沿河的窗灯记住了你的节奏。" : "孩子们把你应的那一拍唱进了歌里。"
        }
        if cue.accepting { return "现在，轮到你了！" }
        switch cue.feedback {
        case .ready: return "听，守夜人来了。"
        case .listening: return ["","一","一　 二","一　 二　 三","等一等"][cue.beat]
        case .answered: return "听见了！"
        case .missed, .late: return "这次慢了一点。"
        case .early: return "早了一点，等下一轮。"
        }
    }

    private func lantern(_ i: Int) -> some View {
        let active = i == 4 ? cue.accepting || answer : cue.beat >= i
        let color: Color = i == 4 ? (answer ? .lagoon : .gold) : .lagoon
        let icon = i == 4 ? (answer ? "checkmark" : "hand.tap") : "music.note"
        return VStack(spacing:7) {
            Image(systemName:icon)
                .font(.system(size:19,weight:.semibold))
                .foregroundStyle(active ? Color.stage : i == 4 ? .gold : .paper.opacity(0.6))
                .frame(width:49,height:45)
                .background(active ? color : .white.opacity(0.06),in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).stroke(i == 4 ? Color.gold : .clear,lineWidth:1))
            Text(i == 4 ? "你" : String(i)).font(.system(size:12,weight:.semibold))
                .foregroundStyle(i == 4 ? Color.gold : .paper.opacity(0.78))
        }.accessibilityLabel(i == 4 ? "第四拍，轮到你" : "第 \(i) 拍")
    }

    var body: some View {
        HStack(spacing:28) {
            VStack(alignment:.leading,spacing:12) {
                HStack {
                    Label("少一拍的歌",systemImage:"music.note.list")
                        .font(.system(size:19,weight:.semibold,design:.serif))
                    Spacer()
                    ForEach(0..<3,id:\.self) { i in
                        let won = duet.song.answers & (1 << i) != 0
                        Image(systemName:won ? "star.fill" : "star")
                            .foregroundStyle(won ? Color.tangerine : .softPen.opacity(0.5))
                    }
                }
                Text(cue.done ? "接上了 \(score) / 3 拍　·　这一纪最好 \(duet.best) 拍" :
                        "守夜人敲三下，等第四盏灯亮起。\n按空格或点近景回应，每轮只算第一次。")
                    .lineSpacing(3).frame(height:41,alignment:.topLeading)
                HStack(spacing:10) {
                    if cue.done {
                        Button("再来一次") { host.startDuet() }
                            .buttonStyle(FlatButton(ink:.paper,paper:.script,x:18,y:10))
                        if score > 0, let event = host.world.journal.last(where:{ $0.epoch == host.world.epoch && $0.song != nil }) {
                            Button("回看最佳合奏") { host.reveal(event) }
                                .buttonStyle(FlatButton(ink:.script,border:.rule,y:10))
                        }
                    } else {
                        Button { host.respond() } label: {
                            Label("接一拍",systemImage:"hand.tap.fill").frame(width:83,height:21)
                        }.buttonStyle(FlatButton(ink:cue.accepting ? .stage : .paper,paper:cue.accepting ? .gold : .script,x:14,y:9))
                        Button { host.prefs.sound.toggle() } label: {
                            Label(host.prefs.quiet ? "工作中 · 静音" : host.prefs.sound ? "音效开" : "音效关",
                                  systemImage:host.prefs.sound && !host.prefs.quiet ? "speaker.wave.2" : "speaker.slash")
                        }.disabled(host.prefs.quiet).buttonStyle(FlatButton(ink:.script,border:.rule,y:9))
                    }
                }
            }.frame(width:340)
            VStack(spacing:14) {
                HStack(spacing:23) {
                    ForEach(1...4,id:\.self) { i in lantern(i) }
                }
                HStack(spacing:13) {
                    Text(cue.done ? "曲终" : "第 \(cue.bar+1) / 3 轮").foregroundStyle(Color.lagoon)
                    Text(status).foregroundStyle(cue.accepting ? Color.gold : .paper)
                }.font(.system(size:13,weight:.semibold))
            }
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(Color.stage,in:RoundedRectangle(cornerRadius:12))
        }.padding(.horizontal,27).padding(.vertical,19)
    }
}
