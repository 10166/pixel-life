import CoreGraphics
import Foundation
import WorldCore

/// Make a short film from the route actually taken. Each shot is a sequence
/// of 5 Hz poses reconstructed by the expedition itself. No live world, save
/// slot or desktop capture is retained, even if the player starts over.
public struct LastLightFilm: PixelMovie, Sendable {
    private struct Take: Sendable {
        let title: String
        let words: String
        let frames: Int
        let poses: [LastLight]
    }
    private let shots: [Take]
    private let district: World?
    private var camera = LastLightCinema()
    private var dusk: Raster?
    public var sceneLengths: [Int] { shots.map(\.frames) }
    public var captions: [String] { shots.map(\.words) }

    public init?(_ record: LastLight, district: World? = nil) {
        guard let end = record.ending, record.rescued.count == 3,
              Set(record.rescued).count == 3, (0...100).contains(record.tuning) else { return nil }
        self.district = district
        var town = World.filmTown(record)
        var parts = [Take]()
        func take(_ seconds: Int, _ steps: Int, _ title: String, _ line: String) {
            var poses = [LastLight]()
            for i in 0...steps {
                if i != 0 { town.stepRadio() }
                if let signal = town.listening { poses.append(signal) }
            }
            parts.append(Take(title:title,words:line,frames:seconds*Int(FilmEncoder.rate),poses:poses))
        }
        func arrive(_ phase: LastLight.Phase) -> Bool {
            for _ in 0...200 {
                if town.listening?.phase == phase { return true }
                town.stepRadio()
            }
            return false
        }
        guard town.radio(.automatic) else { return nil }
        let origin = record.cause.map { $0.rawValue+"之后" } ?? "第七频段"
        take(4,LastLight.ringTicks-1,origin,"「"+record.caller+"，听得见吗？北门断电，六位邻居还没有回家。」")
        guard town.radio(.answer) else { return nil }
        for (i,site) in record.rescued.enumerated() {
            guard town.radio(.depart(site)) else { return nil }
            if i == 0 {
                let name = String(record.caller.prefix(10))
                take(3,25,"北门避难所",name+"背好行囊。牧羊犬已经等在雨里了。")
            }
            guard let route = town.listening else { return nil }
            for _ in 0..<max(0,route.travelTicks-route.age-10) { town.stepRadio() }
            take(3,17,site.rawValue,site.whisper)
            let received = record.heard.contains(site)
            if received { town.radio(.tune(route.frequency)) }
            guard arrive(.escort) else { return nil }
            let reply = received ? site.reply : "雨声盖过了电台。牧羊犬还是把大家带了回来。"
            take(4,33,received ? site.gift : "回家的路",reply)
            guard arrive(i == 2 ? .decision : .home) else { return nil }
        }
        take(4,20,"最后一度电","八个人都到了。窗外，雨就快停了。")
        guard town.radio(.finish(end)) else { return nil }
        take(6,LastLight.sunriseTicks+LastLight.restoreTicks-1,end.rawValue,end.story)
        guard parts.count == 10, parts.allSatisfy({ !$0.poses.isEmpty }),
              town.listening?.heard == record.heard else { return nil }
        shots = parts
    }

    public func pcm() -> [Int16] {
        var score = FilmSound(frames:sceneLengths.reduce(0,+))
        // A low open fifth in the rain. Leave space for the receiver to
        // answer. A different cadence carries the light or the boat home.
        let roots = [40,43,38,40,36,43,45,40,35,40]
        let figures = [[59,64],[66,67,62],[62,57],[64,71,67],[60,67],[67,69,64],
                       [69,64],[59,62,64],[54,59],[64,71,76,79]]
        var t = 0.0
        for (i,shot) in shots.enumerated() {
            let seconds = Double(shot.frames)/Double(FilmEncoder.rate)
            let pose = shot.poses[0]
            let pop = pose.target.map { pose.heard.contains($0) } ?? false
            score.note(roots[i],at:t,duration:seconds+1.2,gain:0.056,held:true)
            score.note(roots[i]+7,at:t+0.24,duration:seconds,gain:0.027,held:true)
            if i == 0 { score.place(Score.radio(reply:false),at:t+0.16,volume:0.82) }
            if pop { score.place(Score.radio(reply:true),at:t+0.04,volume:0.64) }
            if i < 9 {
                let rustle = Score.spell(.wind)
                for n in 0..<Int(seconds.rounded(.up)) {
                    score.place(rustle,at:t+Double(n)+0.09,volume:0.19)
                }
            }
            for (j,note) in figures[i].enumerated() {
                let offset = Double(j)*0.67+(pop || i == 0 ? 1.4 : 0.35)
                score.note(note,at:t+offset,duration:2.4,gain:0.068,held:false)
                score.note(note-12,at:t+offset+0.08,duration:1.8,gain:0.021,held:false)
            }
            if let end = pose.ending {
                if end == .lights {
                    score.place(Score.chime(.camp),at:t+3.2,volume:0.42)
                } else {
                    for onset in [1.3,2.8] {
                        score.note(47,at:t+onset,duration:1.3,gain:0.074,held:true)
                        score.note(54,at:t+onset,duration:1.4,gain:0.037,held:true)
                    }
                }
            }
            t += seconds
        }
        return score.pcm()
    }

