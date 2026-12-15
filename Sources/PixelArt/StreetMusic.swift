import Foundation
import WorldCore

/// A musical gathering belongs to presentation time. A song neither gives
/// resources nor takes the drummer out of the simulation's labour force.
public struct Concert: Equatable, Sendable {
    public let player, tile, count: Int
    public let progress, sinceHit: Double
    public let dancers: [Int]

    public func instrument(_ era: Era) -> String {
        ["羊皮鼓","木琴","编钟","蒸汽鼓","电子琴","光弦琴"][era.rawValue]
    }

    public init(player: Int, tile: Int, count: Int, progress: Double, sinceHit: Double, dancers: [Int] = []) {
        self.player = player
        self.dancers = dancers
        self.tile = min(23,max(0,tile))
        self.count = max(0,count%128)
        self.progress = progress.isFinite ? max(0,min(1,progress)) : 0
        self.sinceHit = sinceHit.isFinite ? max(0,min(9,sinceHit)) : 9
    }

    var ease: Double { progress*progress*(3-2*progress) }
    var attack: Double { max(0,1-sinceHit/0.28) }

    func center(_ width: Int) -> Int {
        max(36,min(width-37,Corridor(width:width).center(tile)))
    }
    func position(_ original: Int, width: Int) -> Int {
        let step = ease*Double(center(width)-6-original)
        return original+Int(step.rounded())
    }
}

public struct StreetMusic: Sendable {
    private var epoch = 0
    private var dancers: [Int] = []
    private var player = -1, site = 0, count = 0
    private var lastHit = 10.0, progress = 0.0, previous = 0.0
    public init() {}

    public mutating func advance(_ world: World, seconds: Double, energy: Double, allowed: Bool) -> Concert? {
        guard allowed,world.disaster == nil,!world.people.isEmpty else {
            if player != -1 || previous != 0 || lastHit < 2 { self = StreetMusic() }
            return nil
        }
        let dt = seconds.isFinite ? max(0,min(0.5,seconds)) : 0
        let level = energy.isFinite ? min(1,max(0,energy)) : 0
        if player != -1 && (epoch != world.epoch || !world.people.indices.contains(player) ||
                            world.people[player].job == .hide || world.tiles[site].fire > 0) {
            self = StreetMusic()
        }
        lastHit = min(10,lastHit+dt)
        // A single click will not start a whole concert. Wait for another
        // onset within two seconds and keep a short rest between drum strokes.
        if level > 0.24 && level > previous+0.08 && lastHit > 0.16 {
            if player == -1 && lastHit < 2 {
                site = world.era == .camp ? world.economy.campTile : 12
                let center = World.center(site)
                guard world.tiles[site].fire == 0,
                      let nearest = world.people.filter({ !$0.child && $0.job != .hide }).min(by:{
                          abs($0.x-center) < abs($1.x-center)
                      }) else { self = StreetMusic(); return nil }
                player = nearest.id
                // Keep the same partners for this song, including while their
                // underlying jobs continue on the world clock.
                let audience = world.people.filter { $0.id != player && $0.job != .hide }
                    .sorted { abs($0.x-center) < abs($1.x-center) }.prefix(2)
                dancers = audience.sorted { $0.x < $1.x }.map(\.id)
                epoch = world.epoch
            }
            count = (count+1)%128
            lastHit = 0
        }
        previous = level
        guard player != -1 else { return nil }
        progress = max(0,min(1,progress + (lastHit < 2.3 ? dt : -dt)/1.45))
        if progress == 0 && lastHit >= 2.3 { self = StreetMusic(); return nil }
        return Concert(player:player,tile:site,count:count,progress:progress,sinceHit:lastHit,dancers:dancers)
    }
}

