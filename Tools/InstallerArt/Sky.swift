import Foundation
import PixelArt
import WorldCore

// Coordinates start at the waterline and use the same bottom-up raster as the game.
func blend(_ a: Ink, _ b: Ink, by fraction: Double) -> Ink {
    let weight = UInt32(max(0,min(256,Int((fraction*256).rounded()))))
    let inv = 256 - weight
    let rb = ((((a & 0xff00ff) &* inv) &+ ((b & 0xff00ff) &* weight)) >> 8) & 0xff00ff
    let g = (((a & 0xff00) * inv + (b & 0xff00) * weight) >> 8) & 0xff00
    return rb | g
}

extension Raster {
    mutating func spark(_ x: Int, _ y: Int, size: Int, color: Ink) {
        if size > 0 {
            let c = blend(read(x,y),color,by:0.52)
            rect(x-size,y,size*2+1,1,c)
            rect(x,y-size,1,size*2+1,c)
        }
        dot(x,y,color)
        if size > 1 {
            rect(x-1,y,3,1,color)
            rect(x,y-1,1,3,color)
        }
    }

    mutating func glow(_ x: Int, _ y: Int, radius: Int, color: Ink, power: Double) {
        for j in max(0,y-radius)...min(height-1,y+radius) {
            for i in max(0,x-radius)...min(width-1,x+radius) {
                let q = Double((i-x)*(i-x)+(j-y)*(j-y))/Double(radius*radius)
                if q < 1 { dot(i,j,blend(read(i,j),color,by:(1-sqrt(q))*(1-sqrt(q))*power)) }
            }
        }
    }

    mutating func satellite(_ x: Int,_ y: Int) {
        let rail: Ink = 0x95d9dd
        line(x-12,y-3,x+12,y+3,rail)
        for side in [-1,1] {
            for i in 0..<9 {
                let u = x + side*(6+i), v = y + side*(i/4+2)
                rect(u,v-3,1,7,0x102545)
                rect(u,v-2,1,5,i%4 == 0 ? 0x65acd6 : 0x28679b)
                dot(u,v,i%4 == 0 ? 0x9de6e7 : 0x458acf)
                dot(u,v+3,0x94d5ea)
            }
        }
        box(x-4,y-4,9,9,0xb77242,0x122b45)
        rect(x-3,y,6,4,0xffdb83)
        rect(x-3,y+3,4,1,0xfffcd6)
        box(x-2,y-2,5,5,0x22577b,0xe7f8ee)
        dot(x-1,y+1,0xaafeff)
        line(x+2,y-3,x+4,y-7,0x6e97a9)
        line(x+1,y-7,x+5,y-6,0xa2dce2)
        line(x+1,y-6,x+3,y-5,0xd8f1df)
        dot(x+4,y-9,0xffc05c)
        rect(x-1,y+5,1,3,0x98d7db)
        rect(x-2,y+7,2,2,0xff865c)
    }

    mutating func dawnSky(frame: Int) {
        let colors: [(Int,Ink)] = [
            (0,0xffbb81),(49,0xffb681),(68,0xffd393),(86,0xb0ccaf),
            (114,0x538983),(142,0x2f6668),(177,0x1f4853),(214,0x132e39),(240,0x0a202b)
        ]
        for (a,b) in zip(colors,colors.dropFirst()) {
            for y in a.0..<b.0 {
                let c = blend(a.1,b.1,by:Double(y-a.0)/Double(b.0-a.0))
                rect(0,y,width,1,c)
            }
        }
        glow(79,68,radius:123,color:0xff9a67,power:0.83)
        glow(345,97,radius:145,color:0x326f78,power:0.44)
        var stars = Dice(seed:1206)
        for i in 0..<250 {
            let x = stars.pick(width), y = 118+stars.pick(122)
            if (123...255).contains(x) && (120...233).contains(y) { continue }
            if y < 175 && (abs(x-93)<38 || abs(x-287)<38) { continue }
            let t = Double(stars.pick(150)+52)/256.0 * min(1.0,Double(y-118)/59)
            let ink: Ink = i%7 == 0 ? 0xffdf9c : 0xc5e9f0
            dot(x,y,blend(read(x,y),ink,by:t))
        }
        for (i,p) in [(21,156),(34,211),(59,177),(91,224),(119,192),(135,219),(242,180),(259,212),
                      (270,159),(292,219),(319,185),(353,208),(366,162),(174,231),(203,181)].enumerated() {
            let big = i%3 == 1
            let ink: Ink = i%3 == 2 ? 0x98eeeb : 0xffdc8a
            glow(p.0,p.1,radius:big ? 8 : 4,color:ink,power:0.42)
            spark(p.0,p.1,size:big ? 2 : 1,color:ink)
        }
        for i in 0..<41 {
            let x = 59+i, y = 197+i*19/41
            dot(x,y,blend(read(x,y),0xe9f5db,by:Double(41-i)/50))
        }
        spark(59,197,size:2,color:0xffedb8)
        // A dotted arc leads to the old satellite without crossing the title.
        for x in stride(from:262,to:381,by:4) {
            let dx = Double(x-358)
            let y = 214 - Int((dx*dx)/282.0)
            dot(x,y,blend(read(x,y),0xa2ecdc,by:0.58))
        }
        satellite(322,210)
        glow(326,201,radius:8,color:0xffdc73,power:0.32)
        if (frame/4)%3 == 0 { spark(326,201,size:1,color:0xffea93) }
        // Low warm sun, intentionally fragmented at the horizon.
        glow(63,66,radius:52,color:0xffefa2,power:0.74)
        circle(63,66,17,0xffd575)
        circle(63,66,16,0xfff0a5)
        circle(63,68,14,0xfff8c9)
        rect(43,68,13,1,0xffdf87)
        rect(68,62,17,2,0xffd081)
        rect(44,59,36,1,0xffc472)
        // Thin, stepped lit clouds. Keep the vertical passages under the icons quiet.
        for (x,y,w) in [(3,111,37),(27,96,34),(6,91,55),(87,77,48),(136,94,26),(169,81,55),
                        (229,87,26),(291,86,26),(348,102,55),(312,76,38),(333,94,41)] {
            let tint: Ink = x < 220 ? 0xffecc0 : 0xe2eee6
            let c = blend(read(x,y),tint,by:0.46)
            rect(x-w/2,y,w,1,c)
            rect(x-w/3,y+1,w/2,1,c)
            rect(x-w/5,y+2,w/5,1,c)
            rect(x+3,y-2,w/3,1,blend(read(x,y-2),tint,by:0.29))
        }
        for (i,p) in [(111,88),(122,92),(135,91)].enumerated() {
            let u = p.0 + frame/4
            let lift = [2,1,0,-1,-2,0,1,2][(i+frame/2)%8]
            line(u-3,p.1+lift,u,p.1,0x4c6e77)
            line(u,p.1,u+3,p.1+lift,0x4c6e77)
        }
    }
}