    public mutating func draw(in g: CGContext, shot: Int, frame: Int) {
        guard shots.indices.contains(shot), (0..<shots[shot].frames).contains(frame) else { return }
        let part = shots[shot]
        let prior = shots.prefix(shot).reduce(0) { $0+$1.frames }
        let t = Double(frame)/Double(part.frames)
        // Leave a short hold on the station that survived the crisis.
        let sample: Double
        if shot == shots.count-1 {
            let dawn = Double(LastLight.sunriseTicks)
            sample = t < 0.6 ? t/0.6*dawn : dawn + min(1,(t-0.6)/0.3)*Double(LastLight.restoreTicks-1)
        } else { sample = t*Double(part.poses.count-1) }
        let signal = part.poses[Int(sample)]
        let time = Double(prior+frame)/Double(FilmEncoder.rate)
        let paper: Ink = 0xffefce, warm: Ink = 0xffbb63, green: Ink = 0xa4c8b0
        let night: Ink = 0x0c1b1d
        let home = LastLight.shelter
        let center = shot == 0 ? home-Int(25*(1-t)*(1-t)) : nil
        let rect = CGRect(x:-84,y:164,width:LastLightCinema.width*4,height:LastLightCinema.height*4)
        let image = camera.frame(signal,time:time,fraction:sample-Double(Int(sample)),center:center,town:district)
        g.interpolationQuality = .none
        g.paintRect(night,x:0,y:0,w:1536,h:864)
        g.draw(image.image(),in:rect)
        if signal.ending != nil && frame < 26 {
            if dusk == nil, let previous = shots[8].poses.last {
                var sunset = LastLightCinema()
                dusk = sunset.frame(previous,time:time,town:district)
            }
            if let dusk {
                g.saveGState()
                g.setAlpha(1-Double(frame)/26)
                g.draw(dusk.image(),in:rect)
                g.restoreGState()
            }
        }
        if shot == 0 && frame < 18 {
            g.saveGState()
            g.setAlpha(1-Double(frame)/18)
            g.paintRect(night,x:0,y:164,w:1536,h:592)
            g.restoreGState()
        }
        g.letter("余 灯",x:56,y:792,size:53,color:paper,face:"SongtiSC-Bold")
        g.paintRect(0x405951,x:207,y:789,w:2,h:38)
        g.letter(signal.region.locality+"　·　"+signal.dayLabel,
                 x:241,y:798,size:28,color:green,face:"PingFangSC-Regular")
        for i in 0..<32 {
            let p = (prior+frame)/3
            let height = 4+fleck(i+p)%32
            g.paintRect(i%7 == 0 || i == p%32 ? warm : 0x638378,x:1087+i*6,y:812-height/2,w:3,h:height)
        }
        g.letter("NORTH  15",x:1477,y:800,size:30,color:warm,face:"Menlo-Bold",right:true)
        let caption = signal.restoring ? "北门复明 · "+(district?.era.title ?? "重建河湾") : part.title
        g.letter(caption,x:55,y:98,size:34,color:warm)
        g.letter(part.words,x:52,y:37,size:35,color:paper,face:"SongtiSC-Bold")
        g.letter("一寸文明   /   PIXEL LIFE",x:1477,y:103,size:23,color:green,face:"PingFangSC-Regular",right:true)
        let total = sceneLengths.reduce(0,+)
        let progress = (prior+frame+1)*1536/total
        g.paintRect(0x334637,x:0,y:160,w:1536,h:4)
        g.paintRect(warm,x:0,y:160,w:progress,h:4)
    }
}
