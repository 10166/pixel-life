import Foundation
import WorldCore

/// Staging for read-only vignettes. Move an existing witness and the two
/// leading sheep instead of painting a duplicate of a visible villager.
/// These temporary poses are never applied to live coordinates or a save.
struct Witness: Sendable {
    enum Action { case pasture, channel, inspect, wire, find }
    let action: Action
    let actor: Int
    let tile: Int
    let time: Double

    init?(_ event: Entry, world: World, time: Double, reduced: Bool) {
        guard world.disaster == nil else { return nil }
        let job: Job
        var place = event.tile
        if event.ceremony == .ribbon && event.cast?.spell == .rain && world.era == .camp && !world.flock.isEmpty {
            action = .pasture
            place = 3
            job = .sheep
        } else if event.cast?.spell == .rain && (7...9).contains(event.tile) && event.era == .camp {
            action = .channel
            job = .food
        } else if event.cast?.spell == .bolt && event.ceremony == nil && !world.economy.protected &&
                    !world.tiles[place].ground.water && world.tiles[place].shield == 0 {
            action = .inspect
            job = .repair
        } else if event.project == .conductors || event.ceremony == .grid {
            action = .wire
            job = .work
        } else if event.kind == .discovery && event.ceremony == nil && world.relic?.tile == event.tile {
            action = .find
            job = .observe
        } else { return nil }
        guard let witness = world.people.first(where:{ !$0.child && $0.skill == job }) ??
                            world.people.first(where:{ !$0.child }) else { return nil }
        actor = witness.id
        tile = place
        let span = action == .pasture ? 11.0 : 8.0
        self.time = reduced ? 4.25 : time.truncatingRemainder(dividingBy:span)
    }
}

