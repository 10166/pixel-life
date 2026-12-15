import Foundation
import WorldCore

/// A brief wake across a few blades of grass. Only the latest in-band
/// position is kept by the desktop host. Nothing enters the save file.
public struct PointerWake: Sendable, Equatable {
    public let x: Double
    public let direction: Int
    public let age: Double
    public var active: Bool { age >= 0 && age < 0.7 }
    public init(x: Double, direction: Int, age: Double) {
        self.x = x
        self.direction = direction < 0 ? -1 : 1
        self.age = age
    }
}

extension Raster {
    /// Local plants are static during a season. Paint them into the cached
    /// terrain plate before workers, rail and migrating animals.
    mutating func banks(_ world: World, season: Int, weather: Weather, seed: Int) {
        let path = Corridor(width:width)
        let habitat = world.riverbank
        let winter = weather == .snow || season == 3
        let grass: Ink = winter ? 0x829ba1 : (season == 2 ? 0xb67738 : 0x56984a)
        let flower: [Ink] = winter ? [P.pale,P.ice] : (season == 2 ? [P.gold,P.coral] : [P.pink,P.canvas,0xa37ae6,P.snow])
        for i in [0,1,2,4,5,7,9,16,19,21] {
            let tile = world.tiles[i]
            guard tile.vegetation >= 15 else { continue }
            let left = i*width/24, right = (i+1)*width/24, center = path.center(i)
            let high = tile.vegetation > 52
            let bank = [5,7].contains(i)
            let count = max(1,(right-left)/(habitat == .flowers ? 16 : 32))
            for j in 0..<count {
                let n = fleck(seed+971*i+j*489)
                let u = left+((right-left)*(2*j+1)/(2*count))+(n%9)-4
                guard (tile.site == nil || abs(u-center)>22) && (tile.crater == 0 || abs(u-center)>20) else { continue }
                let y = tile.altitude == 3 ? 6 : 5
                if bank && habitat == .reeds {
                    reeds(at:u,y:y,seed:n,tall:high,grass:grass,winter:winter)
                } else if habitat == .flowers || (n%3 == 0 && i<5) {
                    for k in -2...2 {
                        let z = fleck(n+k*31)
                        let h = 1+z%(high ? 6 : 3)
                        let x = u+2*k
                        line(x,y,x+k/2,y+h,grass)
                        dot(x+1,y+h/2,P.pine)
                        if high && z%4 != 0 {
                            rect(x+k/2-1,y+h,2,1,flower[z%flower.count])
                            dot(x+k/2,y+h+1,flower[z%flower.count])
                        }
                    }
                } else if i == 19 || i == 2 || bank {
                    for k in -2...2 {
                        let x = u+2*k
                        line(x,y,x+k/2,y+1+fleck(n+k)%4,grass)
                    }
                }
            }
        }
        if habitat == .reeds, world.tiles[5].vegetation>52 {
            reeds(at:path.riverStart-5,y:5,seed:seed,tall:true,grass:grass,winter:winter)
            reeds(at:path.riverEnd+6,y:4,seed:seed+32,tall:true,grass:grass,winter:winter)
        }
    }

    private mutating func reeds(at u: Int, y: Int, seed: Int, tall: Bool, grass: Ink, winter: Bool) {
        for j in -3...3 {
            let n = fleck(seed+j*89)
            let x = u+j*2
            let h = tall ? 4+n%7 : 2+n%3
            line(x,y,x+j/2,y+h,grass)
            line(x,y,x+2+j/2,y+h-2,P.pine)
            if tall && j%2 == 0 {
                rect(x+j/2-1,y+h,2,3,winter ? P.pale : P.cedar)
                rect(x+j/2-1,y+h+2,1,3,winter ? P.ice : P.canvas)
            }
        }
    }

