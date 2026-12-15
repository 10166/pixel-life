import Foundation
import WorldCore

/// One short encounter joins two stories. The projected location of its
/// protagonist is shared by the artist, pointer and following camera.
public struct MeetingFrame: Sendable {
    public let scene: Meeting
    public let age: Double
    public let wind: Bool
    public static let duration = 10.0

    public init(_ scene: Meeting, age: Double, wind: Bool = false) {
        self.scene = scene
        self.age = age.isFinite ? age : 0
        self.wind = wind
    }

    public var active: Bool { age >= 0 && age < Self.duration }
    public func actor(in world: World) -> Int? {
        guard world.disaster == nil, active else { return nil }
        let principal: Resident?
        switch scene {
        case .school: principal = world.people.first(where:\.child)
        case .ferry: principal = world.people.first { $0.skill == .carry && !$0.child }
        case .bread: principal = world.people.first { $0.job == .work && !$0.child }
        case .star: principal = world.people.first { $0.stage == .elder }
        }
        return principal?.id ?? world.people.first(where:{ !$0.child })?.id ?? world.people.first?.id
    }

    func clock(_ reduced: Bool) -> Double { reduced ? 5.3 : min(Self.duration,max(0,age)) }

    func center(_ width: Int) -> Int {
        Corridor(width:width).center(scene.tile)
    }

    func boat(_ width: Int, _ t: Double) -> Int {
        let path = Corridor(width:width)
        let extent = max(0,min(62,(path.riverEnd-path.riverStart-27)/2))
        let crossing = t < 2.5 ? -pow(1-t/2.5,2) : pow(max(0,(t-7.5)/2.5),2)
        return center(width)+Int(Double(extent)*crossing)
    }

    func position(width: Int,reduced: Bool) -> Int {
        let t = clock(reduced), x = center(width)
        switch scene {
        case .school: return x-13-Int(33*max(0,1-t/2))
        case .ferry: return boat(width,t)+8
        case .bread: return x-18
        case .star: return x+15+Int(30*max(0,1-t/2))
        }
    }
}