extension Raster {
    /// Instrument silhouettes evolve separately from the clothing. The player
    /// stands at x=24. Lamps travel out along the wire on alternating beats.
    public static func instrument(_ era: Era, music m: Concert) -> Raster {
        var r = Raster(width:61,height:34)
        let strong = m.attack > 0.42
        let alt = m.count%2
        let accent: Ink = [P.flame,P.honey,P.coral,P.lamp,P.aqua,P.pink][era.rawValue]
        let beam: Ink = era <= .kingdom ? P.wood : (era == .steam ? P.slate : P.pale)
        let lift = Int(5*(1-m.attack))
        let rise = Int(26*m.ease)
        for x in [2,58] {
            r.rect(x,0,2,rise,beam)
            r.rect(x-1,rise,4,1,P.edge)
            r.rect(x,rise+1,2,1,accent)
        }
        guard m.progress > 0.35 else { return r }
        for i in 0...56 {
            let x = i+2
            let y = rise-(i*(56-i)/210)
            r.dot(x,y,P.edge)
            if i%6 == 4 {
                let n = i/6
                let bright = strong && (n+alt)%2 == 0
                r.rect(x,y-2,1,2,beam)
                let color: Ink = bright ? P.lamp : (n%2 == 0 ? accent : P.gold)
                r.rect(x-1,y-3,3,2,color)
                r.dot(x,y-4,bright ? P.snow : color)
            }
        }
        guard m.progress > 0.67 else { return r }
        switch era {
        case .camp:
            r.line(29,0,36,8,P.bark)
            r.line(36,0,29,8,P.bark)
            r.box(28,3,10,7,P.cedar,P.edge)
            r.rect(27,8,12,2,P.canvas)
            r.rect(28,9,10,1,strong ? P.snow : P.honey)
            for i in 0...2 {
                let x = 29+i*3
                r.line(x,7,x+1,4,P.canvas)
                r.line(x+1,4,x+2,7,P.wood)
            }
            r.line(26,7,31+alt*3,10+lift,P.iron)
            r.dot(31+alt*3,10+lift,P.honey)
        case .village:
            r.rect(27,5,19,2,P.wood)
            for i in 0..<6 {
                let x = 28+i*3, y = 7+i%3
                r.rect(x,2+i/2,2,y-2-i/2,P.cedar)
                r.rect(x,y,3,1,strong && i%2 == alt ? P.snow : P.honey)
                r.dot(x,y-1,P.canvas)
            }
            r.rect(27,0,2,5,P.bark)
            r.rect(44,0,2,5,P.bark)
            r.line(26,6,30+alt*5,9+lift,P.bark)
            r.rect(29+alt*5,9+lift,3,2,P.gold)
        case .kingdom:
            for x in [29,47] {
                r.rect(x,0,2,15,P.brick)
                r.rect(x-1,0,4,2,P.gold)
                r.rect(x-1,14,4,2,P.coral)
            }
            r.rect(28,13,22,2,P.bark)
            r.rect(29,15,19,1,P.gold)
            for i in 0..<3 {
                let x = 33+i*5 + (strong && i == alt ? 1 : 0), y = 6+i
                r.rect(33+i*5,11,1,2,P.honey)
                r.rect(x-1,y,3,12-y,P.gold)
                r.rect(x-2,y,5,1,strong && i == alt ? P.snow : P.canvas)
                r.dot(x,y-1,P.cedar)
            }
            r.line(26,5,31,6+lift,P.wood)
            r.rect(31,6+lift,2,2,P.coral)
        case .steam:
            r.box(28,0,18,4,P.slate,P.dark)
            for i in 0..<4 {
                let x = 33+i*4, y = 9+(i*3)%8
                r.rect(x,4,3,y-4,P.cedar)
                r.rect(x,5,1,y-5,P.gold)
                r.rect(x-1,y-1,5,2,P.iron)
                if strong && i%2 == alt {
                    r.rect(x,y+1,3,2,P.snow)
                    r.rect(x+2,y+3,2,1,P.pale)
                }
            }
            r.box(28,2,11,8,P.brick,P.dark)
            r.rect(29,8,9,1,P.pale)
            r.rect(30,3,7,3,strong ? P.fire : P.wood)
            r.line(25,7,30,10+lift,P.iron)
            r.rect(30,10+lift,4,2,P.slate)
        case .electric:
            r.line(29,0,40,6,P.iron)
            r.line(40,0,29,6,P.iron)
            r.box(26,6,18,4,P.slate,P.edge)
            r.rect(27,7,16,2,P.ice)
            for i in 0..<7 { r.dot(28+i*2,8,P.edge) }
            r.rect(28+alt*4,7,2,1,strong ? P.pink : P.aqua)
            r.box(45,0,9,12,P.slate,P.dark)
            r.box(46,1,7,6,P.dark,strong ? P.aqua : P.iron)
            r.rect(48,3,3,2,strong ? P.signal : P.slate)
            r.rect(47,9,5,1,P.pink)
            for i in 0..<5 {
                r.rect(29+i*3,11,2,1+Int(m.attack*Double(2+(i+m.count)%4)),i%2 == alt ? P.signal : P.neon)
            }
        case .orbital:
            r.rect(29,0,18,1,P.plum)
            r.rect(32,1,12,1,P.signal)
            r.rect(30,4,16,2,P.pale)
            r.rect(28,5,20,1,P.ice)
            for i in 0...4 {
                let x = 29+i*4
                let y = 9+(i > 2 ? 4-i : i)*2 + (strong && i%2 == alt ? 3 : 0)
                r.rect(x,6,1,y-6,i%2 == 0 ? P.neon : P.signal)
                r.rect(x-1,y,3,2,P.ice)
                r.rect(x,y-1,1,4,i%2 == alt ? P.pink : P.aqua)
            }
            r.rect(49,6+lift,3,3,P.neon)
            r.dot(50,7+lift,P.snow)
        }
        if m.sinceHit < 0.65 {
            let x = 10+Int(m.sinceHit*6)+alt*2
            let y = 5+Int(m.sinceHit*14)
            r.rect(x,y,3,2,accent)
            r.rect(x+2,y+2,1,4,accent)
            r.rect(x+3,y+4,2,1,accent)
        }
        return r
    }
}

