import Foundation
import WorldCore

/// The same point is used by the desktop SKScene, ground effects and memory lens.
/// It includes the lateral setback of a tower built next to an existing house.
public struct LightningAnchor: Equatable, Sendable {
    public let x, y, width: Int
    public var fraction: Double { Double(x)/Double(width) }
    public init(_ world: World, width: Int, tile: Int) {
        self.width = width
        let path = Corridor(width:width)
        if world.economy.protected && world.disaster == nil {
            let id = world.conductorTile
            let space = min(45,width/24/2-2)
            x = path.center(id) + (world.tiles[id].site != nil ? space : 0)
            y = [28,32,37,38,39,39][world.era.rawValue]
        } else {
            x = path.center(tile)
            y = 8
        }
    }
}

public struct CeremonyFrame: Sendable {
    public let event: Ceremony
    public let age: Double
    public let tile: Int
    public init(_ event: Ceremony, age: Double, tile: Int = 3) {
        self.event = event
        self.age = age
        self.tile = min(23,max(0,tile))
    }
    public var active: Bool { age >= 0 && age < 7.8 }

    public func actor(in world: World) -> Int? {
        guard active, world.disaster == nil else { return nil }
        switch event {
        case .homecoming: return world.people.first(where:{ $0.child })?.id ?? world.people.first?.id
        case .custom: return world.tiles[tile].custom?.celebrant(in:world)?.id
        case .ribbon: return world.people.first(where: \.child)?.id
        case .reception: return world.listener?.id
        case .firstStar: return world.people.first(where:{ $0.child && $0.job == .observe })?.id ?? world.people.first(where:\.child)?.id
        case .forecast, .grid: return nil
        }
    }

    // A stall at either end of a narrow display opens inwards. The nearest
    // ground marker stays directly on the original plot.
    func fairCenter(width: Int) -> Int {
        max(26,min(width-39,Corridor(width:width).center(tile)))
    }

    /// Layout, drawing and hit testing agree even when the actor walks away
    /// from their ordinary working position during a scene.
    func position(width: Int, reduced: Bool) -> Int? {
        let t = reduced ? 4.7 : age
        let path = Corridor(width:width)
        switch event {
        case .ribbon:
            let approach = min(1,t/2.35)
            let retreat = min(1,max(0,(t-5.25)/2.55))
            return path.center(3) + 8 + Int(Double(min(44,width/48))*(1-approach+retreat))
        case .homecoming:
            let approach = min(1,max(0,min(t,7.8-t)/1.35))
            return gatheringCenter(width:width)-6-Int(Double(min(31,width/45))*(1-approach))
        case .custom:
            let outside = max(0,1-t/1.5) + max(0,(t-5.9)/1.9)
            let center = fairCenter(width:width)
            let dx = 12 + Int(Double(min(30,max(0,center-22)))*outside)
            return center-dx
        case .firstStar:
            let step = Int(9*max(0,1-t/1.5))
            return Int((World.center(tile)+0.032)*Double(width))-step
        case .reception:
            let walk = max(0,1-t/1.65) + max(0,(t-6.05)/1.75)
            return path.center(World.launchTile) - 16 - Int(Double(min(27,width/70))*walk)
        default: return nil
        }
    }
}