extension Raster {
    mutating func witness(_ scene: Witness, _ town: World,_ input: SceneInput,_ weather: Weather) {
        let route = Corridor(width:width)
        var x = route.center(scene.tile)
        if scene.action == .wire { x = LightningAnchor(town,width:width,tile:scene.tile).x }
        if scene.action == .find { x -= min(width/64,34) }
        guard input.intersects(x,margin:155),town.people.indices.contains(scene.actor) else { return }
        let person = town.people[scene.actor]
        let t = scene.time
        let k = Int(t*9)
        var tone = Sunlight(hour:input.uniformNoon ? 12 : input.light.local(at:Double(x)/Double(width)),weather:weather)
        tone.day = max(tone.day,140)
        func costume(_ pose: Pose, _ job: Job) -> Raster {
            Self.person(era:town.era,pose:pose,phase:k,job:job,variant:person.id,child:false,
                        close:input.closeUp,night:tone.lit,stage:person.stage,homeland:town.homeland)
        }
        let gold = tone.color(P.honey), wood = tone.color(P.wood), pale = tone.color(P.canvas)
        switch scene.action {
        case .pasture:
            for j in 0..<21 {
                let q = x-6-(j*13)%46
                let grown = min(1,max(0,(t-0.25-Double(j%5)*0.15)/0.84))
                line(q,4,q-1+j%3,4+Int(grown*Double(2+j%4)),j%3 == 1 ? 0xd9c34d : 0x97cd55)
            }
            for i in 0..<min(town.flock.count,2) {
                let progress = min(1,max(0,(t-Double(i)*0.35)/2.4))
                let pos = x-16-i*20-Int((1-progress)*(1-progress)*48)
                let feeding = progress == 1 && k%28 < 20
                let sheep = Self.sheep(phase:k+i*2,grazing:feeding,bell:i == 0)
                place(sheep,pos,5+(progress<1 && k%5 == i ? 1 : 0),tone)
            }
            let q = x-55-Int(45*max(0,1-t/3))
            place(costume(t<3 ? .walking : .idle,.sheep),q,5,tone)

        case .channel:
            // A measuring stick gains wet marks while the first row
            // of blue water works its way down the bank.
            let length = Int(66*min(1,max(0,(t-0.25)/3.2)))
            let rise = Int(min(5,t*1.9))
            rect(x-34,4,68,2,0x795a3b)
            rect(x-33,4,length,2,0x439db4)
            for j in 0..<length where (j-k%11)%11 == 0 { dot(x-33+j,5,P.ice) }
            rect(x-2,5,3,18,wood)
            for j in stride(from:7,to:22,by:3) { rect(x-2,j,4,1,j==16 ? P.coral : pale) }
            rect(x,5,2,rise,0x63bdd1)
            let q = x+14+Int(27*max(0,1-t/1.9))
            place(costume(t<1.9 ? .walking : .working,.learn),q,5,tone,flip:true)
            for j in 0..<8 {
                let edge = x-33+j*8
                if j*8 >= length { break }
                let growth = Int(max(0,min(4,t-Double(j)/4)))
                line(edge,6,edge+1,6+growth,0x7bb84f)
                if growth > 2 { rect(edge-2,8,2,1,0xbedf71) }
            }

        case .inspect:
            let walk = min(1,max(0,(t-0.8)/1.36))
            let q = x-15-Int(33*(1-walk))
            if t > 0.18 {
                rect(x-7,5,17,2,0x503e3d)
                for j in 0..<10 {
                    let m = (k*2+j*5)%29
                    if Double(m)>t*15 || t>5 { continue }
                    let dx = x+Int(sin(t*1.9+Double(j))*3)+j%4-1
                    let cloud: Ink = m < 8 ? 0xff994f : (m<16 ? 0x78696c : 0x9d9182)
                    blob(dx,7+m,1+(j%2),1+(m/16),cloud)
                }
            }
            place(costume(t<0.8 ? .looking : (walk<1 ? .walking : .working),.repair),q,5,tone)
            if t>2.45 {
                rect(x-7,7,2,8,wood)
                for j in 0..<3 where t > 2.45+Double(j)*0.43 { rect(x-5,14-j*2,3+j,1,j==1 ? P.coral : gold) }
                let stone = x-4+Int(sin(t*3))
                dot(stone,7,gold)
            }

        case .wire:
            let anchor = LightningAnchor(town,width:width,tile:scene.tile)
            let copper: Ink = 0xe2a262
            let q = x-16-Int(23*max(0,1-t/1.43))
            place(costume(t<1.43 ? .walking : .working,.repair),q,5,tone)
            line(x,anchor.y-3,x+2,11,copper)
            line(x+2,11,x+10,7,copper)
            box(x+9,5,14,9,0x3d6267,P.edge)
            for j in 0..<4 {
                let lit = t >= 0.62+Double(j)*0.5
                rect(x+11+j*3,7,2,4,lit ? gold : P.dark)
            }
            if t<3.8 {
                let y = max(11,anchor.y-3-k%max(1,anchor.y-13))
                rect(x+1,y,2,2,P.ice)
            }
            // Trace the outward relay in the windows, one contact at a time.
            for j in 0..<8 {
                let step = t-0.5-Double(j)*0.41
                if step < 0 || step > 1.1 { continue }
                let u = x-76+22*j
                dot(u,18+(j%3),gold)
                rect(u-1,19+(j%3),3,2,step < 0.4 ? P.snow : gold)
            }

        case .find:
            let walk = min(1,t/1.9)
            let q = x+18+Int(40*(1-walk))
            let pose: Pose = walk < 1 ? .walking : (t < 3.4 ? .working : .looking)
            place(costume(pose,.observe),q,5,tone,flip:true)
            for j in 0..<7 {
                let n = j%2==0 ? 1 : -1
                let u = x+Int(Double(n)*min(23,Double(5+j)+max(0,t-1.8)*6))
                line(u,5,u+n*2,7+j%6,0x80a05f)
            }
            if t>2.12 {
                for i in 0..<3 {
                    let a = (t-2.12-Double(i)*0.42)
                    if a<0 || a>1.7 { continue }
                    let u = x-11+i*8,y = 17+Int(a*5)
                    rect(u,y-2,1,5,gold)
                    rect(u-2,y,5,1,gold)
                    dot(u,y,P.snow)
                }
            }
        }
    }
}