extension Raster {
    mutating func encounter(_ meeting: MeetingFrame, _ world: World, _ input: SceneInput, _ weather: Weather) {
        let x = meeting.center(width)
        guard input.intersects(x,margin:202),let id = meeting.actor(in:world) else { return }
        let person = world.people[id]
        let u = meeting.position(width:width,reduced:input.reduced)
        let t = meeting.clock(input.reduced), k = Int(t*8)
        let progress = t/MeetingFrame.duration
        var light = Sunlight(hour:input.uniformNoon ? 12 : input.light.local(at:Double(x)/Double(width)),weather:weather)
        light.day = max(light.day,132)
        let honey = light.color(P.lamp), wood = light.color(P.wood), blue = light.color(P.signal)
        let walking = t < 2 && (meeting.scene == .star || meeting.scene == .school)
        let pose: Pose = walking ? .walking : (meeting.scene == .bread || meeting.scene == .ferry ? .working : .looking)
        let actor = Self.person(era:world.era,pose:pose,phase:k,job:.watch,variant:id,
                                child:person.child,close:input.closeUp,night:light.lit,stage:person.stage,homeland:world.homeland)
        switch meeting.scene {
        case .school:
            // The last classroom goes dark, one shutter at a time. Fireflies
            // rise above the waiting reader as the flight crosses the roof.
            rect(x+5,5,22,10,light.color(P.bark))
            for i in 0...3 {
                let lit = t < 0.5+Double(i)*0.45
                rect(x+6+i*5,7,4,6,lit ? honey : 0x253757)
                rect(x+6+i*5,10,4,1,light.color(P.slate))
            }
            trim(x+3,15,26,light.color(world.era == .orbital ? P.violet : P.iron))
            rect(x+6,17,20,1,light.color(P.pale))
            place(actor,u,5,light)
            for j in 0..<2 {
                let d = j == 0 ? -1 : 1
                line(u+4,8,u+4+5*d,10,P.edge)
                line(u+4,9,u+4+4*d,11,P.canvas)
                line(u+4,10,u+4+4*d,12,P.snow)
            }
            for i in 0..<18 {
                let a = t*1.4+Double(i*7), q = Int(cos(a)*5)
                let dx = (i*29)%75-34
                let climb = min(1,max(0,(t-1.4-Double(i%4)*0.51)/3.2))
                let y = 7+Int(climb*Double(5+i*9%22)+sin(a)*2)
                let b = x+dx+q
                if (k+3*i)%11 < 3 { continue }
                dot(b,y,0xe8ffa0)
                if (k+i)%8 < 4 {
                    dot(b+1,y,0x91e668)
                    dot(b,y-1,0x75bd78)
                }
            }
            for i in 0..<3 {
                let q = x+Int(progress*198)-83-i*20
                let h = 32-i*3+Int(1.2*cos(t*1.1))
                bird(BirdFlight(kind:.goose,x:q,y:h,stroke:k+i*2,east:true,gliding:t>5 && t<6.6),
                     close:input.closeUp,night:light.lit)
                if i == 0 { line(q-3,h-2,q-6,h-5,0x4fa9ff) }
            }
        case .ferry:
            // Float the paper lamps to the right, lift each over the gunwale
            // on a small arc, and keep the recovered lamps aboard on departure.
            let center = meeting.boat(width,t)
            let bob = Int((1+sin(t*3))*0.65)
            let deck = 5+bob
            place(.boat(world.era,phase:k,homeland:world.homeland),center,1+bob,light)
            place(actor,u,deck,light,flip:true)
            rect(u-3,deck+4,7,5,0xe6a435)
            rect(u-4,deck+4,9,1,P.wood)
            rect(u-4,deck+13,9,1,0xc87a31)
            rect(u-3,deck+14,7,2,P.gold)
            rect(u-2,deck+16,5,1,P.honey)
            let reaching = t >= 2 && t < 7.5
            let pole = reaching ? Int((1+cos((t-2)*Double.pi*2))*3.5) : 0
            line(u-2,deck+8,u+10,deck+2+pole,wood)
            line(u-2,deck+9,u+10,deck+3+pole,P.canvas)
            for i in 0...4 {
                let phase = t-2.1-Double(i)*1.02
                let t0 = min(1,max(0,phase/0.92))
                let waiting = center+17+max(0,Int(-phase*5))
                let landed = center-10+i*4
                let q = Int((Double(waiting)*(1-t0)+Double(landed)*t0).rounded())
                let h = Int(3+t0*Double(deck+1)+sin(t0*Double.pi)*12)+(k+i)%7/6
                let glow: Ink = [0xff8476,0xffcf57,0x74e2cd,0xff9b57,0xffce83][i]
                rect(q-1,h,3,3,glow)
                dot(q,h+3,honey)
                dot(q,h+1,P.snow)
                rect(q-2,h-1,5,1,wood)
                rect(q-1,1,2+i%2,1,glow.mixed(0x286689,90))
                if (k+i)%3 != 0 { dot(q+2,0,honey) }
            }
        case .bread:
            let span = min(53,max(28,width/48))
            for i in -span...span {
                let h = 5-abs(i)/max(1,span/3)
                rect(x+i,0,1,h,0x80bdd4)
                dot(x+i,h,0xd5f5ee)
                if i%9 == k/8%5 { dot(x+i,1,P.snow) }
            }
            place(actor,u,5,light)
            let roof: Ink = world.era <= .kingdom ? P.coral : (world.era == .steam ? P.brick : P.aqua)
            for d in [-1,1] { rect(x+13*d,5,2,17,wood) }
            for i in 0..<7 {
                rect(x-16+i*5,21,5,3,i%2 == 0 ? light.color(roof) : P.canvas)
                rect(x-15+i*5,20,3,1,i%2 == 0 ? light.color(roof) : P.canvas)
            }
            rect(x-15,24,33,2,P.snow)
            rect(x-13,26,29,1,0xc6e6ef)
            rect(x-12,5,25,5,wood)
            rect(x-14,9,29,2,P.canvas)
            for i in 0..<4 where i != 3 || t < 6.5 {
                let b = x-10+i*6
                rect(b,11,5,2,0x317497)
                rect(b+1,13,3,1,0x81d5f5)
                dot(b+2,12,P.snow)
                dot(b+4,12,0x8fc9ec)
            }
            let retreat = max(0,(t-7.3)/2.7)
            let fox = x+22+Int(max(0,1-t/4)*37)+Int(retreat*38)
            place(.fox(k),fox,5,light,flip:retreat == 0)
            if t >= 6.5 {
                let q = fox+(retreat == 0 ? -7 : 7)
                rect(q-2,7,5,2,0x64cfff)
                dot(q,9,P.snow)
            }
        case .star:
            let progressX = x-73+Int(progress*146)
            let h = 30+Int(sin(progress*Double.pi)*4)
            for side in [-1,1] {
                rect(progressX+side*6-3,h-2,7,5,0x385cab)
                rect(progressX+side*6-2,h,5,1,blue)
                rect(progressX+side*6,h-2,1,5,P.iron)
            }
            box(progressX-2,h-3,5,7,P.canvas,P.dark)
            rect(progressX-1,h-1,3,3,k%5 < 2 ? honey : P.snow)
            place(actor,u,5,light,flip:true)
            let s = x-15
            box(s-9,5,19,13,0x555e77,P.edge)
            rect(s-8,18,15,2,light.color(P.pale))
            rect(s-6,20,9,1,P.iron)
            for (i,point) in [(-6,14),(-2,16),(3,14),(6,11),(0,10),(-4,9),(3,7)].enumerated() {
                let c: Ink = t >= 1+Double(i)*0.56 ? (i == 6 ? honey : blue) : P.dark
                rect(s+point.0,point.1,2,2,c)
            }
            box(x-3,5,12,8,P.slate,P.dark)
            rect(x-1,8,8,3,0x163849)
            for j in 0..<4 {
                let wave = t < 4.4 ? 1 : 1+(k+j)%4
                rect(x-1+j*2,8,1,wave,j%2 == 0 ? blue : honey)
            }
            if t > 4.5 {
                if meeting.wind {
                    for j in 0...4 {
                        let q = x+4+j*2
                        line(q,14,q+Int(sin(t*3)*2),19+j%2,P.gold)
                        dot(q-1,17,P.canvas)
                    }
                } else {
                    let q = x+3+Int(sin(t*6)*2)
                    rect(q-2,17,5,4,P.gold)
                    rect(q-3,16,7,1,honey)
                    rect(q,20,1,2,P.coral)
                    dot(q,15,P.honey)
                }
                for pulse in [4.5,5.3,7.4,8.2] {
                    let distance = t-pulse
                    if distance < 0 || distance > 0.84 { continue }
                    let r = 6+Int(distance*17)
                    for side in [-1,1] {
                        let q = x+4+side*r
                        rect(q,17,1,4,honey)
                        dot(q-side,16,honey)
                        dot(q-side,21,honey)
                    }
                }
            }
        }
        if input.resident == id && input.closeUp {
            let h = meeting.scene == .ferry ? 26 : 25
            for d in 0...3 { rect(u-d,h+d,d*2+1,1,P.edge) }
            for d in 0...2 { rect(u-d,h+d+1,d*2+1,1,P.honey) }
        }
    }
}