extension Raster {
    mutating func ceremony(_ ceremony: CeremonyFrame, world: World, input: SceneInput, weather: Weather) {
        guard ceremony.active, world.disaster == nil else { return }
        let t = input.reduced ? 4.7 : ceremony.age
        let phase = Int(10*t)
        let path = Corridor(width:width)
        switch ceremony.event {
        case .homecoming:
            hometown(ceremony,world:world,input:input,weather:weather,t:t)
        case .ribbon:
            let u = path.center(3)
            let child = world.people.first { $0.child }
            let light = Sunlight(hour:input.uniformNoon ? 12 : input.light.local(at:Double(u)/Double(width)),
                                 weather:weather)
            let x = ceremony.position(width:width,reduced:input.reduced) ?? u+8
            let walking = t < 2.35 || t >= 5.25
            let posture: Pose = input.reduced ? .idle : (walking ? .walking : .looking)
            let person = Raster.person(era:world.era,pose:posture,phase:phase,job:.play,
                                       variant:child?.id ?? 5,child:true,close:input.closeUp,night:light.lit,homeland:world.homeland)
            place(person,x,5,light,flip:t < 5.25)
            if t < 3.3 {
                let lift = Int(min(1,max(0,(t-2.36)*1.24))*4)
                let q = x-4-lift
                rect(q,9+lift,3,2,P.coral)
                line(q,10+lift,q-3,8+lift+phase%2,0xef342e)
                line(q,9+lift,q+2,5+lift,0xff7853)
            } else {
                let breeze = phase%6/2
                rect(u-3,12,6,2,0xff4944)
                rect(u-2,13,2,1,0xffb16b)
                line(u+1,12,u+5+breeze,8,0xf8543d)
                line(u+1,12,u+3+breeze,7,0xff3239)
                for j in 0...3 {
                    let dt = (phase+j*4)%16
                    let v = u+4+Int(cos(t*2.2+Double(j*3))*Double(dt))
                    if t < 5.8 { dot(v,16+dt,P.honey) }
                }
            }
        case .custom:
            festival(ceremony,world:world,input:input,weather:weather,time:t)
        case .reception:
            receive(ceremony,world:world,input:input,weather:weather,t:t)
        case .forecast:
            let x = path.center(World.launchTile)-min(34,width/60)
            let q = x+Int((t-3)*5)
            rect(q-6,36,13,1,0x9bcbe1)
            rect(q-6,35,4,3,P.blue)
            rect(q+3,35,4,3,P.blue)
            box(q-2,34,5,5,P.ice,P.slate)
            dot(q,36,phase%8 < 3 ? P.coral : P.gold)
            for j in 0..<3 {
                let age = (phase+j*5)%15
                let w = 2+age/2
                let y = 32-age
                line(q-w,y,q,y-2,j%2 == 0 ? P.aqua : P.ice)
                line(q,y-2,q+w,y,j%2 == 0 ? P.aqua : P.ice)
            }
        case .firstStar:
            firstSighting(ceremony,world:world,input:input,weather:weather,t:t)
        case .grid:
            break
        }
    }
}

extension Raster {
    /// Two glints, one small hand. Keep both wing tips below the upper
    /// boundary even on the smallest band. The observer stands at the
    /// eastern edge of the camp, where the new household actually arrived.
    private mutating func firstSighting(_ cue: CeremonyFrame, world: World, input: SceneInput,
                                      weather: Weather, t: Double) {
        guard let id = cue.actor(in:world),let child = cue.position(width:width,reduced:input.reduced) else { return }
        let observer = world.people[id]
        let east = Int((World.center(cue.tile)+0.032)*Double(width))
        let n = Int(t*10)
        var light = Sunlight(hour:input.uniformNoon ? 12 : input.light.local(at:Double(child)/Double(width)),weather:weather)
        light.day = max(light.day,147)
        let foot = Self.person(era:.camp,pose:t<1.5 ? .walking : .looking,phase:n,job:.watch,
                               variant:id,child:true,close:input.closeUp,night:light.lit,stage:observer.stage,homeland:world.homeland)
        let rise = min(1,max(0,(t-1.6)/0.62))
        let hand = rise*min(1,max(0,(7.1-t)/0.65))
        let glow = (t >= 2.2 && t < 2.62) || (t >= 3.18 && t < 3.6)
        // The last fire to be lit on this side of the tent.
        let fire = east-19
        rect(fire-3,5,8,2,light.color(P.wood))
        rect(fire-2,7,6,2,0xe0613c)
        rect(fire-1,8,4,2+n%3,0xffad45)
        rect(fire,8,2,2+n%2,P.honey)
        if n%8 < 5 { dot(fire-1+n%3,13+n%4,0xffbd63) }
        place(foot,child,5,light)
        if hand > 0 {
            let y = 12+Int(hand*4)
            line(child+3,12,child+6,y-1,0xf2a856)
            line(child+5,y-1,child+6,y,P.canvas)
            if glow { dot(child+6,y+1,P.snow) }
        }
        let star = east+4+Int(t*5)
        let y = 33+Int(sin(t*0.41)*2)
        let wing: Ink = glow ? P.aqua : 0x588acf
        rect(star-8,y,17,1,P.ice)
        for side in [-1,1] {
            let x = star+side*6
            box(x-2,y-1,5,4,wing,0x365993)
            rect(x,y-1,1,4,P.ice)
        }
        box(star-2,y-2,5,6,0xd6e7ed,P.slate)
        rect(star-1,y-1,3,3,glow ? P.snow : P.gold)
        if glow { rect(star-1,y+3,2,1,P.honey) }
        for beat in [2.2,3.18] {
            let k = (t-beat)/1.1
            if k < 0 || k > 1 { continue }
            let mid = star-Int(k*Double(star-east-8))
            let h = y-4-Int(k*11)
            let w = 1+Int(k*4)
            line(mid-w,h,mid,h-2,beat<3 ? P.aqua : P.honey)
            line(mid,h-2,mid+w,h,beat<3 ? P.aqua : P.honey)
        }
        if input.closeUp && input.resident == id { dot(child,24,P.honey) }
    }

