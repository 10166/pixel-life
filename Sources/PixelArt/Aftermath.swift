import Foundation
import WorldCore

extension Raster {
    /// Recreate the skyline from saved sites without resurrecting the economy.
    /// The impact clock is fixed-step. Reopening a save restores the same pose.
    mutating func heritage(_ world: World, _ s: SceneInput, phase: Int) {
        let route = Corridor(width:width)
        if let state = world.disaster {
            for ruin in state.ruins {
                let u = route.center(ruin.tile)
                let local = state.age - abs(ruin.tile-state.origin)
                let main = ruin.site == .landmark || ruin.tile == world.relic?.tile
                let age = s.reduced ? max(115,state.age) : local
                if age < 115 { wreck(ruin,world:world,x:u,age:age,major:main,scene:s) }
                let until = main ? 600 : 235 + fleck(ruin.tile+21)%155
                if age >= 16 && state.age < until {
                    debris(ruin,world:world,x:u,age:age,major:main)
                }
            }
            if (state.calamity == nil || state.calamity == .quake) && state.age < 25 && !s.reduced {
                // Shock travels out from the real point of impact at a tile per tick.
                let contact = route.center(state.origin)
                for sign in [-1,1] {
                    let front = contact + sign*state.age*width/24
                    for k in 0..<20 {
                        let size = max(1,6-k/3)
                        rect(front-k*sign,4,1,size,k < 3 ? 0xffd37e : 0xa78466)
                        if k%3 == 0 { dot(front-k*sign,9+fleck(k+state.age)%8,P.honey) }
                    }
                }
            }
        }
        if let relic = world.relic, (world.disaster?.age ?? 600) >= 90 {
            let offset = world.disaster == nil ? min(width/64,34) : 19
            keepsake(relic,x:route.center(relic.tile)-offset,phase:phase)
        }
        guard !world.satellites.isEmpty && !s.launch else { return }
        if let ceremony = s.ceremony, ceremony.active && (ceremony.event == .forecast || ceremony.event == .reception || (ceremony.event == .firstStar && ceremony.actor(in:world) != nil)) { return }
        let seconds = s.reduced ? 5.0 : s.time
        let clock = world.tick - world.dawn
        let firstPass = world.epoch > 1 && world.era == .camp && world.disaster == nil && clock < 120 &&
            world.people.contains { $0.child && $0.job == .observe }
        let orbit = Light.wrap(0.87 + seconds/58)
        let u: Int
        if firstPass {
            let camp = Int((World.center(world.economy.campTile) + 0.032) * Double(width))
            u = camp + 13 + (s.reduced ? 12 : clock/3)
        } else { u = Int(Double(width)*orbit) }
        let y = 36+Int(sin(seconds*0.5)*2)
        if firstPass || phase % 12 < 4 {
            rect(u-5,y-1,4,2,0x76b1e3)
            rect(u+2,y-1,4,2,0x76b1e3)
            rect(u-1,y-2,3,4,0xe7f7f6)
            dot(u,y,phase%5 < 2 ? 0xff9944 : 0xffe789)
            if firstPass && phase%8 < 4 {
                let d = 3 + phase%4
                for k in [-1,1] { line(u+k*2,y-d,u+k*4,y-d+1,P.aqua) }
            }
        } else {
            rect(u-1,y,3,1,0xc8dfff)
            dot(u,y,0xffebb5)
        }
    }

    private mutating func wreck(_ ruin: Ruin, world: World, x: Int, age: Int, major: Bool, scene s: SceneInput) {
        var tile = world.tiles[ruin.tile]
        tile.site = ruin.site
        guard let structure = Structure.resolve(tile,era:world.era,route:world.route,land:world.riverbank) else { return }
        let variant = fleck(Int(world.seed & 0xffff) + tile.id)%4
        let art = structure.sprite(variant:variant,launched:world.hasLaunched,homeland:world.homeland)
        let light = Sunlight(hour:s.uniformNoon ? 12 : s.light.local(at:Double(x)/Double(width)),
                             weather:s.weather ?? world.weather)
        if age < 0 { place(art,x,5,light); return }
        // Unsupported sections fall separately. Towers are the last to give way.
        let start = major ? 25 : 9
        let dim = min(232,80+age*38)
        let slope = ruin.tile.isMultiple(of:2) ? 1 : -1
        for column in 0..<art.width {
            let stone = fleck(ruin.tile*511+column/6)
            let elapsed = max(0,age-start-stone%(major ? 38 : 11))
            let fall = elapsed * elapsed / (major ? 52 : 18)
            if fall > 34 { continue }
            let swing = slope*fall/4
            let u = x+column-art.width/2
            for h in fall..<art.height {
                let c = art.read(column,h)
                if c == 0 { continue }
                let tone: Ink = h%7 == 0 ? 0x433e4d : 0x312f42
                dot(u+swing*h/24,5+h-fall,light.color(c).mixed(tone,dim))
            }
        }
        if age < 18 {
            for j in 0..<12 {
                let n = fleck(ruin.tile*29+j)
                let t = max(0,age-n%5)
                let h = 7+(n%7)+((9+n%5)*t-t*t)/2
                if (5...38).contains(h) {
                    let dx = (j%2==0 ? 1 : -1) * (n%8+t*(1+n%3))
                    rect(x+dx,h,(j%3)+1,2,[P.cedar,P.honey,P.pale,P.slate][n%4])
                }
            }
        }
        if age < 48 {
            for i in 0..<7 {
                let n = fleck(ruin.tile*97+i)
                let t = (age+n)%22
                let r = max(0,3-t/6)
                blob(x+(n%31-15)+t/3,5+t,r,max(0,r-1),i%2 == 0 ? 0x766978 : 0x958580)
            }
        }
    }