    static func birch(_ variant: Int, season: Int) -> Raster {
        var tree = Raster(width:27,height:34)
        let h = 17+variant%5
        let bark: Ink = 0xe3dfbb
        for i in 0..<h+6 {
            let x = 11+i/9
            tree.rect(x-1,i,4,1,P.dark)
            tree.rect(x,i,2,1,bark)
            if i%4 == 1 { tree.dot(x+(i/4)%2,i,P.slate) }
        }
        let leaf: Ink = [0x89c158,0x419758,0xf5a83d,0xa7c8ca][season]
        let top: Ink = [0xdceb79,0xb7d85b,0xffdf77,0xe8fff6][season]
        for i in 0...5 {
            let dx = i%2 == 0 ? -1 : 1
            let x = 14+dx*(7-i)
            let y = h-7+3*i
            tree.line(13,y-6,x,y,P.wood)
            tree.line(13,y-5,x,y+1,bark)
            tree.line(x,y,x+dx*3,y+3,P.wood)
            if season != 3 || i%2 == 1 {
                let w = 6-i/3
                tree.blob(x,y,w,5,season == 2 ? P.cedar : P.pine)
                tree.blob(x-1,y+1,w-1,4,leaf)
                tree.rect(x-3,y+4,5,1,top)
                tree.rect(x-4,y+1,2,2,top)
                tree.rect(x+2,y-4,2,3,leaf)
            }
        }
        return tree
    }

    static func youngTree(growth: Int, season: Int, memory: Bool) -> Raster {
        var r = Raster(width:27,height:27)
        let h = growth < 15 ? 5 : (growth < 30 ? 11 : 17)
        for k in [-1,1] { r.line(13,3,13+k*7,0,P.wood) }
        r.rect(11,0,4,h,P.bark)
        r.rect(12,0,1,h,P.cedar)
        if growth < 15 {
            r.rect(11,h-1,2,2,P.dark)
            r.dot(14,h,P.iron)
            return r
        }
        let green: Ink = [0x81c652,0x56ae49,0xed973f,0x92c0c5][season]
        for i in -1...1 {
            let x = 13+i*5, y = h-abs(i)*3
            r.line(13,h-7,x,y,P.bark)
            r.blob(x,y,5,4,P.pine)
            r.blob(x-1,y+1,4,3,green)
            r.rect(x-3,y+3,4,1,season == 3 ? P.ice : P.honey)
        }
        if memory { r.rect(11,4,5,1,P.coral) }
        return r
    }

    /// Wildflowers attract butterflies in daylight. At dusk the riverbank
    /// takes over with fireflies. Fish leap only in the water, never over a roof.
    mutating func wildlife(_ world: World, _ s: SceneInput, _ weather: Weather, phase: Int) {
        guard world.disaster == nil || (world.disaster?.age ?? 0) >= 300 else { return }
        let path = Corridor(width:width)
        let time = s.reduced ? 1.2 : s.time
        let meadow = path.center(2)
        let outward = Int((s.hover ?? -1)*Double(width))
        let localHour = s.uniformNoon ? 11 : s.light.local(at:World.center(2))
        let light = Sunlight(hour:localHour,weather:weather)
        if world.tiles[2].vegetation>52 && !weather.isWet && weather != .snow &&
           (6.0...18.0).contains(localHour) && world.season < 3 {
            let count = world.riverbank == .flowers ? 3 : 1
            for k in 0..<count {
                let angle = 0.84*time+Double(k*2)
                let x = meadow+Int(sin(angle)*Double(min(48,width/49)))
                let y = 13+Int(sin(angle*3)*4)+(abs(outward-x)<27 ? 5 : 0)
                let dy = [2,1,0,1][(phase+k)%4]
                let c = light.color([P.honey,0xf98cb4,0x9ce4e1][k])
                dot(x,y,light.color(P.dark))
                for d in [-1,1] { line(x+d,y+1,x+d*2,y+dy,c) }
            }
        }
        let c = path.center(23)
        let called = abs(c-outward)<width/46
        let cycle = time.truncatingRemainder(dividingBy:called ? 2.0 : 13.0)
        if cycle<1.15 && !s.reduced && !weather.isWet && s.vignette?.id != 6 {
            let f = cycle/1.15
            let x = c+Int((f-0.5)*Double(min(46,width/24)))
            let y = 2+Int(40*f*(1-f))
            let tone = Sunlight(hour:s.uniformNoon ? 12 : s.light.local(at:World.center(23)),weather:weather)
            let slope = f < 0.42 ? 2 : f>0.58 ? -2 : 0
            line(x-3,y-slope,x+3,y+slope,tone.color(P.blue))
            line(x-3,y+1-slope,x+3,y+1+slope,tone.color(P.ice))
            dot(x+2,y+1+slope,tone.color(P.dark))
            line(x-3,y-slope,x-5,y-slope+2,tone.color(P.aqua))
            line(x-3,y-slope,x-5,y-slope-1,tone.color(P.aqua))
            if f<0.15 || f>0.85 { rect(x-6,4,13,1,tone.color(P.ice)) }
        }
    }