extension SceneInput {
    /// The fourth stroke is completely silent unless someone answered it.
    /// During live play use the actual key-down time, on replay quantise it
    /// onto the same beat. No workers or jobs are changed by the staging.
    public mutating func valleySong(_ world: World, at seconds: Double, replies: UInt8, lastHit: Double? = nil) {
        guard seconds.isFinite, world.disaster == nil, !reduced else { return }
        let center = World.center(ValleySong.tile)
        guard let drummer = world.people.first(where: { $0.job == .watch && !$0.child }) ??
            world.people.first(where: { !$0.child }) ?? world.people.first else { return }
        var partner: (id:Int, distance:Double)?
        var other: (id:Int, distance:Double)?
        for p in world.people where p.id != drummer.id && p.job != .hide {
            let distance = abs(p.x-center)+(p.child ? 0 : 1)
            if distance < (partner?.distance ?? 3) { other = partner; partner = (p.id,distance) }
            else if distance < (other?.distance ?? 3) { other = (p.id,distance) }
        }
        var stroke = -10.0, count = 0, reply = false
        for i in 0..<12 {
            let fourth = i%4 == 3
            if fourth && replies & (1 << (i/4)) == 0 { continue }
            var t = ValleySong.start+Double(i)*ValleySong.step
            if fourth, let lastHit, abs(lastHit-t) <= ValleySong.tolerance+1e-8 { t = lastHit }
            if seconds < t { break }
            count += 1
            stroke = t
            reply = fourth
        }
        let age = max(0,seconds-stroke)
        let progress = min(1,max(0,seconds/0.68))
        meeting = nil
        ceremony = nil
        vignette = nil
        beat = max(0,1-age/0.36)
        chorus = reply && age < 0.32
        music = Concert(player:drummer.id,tile:ValleySong.tile,count:count,progress:progress,
                        sinceHit:age,dancers:[partner?.id,other?.id].compactMap { $0 })
        if reply && age < 0.5 {
            bell = BellPulse(at:center,age:age,orbital:world.era == .orbital)
        } else { bell = nil }
    }
}