    private mutating func debris(_ ruin: Ruin, world: World, x: Int, age: Int, major: Bool) {
        let v = fleck(ruin.tile+21)
        let w = major ? 18 : 9+v%6
        let u = x + v%7 - 3
        let moss = world.tiles[ruin.tile].vegetation
        let base: Ink = 0x403847
        let rust: Ink = 0x93594a
        let ash: Ink = 0x746875
        rect(u-w,4,2*w,2,base)
        for j in 0...9 {
            let n = fleck(v+j)
            let p = u+(n%(2*w))-w
            let h = 1+n%4
            rect(p,5,2+j%3,h,j%2 == 0 ? ash : 0x635057)
            rect(p,5+h,2,1,moss > 20 ? P.leaf : 0xaa846e)
        }
        switch (world.era,ruin.site) {
        case (.orbital,.home):
            // A compartment torn from a rounded habitat, its glass cracked.
            let sign = v%2 == 0 ? -1 : 1
            for j in 0..<4 {
                line(u-11,6+j,u+9,10+j,j == 3 ? P.iron : P.plum)
            }
            rect(u+sign*4,8,5,2,P.slate)
            rect(u+sign*4,10,3,1,0x7eacc2)
            line(u+3,12,u+6,9,base)
            line(u+6,9,u+4,7,base)
        case (.orbital,.exchange),(.electric,.exchange):
            for i in 0...1 {
                line(u-11,7+i,u+6,15+i,i == 1 ? P.iron : P.slate)
                line(u-7,7+i,u+10,11+i,i == 1 ? P.plum : P.slate)
            }
            rect(u-5,6,3,7,base)
            rect(u-5,12,2,1,P.pale)
        case (.orbital,.landmark):
            for k in 0..<2 {
                let a = u-14+k*23
                rect(a,5,4,k == 0 ? 12 : 6,P.plum)
                rect(a,6,1,k == 0 ? 11 : 4,P.pale)
            }
            for j in 0..<4 { line(u-12,13+j,u+4,6+j,j == 3 ? P.pale : P.slate) }
            rect(u-13,15,5,2,P.iron)
            rect(u+8,9,5,2,P.pale)
        case (.orbital,.lookout),(.orbital,.industry):
            line(u-11,16,u-5,9,P.iron)
            line(u-5,9,u+3,7,P.iron)
            line(u+3,7,u+11,9,P.slate)
            line(u+2,7,u-2,15,P.slate)
            dot(u-2,15,P.pale)
        case (.electric,.home),(.steam,.home),(.kingdom,.home):
            let tile: Ink = world.era == .kingdom ? 0x567575 : (world.era == .steam ? rust : ash)
            let h = 2+v%3
            for i in 0..<h { rect(u-6+i,5+i*2,10-i,2,i%2==0 ? base : tile) }
            line(u-7,5+h*2,u+11,6,tile)
            line(u-6,6+h*2,u+12,7,base)
            rect(u-5,6,2,2,P.dark)
        case (.camp,_):
            line(u-8,5,u+3,14,base)
            line(u-7,5,u+4,14,P.wood)
            line(u+8,5,u-2,12,base)
            for j in 0..<5 { rect(u-4+j,6,1,6-j,0xaf7453) }
        case (.village,_):
            rect(u-9,5,3,9,base)
            rect(u-8,6,1,6,P.cedar)
            line(u-10,12,u+9,6,base)
            line(u-10,13,u+9,7,rust)
            line(u-12,5,u-3,10,P.wood)
            for i in 0..<5 { rect(u-3+i*2,9-i/2,2,1,P.canvas) }
        case (.kingdom,_):
            let h = major ? 4 : 2
            for j in 0..<h {
                for k in 0..<(h-j) {
                    let a = u-12+6*k+(j%2)*2, b = 6+j*3
                    rect(a,b,6,3,base)
                    rect(a,b,5,2,k%2 == 0 ? 0x906457 : 0xa46b52)
                }
            }
            line(u+1,9,u+11,6,P.dark)
            line(u+3,11,u+12,8,0x538286)
        case (.steam,_):
            rect(u-8,5,5,9,base)
            rect(u-7,6,2,8,rust)
            rect(u-9,12,6,2,P.slate)
            for i in 0...3 { line(u-8,13+i,u+2,10+i,i == 3 ? ash : base) }
            rect(u,10,3,5,P.iron)
            line(u+2,6,u+12,11,P.wood)
            rect(u+7,6,2,4,rust)
        case (.electric,_):
            box(u-8,5,6,10,ash,base)
            rect(u-7,6,2,8,P.iron)
            line(u-6,14,u-5,18,rust)
            line(u-4,14,u,17,rust)
            for k in 0..<4 { line(u-4,11+k,u+12,5+k,k == 3 ? P.pale : P.slate) }
            rect(u+4,8,3,2,base)
        case (.orbital,_):
            trim(u-14,5,27,P.iron)
            rect(u-8,7,14,2,0x787097)
            rect(u+3,8,4,2,0x9f9ab3)
            rect(u-10,6,3,8,P.plum)
            rect(u-9,7,1,7,P.pale)
            line(u-10,13,u-4,9,P.iron)
            rect(u+8,7,4,4,base)
            rect(u+9,9,2,2,age<100 ? P.coral : P.slate)
        }
        if moss > 8 {
            for j in 0..<min(12,moss/6) {
                let n = fleck(v+j*11)
                let a = u-w+n%(2*w)
                let h = min(10,moss/8,2+n%9)
                line(a,5,a-2,5+h,P.leaf)
                rect(a-3,4+h,2,2,0x8bad4e)
                rect(a,4+h/2,2,1,P.lime)
                if moss > 60 && j%3 == 0 { dot(a-3,6+h,P.honey) }
            }
        } else if age < 120 {
            for i in 0..<4 where (age+i*19)%17 < 4 { dot(u+i*5-8,7+(age+i)%6,P.coral) }
        }
    }
}