    mutating func disturb(_ world: World, _ s: SceneInput, _ weather: Weather) {
        guard let wake = s.wake, !s.reduced, wake.active else { return }
        let p = wake.age/0.7
        let x = Int(Double(width)*wake.x)
        let light = Sunlight(hour:s.uniformNoon ? 12 : s.light.local(at:wake.x),weather:weather)
        let tile = world.tiles[World.tile(at:wake.x)]
        if tile.ground.water {
            let radius = 3+Int(p*19)
            for d in [-1,1] {
                rect(x+d*radius,3,6,1,light.color(P.ice))
                rect(x+d*(radius-3),2,3,1,light.color(P.aqua))
            }
        } else if tile.vegetation>=15 {
            for j in 0..<6 {
                let dx = 5*j + Int(14*p)
                let u = x+wake.direction*(dx-15)
                let height = 4+(j*13)%5
                let h = Int((1-p)*Double(height))
                if h>0 { line(u,5,u+wake.direction*h,5+height-h/2,light.color(P.leaf)) }
                if p<0.88 && j%2==0 {
                    let y = 7+Int(Double(31+j*5)*p*(1-p))
                    rect(u+wake.direction*Int(14*p),y,2,1,light.color(j%4==0 ? P.lime : P.honey))
                }
            }
        }
    }
}

extension Raster {
    mutating func umbrella(at x: Int, y: Int, age: Era, phase: Int, person: Resident,
                           right: Bool, light: Sunlight) {
        let u = x+(right ? 2 : -2)
        let v = y+(person.child ? 14 : 16)+(person.walking && phase%4 == 2 ? 1 : 0)
        let primary: Ink
        let edge: Ink
        switch age {
        case .camp, .village:
            primary = P.lime
            edge = P.pine
        case .kingdom: primary = person.id%2 == 0 ? P.coral : P.canvas; edge = P.bark
        case .steam: primary = P.slate; edge = P.edge
        case .electric: primary = [P.pink,P.aqua,P.honey][person.id%3]; edge = P.dark
        case .orbital: primary = P.ice; edge = P.plum
        }
        let stick = light.color(edge)
        let paper = light.color(primary)
        let handle = right ? x+5 : x-5
        line(handle,y+7,handle,v,stick)
        line(handle,v,u,v+3,stick)
        for j in 0..<4 {
            let w = [9,8,6,3][j]
            rect(u-w,v+j,2*w+1,1,stick)
            if j != 0 { rect(u-w+1,v+j,2*w-1,1,paper) }
        }
        if age < .electric { dot(u,v+4,stick) }
        else { rect(u-3,v+3,6,1,light.color(P.ice)) }
        if age == .kingdom {
            for dx in [-5,0,5] { line(u,v+3,u+dx,v+1,light.color(P.cedar)) }
        }
        if age == .orbital { rect(u-6,v,13,1,light.color(P.signal)) }
        if phase%5<2 { rect(u-9,v-2-phase%5,1,2,light.color(P.aqua)) }
    }
}
