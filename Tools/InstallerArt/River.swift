import Foundation
import PixelArt
import WorldCore

extension Raster {
    // Poster highlights stay readable against the mountain range. Windows and
    // headlights keep their evening colours without darkening the whole vehicle.
    private func lanternLight(_ hour: Double) -> Raster {
        var art = illuminated(at:15)
        let evening = illuminated(at:18.4)
        for y in 0..<height {
            for x in 0..<width where read(x,y) != 0 {
                let special = read(x,y) & 0x00ffffff <= 0x010008
                let t = special ? 1.0 : min(0.45,max(0,hour-16)*0.135)
                art.dot(x,y,blend(art.read(x,y),evening.read(x,y),by:t))
            }
        }
        return art
    }

    mutating func coast() {
        // Layered ridges with warm-west/cool-east aerial perspective.
        let profiles = [
            [68,77,61,60,54,59,68,72,57,64,67,60,74,68,83,69,81,82,92,76],
            [63,57,53,46,43,46,60,50,48,62,55,50,57,63,62,72,66,71,65,74],
            [57,48,43,40,38,41,44,43,36,39,44,52,50,47,46,58,56,52,61,62]
        ]
        let warm: [Ink] = [0xba8b7a,0x866778,0x654f62]
        let cool: [Ink] = [0x478395,0x386786,0x254665]
        var dice = Dice(seed:49)
        for (j,points) in profiles.enumerated() {
            var shake = 0
            for x in 0..<width {
                let k = min(points.count-2,x/20), rem = x-k*20
                shake = max(-2,min(2,shake + dice.pick(3)-1))
                let top = (points[k]*(20-rem)+points[k+1]*rem)/20 + shake
                let sun = max(0.0,1-abs(Double(x)-63.0)/151)
                let c = blend(cool[j],warm[j],by:sun)
                let ridge = blend(c,read(x,top),by:0.32)
                for y in 30...top {
                    let d = Double(top-y)/Double(top-25)
                    dot(x,y,blend(c,read(x,y),by:0.42*d + (j == 0 ? 0.27 : 0)))
                }
                if points[k] < points[k+1] && shake >= 0 { rect(x,top-1,1,2,ridge) }
                if j == 2 && x%2 == 0 {
                    let h = 1+dice.pick(4)
                    rect(x,top-1,1,h,c)
                }
            }
        }
        // The distant skyline belongs to a later day.
        for x in stride(from:222,to:336,by:6) {
            let v = dice.pick(20)+7+max(0,14-abs(x-278)/2)
            let c: Ink = dice.pick(3) == 0 ? 0x35516b : 0x45677e
            rect(x,35,5,v,c)
            if dice.pick(3) == 0 { rect(x+2,v+35,1,5,c) }
            for h in stride(from:40,to:34+v,by:3) {
                if dice.pick(3) == 0 { dot(x+1,h,0xe2cb8e) }
                if dice.pick(3) == 0 { dot(x+3,h,0x96d0de) }
            }
        }
    }

    mutating func fir(_ x: Int, _ y: Int, _ h: Int, front: Bool = false) {
        let shade: Ink = front ? 0x10263d : 0x17384b
        let green: Ink = front ? 0x144345 : 0x226261
        let blue: Ink = front ? 0x18615b : 0x49815d
        let tip: Ink = front ? 0x36715e : 0xa5b250
        rect(x-1,y,3,h-5,0x493844)
        for j in 0..<4 {
            let at = y + h*(4+j*4)/20, wide = h*(31-j*5)/125
            let height = h*(40-j*5)/100
            for k in 0..<height {
                let d = max(0,(height-k)*wide/height)
                let drift = (k+2*j)%3
                rect(x-d,at+k,2*d+1,1,shade)
                if k > 1 { rect(x-d+drift/2,at+k,d+max(1,d/2),1,green) }
                if k>1 && drift != 0 { rect(x-d,at+k,max(1,d/2),1,blue) }
                if k % 5 == 2 { dot(x-d,at+k,tip) }
            }
        }
    }

    mutating func viaduct(_ frame: Int) {
        // The far bank and the water can be seen through the stone arches.
        rect(120,0,143,31,0x365769)
        rect(120,0,143,20,0x669196)
        rect(120,18,143,1,0xadd8ba)
        for x in 130...254 {
            let k = (x-130) % 30
            let a = k-15
            let h = abs(a) < 12 ? Int(sqrt(Double(144-a*a))) : 0
            let lo = h == 0 ? 0 : 9+h
            rect(x,lo,1,32-lo,0x393549)
            rect(x,lo+2,1,29-lo,0x6d5860)
            if h > 0 { dot(x,lo+2,0xc69875) }
            if h == 0 && k == 3 { rect(x,0,1,17,0x9d7363) }
            for v in stride(from:lo+5,to:31,by:4) where (x+v)%7 < 4 { dot(x,v,0x84625c) }
        }
        for x in stride(from:130,to:255,by:30) {
            rect(x-4,6,9,3,0x423d50)
            rect(x-4,8,9,1,0x967264)
            rect(x-3,21,7,5,0x525061)
            rect(x-3,25,7,1,0xca926b)
            rect(x,22,1,2,0xffbd58)
        }
        rect(126,28,131,2,0x403648)
        rect(126,30,131,1,0xe9b06b)
        rect(126,31,131,2,0x283143)
        for i in stride(from:126,to:256,by:4) { rect(i,32,2,1,0x9a6b56) }
        rect(126,33,131,1,0xb9b2aa)
        let train = Rail.steam.train(width:520,phase:frame+2).lanternLight(17.1)
        let origin = 156 + frame/6
        stamp(train,x:origin,y:34)
        for (i,p) in [(0,1,1),(-2,4,2),(-6,7,3),(-10,8,2),(-15,11,4),(-23,13,3),(-31,14,2)].enumerated() {
            let x = origin+67+p.0, y = 50+p.1
            let steam = blend(read(x,y),0xffe2c5,by:0.79 - 0.08*Double(i))
            blob(x,y,p.2+1,p.2,steam)
            if i>2 { rect(x-5,y+2,4,1,steam) }
        }
        glow(origin+71,42,radius:6,color:0xffcb66,power:0.55)
    }