extension Raster {
    /// One physical memento survives an epoch. A protected story takes
    /// precedence over the material normally left behind by its era.
    private mutating func keepsake(_ relic: Relic, x u: Int, phase: Int) {
        let stone: Ink = 0xa0998c
        let glint = phase%24 < 4
        switch relic.story ?? 0 {
        case 1:
            blob(u,7,4,3,P.slate)
            rect(u-2,8,4,1,stone)
            line(u+1,7,u+6,5,P.canvas)
        case 2:
            rect(u,5,2,10,P.bark)
            line(u,14,u+6,11,P.blue)
            line(u+6,11,u+10,12,P.aqua)
        case 3:
            for dx in [-4,0,4] { rect(u+dx,5,2,7,P.wood) }
            line(u-4,6,u+5,10,P.cedar)
        case 4,6:
            rect(u-3,5,7,3,P.slate)
            box(u-2,7,5,6,P.gold,P.wood)
            if relic.story == 6 { rect(u,10,1,3,P.slate) }
        case 5:
            rect(u,5,1,9,P.iron)
            rect(u-3,11,7,1,P.cedar)
            line(u-4,13,u-4,9,P.coral)
        case 7:
            line(u-6,4,u+3,7,P.bark)
            line(u,4,u+8,7,P.bark)
            rect(u+4,7,3,1,P.wood)
        case 8:
            blob(u,8,4,3,P.cedar)
            rect(u-2,10,5,3,P.wood)
            rect(u-2,11,5,1,P.gold)
            rect(u-3,8,7,1,P.aqua)
        case 9:
            box(u-3,5,8,7,P.canvas,P.wood)
            for i in [0,2,5] { dot(u-2+i,8,P.bark) }
        case 10:
            blob(u,8,5,4,P.dark)
            line(u-3,8,u,11,P.iron)
            line(u,11,u+3,9,P.iron)
            dot(u-3,8,P.aqua); dot(u,11,P.snow); dot(u+3,9,P.honey)
        case 11:
            rect(u-5,5,11,6,P.wood)
            rect(u-4,6,9,4,P.canvas)
            rect(u-3,7,7,1,P.wood)
        default:
            switch relic.era {
            case .camp:
                rect(u-3,5,7,2,P.wood)
                rect(u-2,7,4,2,P.gold)
            case .village:
                blob(u,7,3,2,P.cedar)
                rect(u-2,9,5,2,P.bark)
                line(u-1,6,u+1,9,P.honey)
            case .kingdom:
                rect(u-5,5,11,3,P.bark)
                rect(u-4,6,8,2,P.cedar)
                rect(u-5,8,4,2,P.brick)
            case .steam:
                circle(u,8,4,P.dark)
                circle(u,8,3,P.iron)
                circle(u,8,2,P.slate)
                dot(u,8,P.cedar)
            case .electric:
                rect(u-2,4,5,9,P.slate)
                rect(u-3,10,8,3,P.iron)
                rect(u,12,3,3,P.slate)
                line(u,14,u+3,16,P.cedar)
            case .orbital:
                trim(u-9,4,19,P.iron)
                rect(u-7,6,3,5,P.slate)
                rect(u-4,6,9,2,P.plum)
                rect(u+5,5,3,2,P.coral)
            }
        }
        if glint { rect(u-1,15,3,1,P.honey); rect(u,14,1,3,P.snow) }
    }
}
