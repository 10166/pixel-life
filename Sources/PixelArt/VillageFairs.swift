import Foundation
import WorldCore

extension Raster {
    /// A small permanent trace always fits in the ground, even between two
    /// crowded houses. A fair uses the same shape and accent at a larger scale.
    mutating func marker(_ rite: Custom, at x: Int, phase: Int) {
        rect(x,5,1,7,0x694143)
        switch rite {
        case .water:
            rect(x-1,10,3,3,0x43a9e3)
            dot(x,13,P.ice)
            dot(x-1,11,0xaaf8ff)
        case .light:
            box(x-2,9,5,5,0xffad3d,P.brick)
            rect(x,10,1,3,0xfffbbb)
        case .seeds:
            rect(x-3,9,3,2,P.leaf)
            rect(x+1,10,3,2,P.lime)
            rect(x-1,12,3,2,P.pink)
            dot(x,13,P.honey)
        case .kite:
            rect(x-2,11,5,1,0xe95a45)
            rect(x-1,10,3,3,P.coral)
            dot(x,13,P.honey)
            dot(x+1,8+phase%2,P.gold)
        case .vigil:
            rect(x-2,9,5,4,0x199687)
            rect(x-1,8,3,3,0x73e6c8)
            rect(x,10,1,2,P.ice)
        case .stones:
            rect(x-2,11,5,1,P.gold)
            rect(x,9,1,5,P.honey)
            dot(x,11,P.snow)
        }
    }

