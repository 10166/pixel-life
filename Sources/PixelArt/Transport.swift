import Foundation
import WorldCore

extension Raster {
    static func caravan(_ era: Era, _ phase: Int) -> Raster {
        var r = Raster(width:56, height:23)
        let bounce = (phase%4)/2
        let u = 37
        if era >= .steam {
            let color: Ink = era == .orbital ? P.plum : P.sea
            let body: Ink = era == .orbital ? P.ice : 0xffb23b
            r.box(15, 2, 25, 5, body, color)
            if era == .orbital {
                r.rect(18,0,18,1,P.signal)
                r.module(19, 6, 15, 9, accent:P.neon)
                r.rect(34,7,2,4,P.slate)
                r.dot(35,11,P.red)
            } else {
                for x in [19,35] { r.circle(x,2,2,P.edge); r.dot(x,2,P.iron) }
                r.box(30,6,8,5,P.glass,P.edge)
                r.rect(17,7,12,5,P.sea)
                r.rect(18,10,10,1,P.ice)
            }
            r.dot(38,4,P.lamp)
            return r
        }
        if era == .village || era == .kingdom {
            let y = 5 + bounce
            r.rect(5,y,27,2,P.bark)
            r.box(6,y+2,20,7,P.cedar,P.bark)
            if era == .village {
                for i in [9,14,20] { r.blob(i,13+bounce,3,2,P.gold) }
                r.rect(8,10+bounce,16,1,P.canvas)
            } else {
                r.box(7,y+6,17,7,P.window,P.wood)
                r.eaves(15,y+12,10,3)
            }
            for i in [9,22] {
                r.circle(i,4,4,P.bark)
                r.circle(i,4,3,P.cedar)
                r.circle(i,4,2,P.dark)
                for j in 0..<4 {
                    let end = r.orbit(i,4,3, Double(j)*Double.pi/2 + Double(phase)*Double.pi/8)
                    r.line(i,4,end.0,end.1,P.canvas)
                }
            }
        }
        let fur: Ink = era == .village ? 0xa46d42 : (era == .kingdom ? 0x663d36 : 0xaa5633)
        let step = [0,1,2,1,0,-1,-2,-1][phase % 8]
        for i in [0,1] {
            let x = u + (i==0 ? -5 : 5)
            let dx = i==0 ? step : -step
            r.line(x,8,x+dx,0,P.bark)
            r.line(x+2,7,x+1-dx,1,P.wood)
        }
        r.blob(u,9+bounce,8,3,P.bark)
        r.blob(u,10+bounce,7,3,fur)
        for i in 0...3 { r.line(u+4+i,10,u+7+i,16+bounce, fur) }
        r.blob(u+10,15+bounce,4,2,fur)
        r.rect(u+12,13+bounce,3,2,P.canvas)
        r.dot(u+11,16+bounce,P.edge)
        r.rect(u+8,17+bounce,1,3,P.bark)
        r.line(u-7,11,u-10,6+bounce,P.bark)
        r.line(u-7,12,u-11,7+bounce,P.bark)
        if era == .camp {
            r.box(u-5,10+bounce,9,6,P.canvas,P.bark)
            r.rect(u-1,11+bounce,1,5,P.cedar)
        } else if era == .village {
            r.line(u+8,17+bounce,u+6,19+bounce,P.snow)
            r.line(u+11,17+bounce,u+14,19+bounce,P.snow)
        } else {
            r.rect(u-3,12+bounce,7,2,P.coral)
            r.rect(u+6,12+bounce,1,4,P.gold)
        }
        return r
    }

    static func boat(_ era: Era, phase: Int) -> Raster {
        var r = Raster(width:27, height:14)
        if era < .electric {
            let shape: Ink = era == .steam ? P.slate : P.wood
            r.rect(3,0,21,2,shape)
            r.rect(1,2,25,2,shape)
            r.trim(0,3,27,P.gold)
            if era == .village {
                r.rect(9,5,1,7,P.bark)
                r.line(11,6,17,12,P.bark)
                r.line(10,7,2+phase%3,1,P.canvas)
            } else {
                r.box(7,4,12,5,P.window,P.bark)
                r.trim(5,8,16,era == .kingdom ? P.slate : P.iron)
                r.rect(12,4,1,4,P.wood)
                if era == .steam { r.rect(17,9,3,5,P.edge); r.rect(17,12,3,1,P.coral) }
            }
        } else {
            r.rect(3,0,21,2,P.sea)
            r.rect(1,2,25,2,P.snow)
            r.rect(3,4,19,3,P.dark)
            r.rect(4,5,17,1,era == .orbital ? P.neon : P.signal)
            r.trim(6,7,15,P.ice)
            r.dot(24,3,P.lamp)
        }
        return r
    }

    mutating func traffic(_ world: World, _ s: SceneInput, _ weather: Weather, phase: Int) {
        let path = Corridor(width:width)
        let t = s.reduced ? 0 : s.time
        func tone(_ x: Int, _ width: Int) -> Sunlight {
            Sunlight(hour:s.uniformNoon ? 12 : s.light.local(at: Double(x)/Double(width)),weather:weather)
        }
        let era = world.era
        if era != .steam && era != .electric && s.witness?.action != .pasture {
            let period: Double = era == .orbital ? 19 : (era == .kingdom ? 48 : 67)
            let p = Light.wrap(0.13 + t/period)
            let forward = p < 0.5
            let progress = forward ? p*2 : 2-2*p
            let u: Int
            if era == .orbital {
                u = path.center(17) + Int(progress * Double(path.center(21)-path.center(17)))
            } else if world.ferryOnly {
                // The cart turns back on the east bank while the ferry is in service.
                let ramp = path.riverEnd + 19
                u = ramp + Int(progress * Double(path.center(18)-ramp))
            } else {
                u = Int(Double(width) * (0.048 + progress * (era == .camp ? 0.18 : 0.74)))
            }
            let crossing = u > path.riverStart-5 && u < path.riverEnd+5
            let y = crossing ? (era == .kingdom ? 12 : 8) : 5
            place(.caravan(era, phase), u, y, tone(u, width), flip:!forward)
        }
        if era >= .village {
            let u = path.riverStart + (path.riverEnd-path.riverStart)/2
            let span = max(0, (path.riverEnd - path.riverStart) / 2 - 13)
            let x = u + Int(Double(span) * cos(t/4))
            let occupied = s.meeting?.scene == .ferry || s.meeting?.scene == .bread
            if !occupied && world.ferryOnly && s.vignette?.id != 1 {
                place(.boat(.village,phase:phase),x,1,tone(x,width),flip:sin(t/4)>0)
            }
            if era == .electric || era == .orbital {
                if !occupied { place(.boat(era, phase:phase), x, 1, tone(x,width),flip:sin(t/4) > 0) }
            } else {
                let c = (path.coast+width)/2
                let v = c + Int(Double((width-path.coast)/2-14) * sin(t/8))
                place(.boat(era, phase:phase), v, 2, tone(v,width),flip:cos(t/8)<0)
            }
        }
    }
}
