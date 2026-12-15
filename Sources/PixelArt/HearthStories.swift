import Foundation
import WorldCore

extension World {
    /// The washed-out timber span is local to the ferryman's branch. Masonry
    /// in the next age closes the gap, but the family keeps its night service.
    var ferryOnly: Bool { era == .village && localLegend == 1 && alternateLegend }
}

extension Raster {
    /// Hang the only bell from the appropriate beam. This is drawn into the
    /// building so snow, construction and local light affect it as one piece.
    mutating func villageBell(on site: Structure, phase: Int, age: Double?) {
        let beam: (x:Int, y:Int)
        switch site {
        case .granary: beam = (52,17)
        case .woolDepot: beam = (62,13)
        case .mill: beam = (46,13)
        default: return
        }
        let x = beam.x, y = beam.y
        let swing: Int
        if let age, age >= 0, age < 2.2 {
            swing = Int((sin(age*14)*exp(-1.35*age)*3.4).rounded())
        } else { swing = phase%11 == 4 ? 1 : 0 }
        if site == .mill || site == .woolDepot {
            rect(x-5,y,9,2,P.bark)
            line(x-4,y-4,x,y,P.cedar)
        }
        line(x,y,x+swing,y-4,P.bark)
        box(x+swing-2,y-8,5,5,P.gold,P.bark)
        rect(x+swing-1,y-6,2,2,P.honey)
        trim(x+swing-3,y-9,7,P.honey)
        dot(x+swing,y-11,P.wood)
    }

    /// A little sparrow descends, lands with folded wings, pecks twice, then
    /// takes off as the child looks up. All poses stay inside the 40-pixel strip.
    mutating func sparrowVisit(_ world: World, at x: Int, time: Double, light: Sunlight,
                                close: Bool, changed: Bool) {
        let cycle = time.truncatingRemainder(dividingBy:5.5)
        let landing = changed ? (10,21) : (world.route == .pasture ? (25,21) : (16,24))
        let approach = max(0,1-cycle/1.02)
        let leaving = min(1,max(0,(cycle-2.46)/0.83))
        let perched = approach == 0 && leaving == 0
        let k = Int(cycle*10)
        let shift = Int(51*approach*approach + 47*leaving)
        let u = x + landing.0 + shift
        let bob = (perched && (k%8 == 1 || k%8 == 2)) ? -1 : 0
        let y = landing.1 + Int(8*approach+9*sin(leaving*1.6))
        if cycle < 3.29 {
            let outline = light.color(P.bark), wing = light.color(P.cedar)
            let side = leaving>0 ? 1 : -1
            rect(u-2,y+1,6,4,outline)
            rect(u-1,y+1,4,2,light.color(P.canvas))
            rect(u+side*2-1,y+3+bob,4,4,outline)
            dot(u+side*2+1,y+5+bob,light.color(P.snow))
            rect(u+side*4,y+3+bob,2,1,light.color(P.gold))
            line(u-side*2,y+2,u-side*6,y+4,outline)
            if perched {
                rect(u-2,y+2,4,2,wing)
                dot(u-1,y,outline)
                dot(u+1,y,outline)
            } else {
                let lift = [3,1,-2,1][k%4]
                line(u,y+3,u-side*4,y+3+lift,wing)
                line(u,y+4,u-side*5,y+3+lift,outline)
            }
        }
        if changed {
            for i in 0..<4 {
                let dx = Int(Light.wrap(cycle*0.35+Double(i)*0.27)*47)
                rect(x-32+dx,11+(i*7)%11,4,1,light.color(i%2 == 0 ? P.honey : P.leaf))
            }
        }
        let child = x + landing.0 + 12 + max(0,Int((0.85-cycle)*10))
        let pose: Pose = cycle < 0.85 ? .walking : .looking
        let art = Raster.person(era:.village,pose:pose,phase:k,job:.play,variant:5,
                                child:true,close:close,night:light.lit,homeland:world.homeland)
        place(art,child,5,light,flip:true)
    }

    mutating func brokenFootbridge(_ path: Corridor, tone: Sunlight, phase: Int) {
        let span = min(9,max(3,(path.riverEnd-path.riverStart)/6))
        for (u,direction) in [(path.riverStart,1),(path.riverEnd,-1)] {
            let end = u+direction*span
            rect(u-1,2,2,9,tone.color(P.bark))
            rect(u-1,10,2,2,tone.color(P.canvas))
            line(u-direction*3,6,end,6,tone.color(P.wood))
            line(u-direction*2,7,end,7,tone.color(P.gold))
            line(end,6,end+3*direction,3,tone.color(P.bark))
            line(end,7,end+3*direction,4,tone.color(P.cedar))
        }
        let u = path.center(World.fordTile)
        let ripple = phase%5
        rect(u-6+ripple,2,7,1,tone.color(P.pale))
        rect(u+3-ripple,4,5,1,tone.color(P.ice))
    }
}