    mutating func life(_ frame: Int) {
        var random = Dice(seed:350)
        func shelf(_ x: Int) -> Int {
            if x < 65 { return 35 }
            if x < 94 { return 32 }
            if x < 137 { return 36 }
            if x < 245 { return 0 }
            if x < 291 { return 34 }
            return 33
        }
        for x in 0..<width {
            let edge = shelf(x)
            guard edge>0 else { continue }
            let c: Ink = x<137 ? 0x66454a : 0x304159
            rect(x,0,1,edge,c)
            for _ in 0..<6 {
                rect(x,random.pick(max(1,edge-4)),random.pick(3)+1,2,random.pick(3) == 0 ? 0x35435a : 0x453d54)
            }
            rect(x,edge-6,1,5,0x3a6456)
            rect(x,edge-4,1,3,0x719342)
            rect(x,edge-2,1,2,0xd3bb52)
            rect(x,edge-7,1,random.pick(4),0x467246)
            if random.pick(4)==1 { rect(x,edge,1,random.pick(3),0x9ead53) }
        }
        for (x,h) in [(1,47),(14,54),(24,28),(90,19),(101,24),(140,16),(246,17),(289,23),(377,34)] {
            fir(x,max(32,shelf(x)),h)
        }
        func building(_ kind: Structure, _ variant: Int, _ hour: Double, _ home: Homeland? = nil) -> Raster {
            kind.sprite(variant:variant,phase:frame%24+5,homeland:home).lanternLight(hour)
        }
        stamp(building(.tent,1,16.9),x:40-36,y:35)
        stamp(building(.hut,0,17.1,.jiangnan),x:93-36,y:32)
        stamp(building(.mill,2,17.3),x:119-36,y:36)
        stamp(building(.apartments,0,18.0,.pacific),x:261-36,y:34)
        stamp(building(.habitat,1,18.3,.setouchi),x:282-36,y:34)
        stamp(building(.dish,1,17.5),x:309-36,y:33)
        stamp(building(.gantry,2,17.2),x:349-36,y:33)
        let shepherd = Raster.person(era:.camp,pose:.looking,phase:3,job:.sheep,variant:0,close:true)
        stamp(shepherd.illuminated(),x:48,y:35)
        stamp(Raster.sheep(phase:frame%8,grazing:true,bell:true).illuminated(),x:62,y:32,flip:true)
        stamp(Raster.person(era:.orbital,pose:.looking,phase:6,job:.observe,variant:0,child:true).illuminated(),x:320,y:33)
        // Grass overhangs the bridge piers.
        for x in [131,137,141,242,246,251] {
            blob(x,24,5,4,0x244c47)
            blob(x,27,4,2,0x53934d)
            rect(x-2,29,2,1,0xadd55e)
        }
    }

    mutating func water(_ frame: Int) {
        var dice = Dice(seed:2030)
        for y in 0..<14 {
            let c = blend(0x194968,0x478896,by:Double(y)/14)
            for x in 0..<width {
                let xx = x + (x/25 % 2 == 0 ? 1 : -1)*dice.pick(2)
                let reflection = read(xx,28-y)
                let color = blend(c,reflection,by:Double(y+6)/44)
                dot(x,y,color)
            }
        }
        for i in 0..<218 {
            let x = dice.pick(width), y = dice.pick(14)
            let sun = abs(x-65)<(10+2*(14-y))
            let c: Ink = sun ? (i%2 == 0 ? 0xf2b772 : 0xffe58d) :
                (i%3 == 0 ? 0x70b7af : (i%2 == 0 ? 0x205373 : 0x407e8d))
            rect(x+Int(sin(Double(i)+Double(frame)/6)*2),y,1+dice.pick(9),1,c)
        }
        // A closer bank frames the two lower corners and keeps the middle open.
        for side in [0,1] {
            for t in 0..<106 {
                let x = side == 0 ? t : width-1-t
                let h = max(0,22-t/4+dice.pick(4))
                guard h > 0 else { continue }
                rect(x,0,1,h,0x112c3c)
                rect(x,h-3,1,3,0x1f554d)
                rect(x,h-2,1,1,0x38815f)
                if dice.pick(4)==1 { rect(x,h-4,1,6,0x4c9462) }
                if dice.pick(6)==1 { dot(x,h+1,side == 0 ? 0xff9a54 : 0x9eedb3) }
            }
        }
        for (x,y,h) in [(0,15,57),(10,13,39),(372,8,34),(384,7,54)] { fir(x,y,h,front:true) }
        for (x,y) in [(16,33),(27,19),(29,23),(42,15),(49,29),(95,9),(311,13),(344,21),(362,26),(358,17),(367,40)] {
            glow(x,y,radius:4,color:0xffd960,power:0.45)
            dot(x,y,0xffed94)
        }
    }
}
