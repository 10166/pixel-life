import Foundation
import WorldCore

/// Each vignette is anchored to the same place as its chronicle entry. A preview
/// can repeat it indefinitely without advancing a single economic tick.
public struct Vignette: Sendable {
    public let id: Int
    public let changed: Bool
    public let tile: Int
    public let time: Double
    public let preview: Bool

    public init(_ id: Int, world: World, time: Double, changed: Bool? = nil, preview: Bool = false) {
        let option = changed ?? (id == 0 ? world.alternateBell : world.alternateLegend)
        self.id = id
        self.changed = option
        self.tile = Legend.book[id].location(in:world,changed:option)
        self.time = time
        self.preview = preview
    }

    public static func local(_ world: World, time: Double, light: Light, weather: Weather) -> Vignette? {
        guard world.disaster == nil else { return nil }
        let id = world.localLegend
        let site = Legend.book[id].location(in:world,changed:world.alternateLegend)
        let hour = light.local(at:World.center(site))
        let dark = hour < 5.5 || hour > 18
        let suitable = switch id {
        case 1: hour > 16 || weather.isWet
        case 2: hour < 11 && hour > 4
        case 3: !weather.isWet
        case 4, 9, 10, 11: dark
        case 5: weather == .wind || world.windTicks > 0 || !dark
        case 6: !weather.isWet || world.alternateLegend
        case 7: weather == .snow || !dark
        case 8: !dark || weather.isWet
        default: true
        }
        let t = (time + Double(id*7)).truncatingRemainder(dividingBy:42)
        guard suitable && t < 11 else { return nil }
        return Vignette(id,world:world,time:t)
    }
}