    mutating func festival(_ cue: CeremonyFrame, world: World, input: SceneInput,
                           weather: Weather, time t: Double) {
        let tile = world.tiles[cue.tile]
        guard let rite = tile.custom, let actor = rite.celebrant(in:world),
              let traveler = cue.position(width:width,reduced:input.reduced) else { return }
        let phase = Int(t*9)
        let u = cue.fairCenter(width:width)
        var sun = Sunlight(hour:input.uniformNoon ? 12 : input.light.local(at:tile.position),weather:weather)
        // Light reflected from the stalls catches faces and costumes.
        if sun.day < 140 { sun.day += (140-sun.day)*2/3 }
        let walking = !input.reduced && (t < 1.5 || t > 5.9)
        let pose: Pose = walking ? .walking : (rite == .kite || rite == .light ? .looking : .working)
        let person = Raster.person(era:world.era,pose:pose,phase:phase,job:actor.job,variant:actor.id,
                                   child:actor.child,close:input.closeUp,night:sun.lit,stage:actor.stage,homeland:world.homeland)
        let flip = t > 5.9
        let wood = sun.color(P.wood), canvas = sun.color(P.canvas)
        let spark: Ink = 0xffe789
        if tile.ground.water {
            trim(traveler-12,3,24,wood)
            rect(traveler-9,2,18,1,sun.color(P.bark))
            rect(traveler-6+phase%7,1,12,1,0x7cbcc0)
        }
        place(person,traveler,5,sun,flip:flip)
        if t < 0.83 || t >= 7.42 { return }
        let up = min(1,max(0,(t-0.83)/1.8))
        let down = min(1,max(0,(7.42-t)/1.52))
        let rise = up*down
        let hand = traveler+4
        let h = actor.child ? 11 : 14
        switch rite {
        case .water:
            // The leaf bends under the weight. Falling drops produce a pair
            // of widening rings which are clipped by the lip of the pots.
            for i in 0..<2 {
                let x = u+3+i*15
                box(x-4,5,9,7,sun.color(0xc57851),sun.color(P.bark))
                rect(x-5,10,11,2,canvas)
                rect(x-3,11,7,1,0x61cee0)
                rect(x-2,6,2,3,sun.color(0xf3a360))
                let k = (phase+i*5)%12
                let v = 24-k
                if k<10 {
                    rect(x,v,1,3,0x8ee1ff)
                    dot(x+1,v,0xffffff)
                } else {
                    dot(x-2-(k-10),13,0x8ee1ff)
                    dot(x+2+(k-10),13,0x8ee1ff)
                }
                let w = k%5
                rect(x-w,10,2*w+1,1,0x9decec)
            }
            line(hand,h,u+7,27,wood)
            for i in -9...11 {
                let y = 29 - (i*i)/26 + (phase%7 == 1 ? 1 : 0)
                rect(u+9+i,y,1,3,sun.color(i%4 == 0 ? P.lime : P.leaf))
                dot(u+9+i,y,0x79b35a)
            }
            line(u+9,28,u+6,33,sun.color(P.lime))
            for i in 0...3 {
                let x = u+2+i*6
                rect(x,33+(phase+i*2)%4,1,2,0x86cff0)
            }
        case .light:
            let start = u-20, end = u+29
            rect(start,5,2,24,wood)
            rect(end,5,2,24,wood)
            for i in 0..<4 {
                let left = start+12*i
                let height = [28,25,24,25,28][i]
                let right = [28,25,24,25,28][i+1]
                line(left,height,left+12,right,wood)
                let x = left + 6 + (phase/5+i)%2, y = min(height,right)-9
                let lit = rise > Double(i+1)*0.23
                rect(x,y+5,1,6,canvas)
                box(x-3,y,7,7,lit ? 0xf48333 : sun.color(P.brick),sun.color(P.bark))
                rect(x-2,y+1,5,5,lit ? 0xfbb83d : sun.color(P.wood))
                rect(x-1,y+1,2,5,lit ? spark : sun.color(P.cedar))
                rect(x,y-3,1,3,P.coral)
                if lit && phase%5 < 3 { dot(x+3,y+1,spark) }
            }
        case .seeds:
            for j in 0...6 {
                let x = u+j*5-2
                let flower = [P.pink,P.canvas,P.snow,P.honey][j%4]
                let size = max(0,Int((rise*13 - Double(j))*Double(j%3+2)/3.0))
                if size > 0 {
                    line(x,5,x-1,5+size,P.leaf)
                    rect(x-3,4+size/2,3,2,P.lime)
                    rect(x+1,6+size/2,2,2,P.leaf)
                }
                if size > 4 {
                    let v = x-1+(phase/4+j)%2, h = 5+size
                    rect(v-2,h,5,2,flower)
                    rect(v-1,h-1,3,4,flower)
                    dot(v,h,P.gold)
                }
                let k = (phase+3*j)%17
                if k <= 13 {
                    let distance = Double(k)/13
                    dot(hand+Int(distance*Double(x-hand)),h+Int(9*sin(.pi*distance)-distance*6),spark)
                }
            }
        case .kite:
            let a = t*2.05
            let x = u+14+Int(sin(a)*8)
            let y = 13+Int(rise*(17+2*cos(a)))
            line(hand,h,(hand+x)/2,(h+y)/2-2,canvas)
            line((hand+x)/2,(h+y)/2-2,x,y,canvas)
            for j in -6...7 {
                let k = max(0,6-abs(j))
                rect(x-k,y+j,2*k+1,1,P.edge)
            }
            for j in -5...6 {
                let k = max(0,5-abs(j))
                rect(x-k,y+j,k+1,1,P.brick)
                rect(x,y+j,k+1,1,j>0 ? 0xffc54d : P.coral)
                dot(x,y+j,spark)
            }
            rect(x-4,y,9,1,0xffe291)
            for i in 0..<8 {
                let u = x+Int(Double(i)*sin(a+Double(i)*0.4)/1.8)
                rect(u,y-i-5,1+i%2,1,i%2 == 0 ? P.pink : spark)
            }
        case .vigil:
            for sign in [-1,1] {
                let x = u+sign*17
                rect(x-1,5,3,20,wood)
                rect(x,6,1,17,canvas)
                let lift = Int(9*rise)
                let lamp = x-sign*5 + (phase/5)%2
                rect(lamp,12+lift,1,15-lift,wood)
                box(lamp-2,7+lift,5,6,0x37b8a2,0x224258)
                rect(lamp-1,8+lift,3,4,0xffec94)
                line(x,24,u,31,wood)
                line(x,26,u,33,0x73e4b9)
            }
            rect(u-21,24,43,2,0x298484)
            rect(u-20,26,41,1,0xb5fbd8)
            for i in -2...2 { rect(u+i*6,23,3,2,0x87e5bc) }
            if rise > 0.8 { rect(u-1,31,3,3,spark) }
        case .stones:
            let knots = [(0,12),(6,22),(16,18),(23,27),(33,23),(28,14)]
            var last: (Int,Int)?
            for (i,point) in knots.enumerated() {
                let x = u+point.0
                let y = 7+Int(Double(point.1-7)*rise)
                if let last, rise > 0.84 { line(last.0,last.1,x,y,0x948961) }
                last = (x,y)
                rect(x-1,y-1,3,3,P.gold)
                dot(x,y,P.snow)
                if (phase+i*3)%12 < 4 {
                    rect(x-3,y,7,1,spark)
                    rect(x,y-3,1,7,spark)
                }
                rect(x-1,5,3,2,sun.color(P.iron))
            }
        }
    }
}