    /// A mahogany receiver, bakelite dial and a length of wire. This scene
    /// happens as soon as the next civilization connects its first grid.
    fileprivate mutating func receive(_ cue: CeremonyFrame, world: World, input: SceneInput,
                                     weather: Weather, t: Double) {
        let u = Corridor(width:width).center(World.launchTile)
        let light = Sunlight(hour:input.uniformNoon ? 12 : input.light.local(at:Double(u)/Double(width)),
                             weather:weather)
        let phase = Int(t*10)
        let listening = t >= 1.8 && t < 6.1
        let wind = world.firstSignalWind == true
        let accent: Ink = wind ? 0x91efd9 : 0xffdf79

        // The tuning needle travels left to right, then locks onto the station.
        rect(u-11,5,3,6,light.color(P.wood))
        rect(u+8,5,3,6,light.color(P.wood))
        rect(u-13,10,26,2,light.color(P.cedar))
        box(u-10,12,20,11,light.color(P.wood),P.edge)
        rect(u-9,21,18,1,light.color(P.canvas))
        rect(u-9,13,18,7,light.color(P.cedar))
        blob(u-5,17,3,3,P.dark)
        for dx in [-7,-5,-3] { rect(u+dx,15,1,5,light.color(P.iron)) }
        box(u,16,9,5,listening ? accent : P.slate,P.dark)
        rect(u+1+min(5,Int(t*2.8)),17,1,3,P.coral)
        for dx in [1,6] { rect(u+dx,13,2,2,listening ? P.honey : P.pale) }
        line(u+6,23,u+12,30,light.color(P.pale))
        rect(u+11,29,3,2,listening ? P.honey : P.slate)
        if let person = world.listener, let x = cue.position(width:width,reduced:input.reduced) {
            let walk = !input.reduced && (t < 1.65 || t > 6.05)
            let pose: Pose = walk ? .walking : (t < 2.2 ? .working : .looking)
            let personStamp = Raster.person(era:world.era,pose:pose,phase:phase,job:.observe,variant:person.id,
                                            child:person.child,close:input.closeUp,night:light.lit,stage:person.stage,homeland:world.homeland)
            place(personStamp,x,5,light,flip:t > 6.05)
            if input.resident == person.id && input.closeUp {
                for i in 0...2 { rect(x-i,24+i,1+2*i,1,P.honey) }
            }
        }

        // A single satellite passes overhead. The antenna, rather than a
        // floating label, lights up on the two familiar notes.
        let q = u + Int((t-3.4)*10)
        rect(q-7,36,15,1,0xb9dbe4)
        for dx in [-7,3] {
            rect(q+dx,35,5,3,0x4b77b5)
            rect(q+dx,37,5,1,0x9bccea)
            dot(q+dx+2,36,P.ice)
        }
        box(q-2,34,5,5,P.ice,P.slate)
        dot(q,36,phase%7 < 3 ? P.coral : accent)
        if listening {
            for j in 0..<3 {
                let n = (phase+3*j)%10
                let px = q+(u+12-q)*n/10
                let py = 33-n/3
                rect(px-1,py,2,1,j == 0 ? P.snow : accent)
            }
            for j in 0...1 {
                let n = (phase+9*j)%18
                let x = u-6-j*7-n/4, y = 24+n/2
                if wind {
                    line(x-5,y,x+1,y,accent)
                    dot(x+2,y+1,accent)
                    rect(x,y+2,2,1,accent)
                    dot(x-4,y-2,0x57bab9)
                } else {
                    rect(x-1,y,3,2,accent)
                    rect(x+1,y,1,5,accent)
                    rect(x+1,y+4,3,1,accent)
                }
            }
        }
    }
}