extension Raster {
    mutating func story(_ v: Vignette, _ world: World, _ s: SceneInput, _ weather: Weather) {
        let path = Corridor(width:width)
        let x = path.center(v.tile)
        let t = s.reduced ? 1.1 : max(0,v.time)
        let k = Int(t*6)%96
        let angle = t * 1.13
        let dx = Int(sin(angle)*1.6)
        let light = Sunlight(hour:s.uniformNoon ? 12 : s.light.local(at:Double(x)/Double(width)),weather:weather)
        let honey = light.color(P.lamp)
        let wood = light.color(P.wood)
        let stone = light.color(P.iron)
        let bright = light.color(P.signal)
        let air = min(45,width/48)
        let progress = Light.wrap(t/8)
        switch v.id {
        case 0:
            // One bell, then two notes. At the train station the two illuminated
            // pixels echo the same rhythm without reusing a medieval bell.
            if world.era == .camp {
                if !v.changed && world.flock.first != nil {
                    let positions = s.street ?? StreetLayout(world,width:width)
                    let u = positions.flock.first ?? x
                    for i in 0..<3 {
                        let air = Int(Light.wrap(t*0.13+Double(i)*0.37)*115)-55
                        let y = 18+i*6
                        let c = light.color(i%2 == 0 ? P.pale : P.ice)
                        rect(u+air,y,7+i*2,1,c)
                        rect(u+air+4,y+1,6,1,c)
                        rect(u+air-5,y,2,1,c)
                    }
                }
            } else if world.era == .village {
                sparrowVisit(world,at:x,time:t,light:light,close:s.closeUp,changed:v.changed)
            } else if world.era == .kingdom {
                let side = v.changed ? -1 : 1
                let hammer = [0,1,2,2,2,1,0,0,0,0][k%10]
                line(x+5*side,17,x+(17+hammer)*side,16+hammer,wood)
                rect(x+side*(6+hammer)-2,16+hammer,5,3,stone)
                if hammer == 0 && k%10<8 {
                    dot(x+side*7,20,honey)
                    dot(x+side*10,19,honey)
                }
            } else if world.era == .steam {
                for j in 0..<2 {
                    let f = (k+j*8)%16
                    if f < 12 { blob(x-26+f/2,22+f,2+f/4,2,light.color(P.pale)) }
                }
            } else if world.era == .electric {
                for i in 0..<2 {
                    rect(x-9+i*10,31,8,1,(k+i*2)%17<3 ? honey : bright)
                }
            } else if world.era == .orbital && !s.launch {
                let u = x+Int(sin(t*0.6)*Double(air))
                rect(u-7,35,5,2,0x5399d2)
                rect(u+2,35,5,2,0x5399d2)
                rect(u-1,34,3,4,0xfbe9b3)
                dot(u,36,k%9<4 ? honey : bright)
                for i in 0..<4 where (k+i)%4 == 0 { dot(u+1,31-i*3,bright) }
            }
        case 1:
            let ferry = x+Int(Double(max(3,air-12))*sin(angle/2))
            if world.era == .camp {
                trim(ferry-14,2,29,wood)
                rect(ferry-11,3,23,2,light.color(P.canvas))
                place(.sheep(phase:k,grazing:false,bell:true),ferry,5,light)
                line(ferry-11,2,ferry-8+dx,16,wood)
            } else if world.era < .electric {
                place(.boat(world.era,phase:k,homeland:world.homeland),ferry,1,light,flip:cos(angle/2)<0)
                if world.era == .village {
                    // The ferryman's hat and overhand pole stay visible above the bridge.
                    let side = cos(angle/2) < 0 ? -1 : 1
                    let lean = [2,1,0,0,0,1][k%6]
                    let q = ferry-side*3+lean
                    rect(q-3,6,6,6,light.color(P.pine))
                    rect(q-2,7,3,5,light.color(P.aqua))
                    box(q-3,11,7,6,light.color(P.canvas),wood)
                    dot(q+side,13,wood)
                    rect(q-5,16,11,1,wood)
                    rect(q-4,17,9,1,light.color(P.gold))
                    rect(q-2,18,5,1,honey)
                    line(q+8*side,2,q+side*(2+lean),17,wood)
                    line(q+7*side,2,q+side*(1+lean),17,light.color(P.canvas))
                    rect(q+side*4,10,2,2,light.color(P.canvas))
                    rect(ferry-12,4,24,2,wood)
                    rect(ferry-13,5,26,1,honey)
                }
            }
            if v.changed {
                for j in stride(from:path.riverStart,to:path.riverEnd,by:6) {
                    rect(j,1,3,1,k%3 == 1 ? honey : bright)
                }
            }
            if world.era == .orbital {
                let u = x+min(17,air/2)
                blob(u,5,5,4,P.ice)
                rect(u-6,4,13,2,P.violet)
                rect(u-2,7,5,2,P.plum)
                dot(u,3,bright)
            }
        case 2:
            for j in 0..<3 {
                let u = x + Int((2*progress-1)*Double(air+11)) - j*11
                let y = 22+j*4 + Int(2*sin(t))
                let wing = [3,2,0,-1,0,2][(k+j)%6]
                line(u-6,y+wing,u,y,light.color(P.dark))
                line(u,y,u+6,y+wing,light.color(P.dark))
                rect(u-1,y-1,4,2,light.color(P.snow))
                dot(u+3,y,P.gold)
                if j == 0 { line(u-1,y-2,u-4,y-5,0x539df0) }
            }
            if v.changed {
                for j in 0...7 { rect(x-12+j*4,5,3,1+j%3,light.color(P.snow)) }
            }
        case 3:
            let u = x + Int(Double(air)*sin(t*0.57))
            if v.changed {
                for j in -15...15 { rect(x+j,4,1,5-abs(j)/4,stone) }
                rect(x-13,4,27,1,light.color(P.dark))
            } else {
                for side in [-1,1] {
                    let post = x+15*side
                    rect(post,4,2,11,wood)
                    rect(post-1,14,4,1,light.color(P.cedar))
                }
            }
            place(.fox(k),u,v.changed && abs(u-x)<16 ? 9-abs(u-x)/4 : 5,light,flip:cos(t*0.57)<0)
            for j in 1...3 { dot(u-(cos(t*0.57)<0 ? -1 : 1)*j*9,4,light.color(P.canvas)) }
        case 4:
            let width = max(9,path.riverEnd-path.riverStart-4)
            for j in 0...3 {
                let q = Light.wrap(progress+Double(j)/4)
                let u = path.riverStart+2+Int(Double(width)*(v.changed ? 1-q : q))
                let y = 4+(k/4+j)%2
                rect(u-2,y,6,1,P.coral)
                rect(u-1,y+1,4,2,0xffac44)
                rect(u,y+3,2,2,honey)
                rect(u-1,y-2,3,1,0xf4a344)
                dot(u+dx,1,honey)
            }
        case 5:
            if v.changed {
                rect(x+8,4,2,13,wood)
                box(x+5,12,8,9,P.ice,stone)
                rect(x+6,13,6,3+Int(3*progress),0x5ebcd4)
                for i in 0..<3 { rect(x+5,14+i*2,3,1,stone) }
                blob(x+9,28+dx,3,2,P.coral)
                line(x+9,33+dx,x+7,29+dx,P.coral)
                line(x+9,33+dx,x+11,29+dx,P.coral)
            } else {
                let y = 29+Int(3*sin(angle))
                let u = x+18+Int(10*cos(angle/2))
                line(x-12,10,u-17,y-12,light.color(P.canvas))
                line(u-17,y-12,u,y,light.color(P.snow))
                for i in -5...5 { rect(u-(5-abs(i)),y+i,11-2*abs(i),1,i>0 ? P.coral : P.brick) }
                rect(u,y-5,1,11,honey)
                line(u,y-5,u-4+dx,y-9,P.coral)
                rect(u-6+dx,y-11,4,2,P.gold)
                place(.person(era:world.era,pose:.looking,phase:k,job:.play,variant:2,child:true,close:s.closeUp,homeland:world.homeland),
                      x-15,5,light)
            }
        case 6:
            let u = x+Int(sin(t/2)*Double(air))
            let y = max(-3,Int(4*cos(t*0.65)))
            blob(u,y,15,5,light.color(0x255679))
            rect(u-8,y+4,13,1,0x50a8bb)
            rect(u-9,y+1,2,2,P.ice)
            line(u+13,y,u+20,y+6,light.color(P.sea))
            rect(u+17,y+6,7,2,light.color(P.sea))
            if y >= 2 {
                for i in -2...2 { line(u-6,y+4,u-6+i*3,14+abs(i)+k%4,0x93e2f2) }
            }
            if v.changed {
                let u = path.coast-8
                rect(u,4,2,13,stone)
                for i in 0..<3 { rect(u-3+i*3,16,2,4,k%15/3 == i ? honey : P.coral) }
            }
        case 7:
            let u = x + Int(cos(t)*6)
            if v.changed { rect(x-air,2,2*air,2,0xa2dcf5) }
            for j in 0..<6 {
                let a = u-16+j*6
                let h = 3 + (j*7)%5
                box(a,5,7,h,world.era >= .electric ? P.ice : light.color(P.canvas),wood)
                rect(a+1,5+h,4,1,light.color(P.snow))
                dot(a+3,4+h,bright)
            }
            if v.changed { place(.fox(k),u+29,5,light,flip:true) }
        case 8:
            for i in 0..<(v.changed ? 8 : 15) {
                let u = x+(i*4-29)
                let y = 11+(i*17)%5
                let bend = Int(2*sin(angle+Double(i)/3))
                line(u,5,u+bend,y,light.color(P.leaf))
                for j in 0...2 { rect(u+bend-1+j%2,y-1+j*2,2,2,j==2 ? 0x7cebf4 : 0x398dd5) }
            }
        case 9:
            let downbeat = (k%16)/4
            let x0 = x - 18
            let drum = Raster.person(era:world.era,pose:downbeat == 3 ? .idle : .dancing,phase:k,
                                     job:.play,variant:2,close:s.closeUp,homeland:world.homeland)
            place(drum,x0,5,light)
            box(x0+5,5,9,7,P.brick,wood)
            rect(x0+5,11,9,2,honey)
            line(x0+2,14,x0+10,downbeat < 3 && k%4 < 2 ? 12 : 17,light.color(P.canvas))
            if downbeat == 3 && v.changed {
                for j in 0..<5 { rect(x-9+j*5,20,3,2,honey) }
            }
        case 10:
            let u = x-22
            blob(u,10,11,7,light.color(P.slate))
            rect(u-7,15,14,1,light.color(P.iron))
            for i in 0..<7 {
                let a = Double(i)*2*Double.pi/7
                let q = u+Int(7*cos(a)), r = 10+Int(4*sin(a))
                rect(q,r,2,2,(v.changed && !world.hasLaunched && i==6) ? P.edge : honey)
            }
            if !world.satellites.isEmpty || (!v.changed && v.preview) {
                let q = x+Int(22*sin(t/3))
                rect(q-2,35,5,1,0x83cef3)
                rect(q,33,1,5,0xa5ecff)
                dot(q,35,honey)
            }
        case 11:
            let u = x + (v.changed ? 16 : -17)
            rect(u-1,5,2,7,wood)
            line(u-9,13,u,10,light.color(P.snow))
            line(u,10,u+9,13,light.color(P.snow))
            for j in 0..<11 {
                let q = x + Int(sin(t*0.75+Double(j)*1.8)*32)
                let y = 19 + Int(cos(t+Double(j))*12)
                if (k/2+j)%5 != 0 { rect(q,y,2,1,0xefef70); dot(q,y+1,0x9fcf59) }
            }
        default: break
        }
    }
}
