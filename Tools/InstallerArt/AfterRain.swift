import Foundation
import PixelArt
import WorldCore

extension Raster {
    /// North Gate sits on the far bank. Leave the high sky, sun, drag
    /// corridor and both Finder label rectangles clear of dark silhouettes.
    mutating func northGate() {
        let shadow: Ink = 0x294249, slate: Ink = 0x375352, top: Ink = 0x526658
        let gold: Ink = 0xffc46a
        var rng = Dice(seed:1096)
        for (x,y,w) in [(131,66,10),(144,76,11),(157,64,6),(186,74,11),(210,73,9),(228,66,9)] {
            let deep = blend(read(x,y),0x1a3b3d,by:0.52)
            let face = blend(deep,0xe4b26f,by:0.16)
            rect(x,40,w,y-40,deep)
            rect(x,40,4,y-40,face)
            rect(x+2,y,4,2,face)
            rect(x+w-3,y,1,3+rng.pick(6),deep)
            for u in stride(from:x+1,to:x+w-1,by:3) {
                for v in stride(from:46,to:y-1,by:5) {
                    if rng.pick(6) != 2 {
                        rect(u,v,2,3,blend(deep,shadow,by:0.4))
                        if rng.pick(12) == 1 { dot(u,v,gold) }
                    }
                }
            }
            for j in 0..<w where rng.pick(3) == 0 {
                let h = 1+rng.pick(7)
                rect(x+j,y-h,1,h+2,0x445d49)
                dot(x+j,y+2,0x8e9e61)
            }
        }

        // A steel radio tower in the gap between the title and the railway.
        let p = 203
        for sign in [-1,1] {
            line(p+sign*6,54,p,95,slate)
            for i in 0...4 {
                let w = 5-i
                line(p+sign*w,58+i*7,p-sign*(w-1),64+i*7,top)
            }
        }
        for j in 0..<3 { rect(p-6+j,68+j*9,13-j*2,1,shadow) }
        rect(p,84,1,17,shadow)
        rect(p-1,98,3,2,0xb65036)
        glow(p,100,radius:7,color:0xff9d3d,power:0.79)
        spark(p,100,size:1,color:0xfff6a6)
        rect(234,57,2,24,slate)
        rect(231,77,8,1,shadow)
        for i in 0...30 {
            let y = 85-i*(30-i)/31-i*8/30
            dot(p+2+i,y,0x465f59)
            if i%5 == 0 { rect(p+2+i,y-2,1,2,0x496351) }
        }
        for i in 0...23 {
            let y = 78-i*(23-i)/26+i/5
            dot(178+i,y,0x476055)
            if i%5 == 2 { dot(178+i,y-1,gold) }
        }

        rect(p-7,40,16,17,slate)
        rect(p-8,55,18,3,shadow)
        for u in [p-4,p+1,p+5] { rect(u,50,2,3,gold) }

        let c = 170
        rect(c-16,40,33,21,slate)
        rect(c-17,58,35,2,shadow)
        for i in 0..<6 { rect(c-16+i,60+i,33-2*i,1,i%3 == 0 ? top : slate) }
        for x in stride(from:c-13,to:c+15,by:5) {
            rect(x,49,3,7,shadow)
            rect(x,52,2,4,gold)
            dot(x,54,0xfff5ac)
        }
        rect(c-7,62,15,18,shadow)
        rect(c-6,63,13,16,0x97593c)
        rect(c-8,78,17,2,shadow)
        rect(c-7,80,15,1,top)
        for i in 0...4 { rect(c-6+i,81+i,13-2*i,1,slate) }
        rect(c,85,1,4,shadow)
        circle(c,71,6,shadow)
        circle(c,71,5,0xf5d896)
        line(c,71,c+3,74,shadow)
        line(c,71,c-2,69,shadow)
        for side in [-1,1] {
            rect(c+side*8,73,1,5,shadow)
            rect(c+side*8-1,71,2,3,0xe46c39)
            glow(c+side*8,72,radius:4,color:0xffb449,power:0.63)
        }
        for _ in 0...16 {
            let x = c-20+rng.pick(41)
            let y = 58+rng.pick(4)
            blob(x,y,2+rng.pick(3),2,0x314f42)
            rect(x,y+1,2,1,0x75884e)
            rect(x,y-5,1,5,0x3b5a45)
        }
        glow(c,71,radius:18,color:0xffbd5b,power:0.19)
    }

    /// Backlit ivy at the margins of the window, part of the background.
    mutating func eaves() {
        var dice = Dice(seed:706)
        for side in [1,-1] {
            let edge = side == 1 ? 0 : width-1
            let count = side == 1 ? 51 : 40
            let offset = side == 1 ? 2 : 4
            for n in 0..<count {
                let x = edge+n*side
                let height = 214+offset+Int(28*sqrt(Double(n)/Double(count)))
                if n < 20 || n%5 == 0 {
                    let stop = height-1-dice.pick(max(2,28-2*n/3))
                    rect(x,stop,1,height-stop,0x112f33)
                    for y in stride(from:height-2,through:stop,by:-4) {
                        let v = dice.pick(5)
                        let shade: Ink = [0x1e4640,0x34604b,0x507451,0x345c44,0x234339][v]
                        let q = x + (dice.pick(2) == 0 ? 1 : -1)
                        rect(q-1,y,3,2,shade)
                        dot(q,y-1,shade)
                        if dice.pick(5)==1 { dot(q-1,y-1,0x98a55c) }
                    }
                }
                let y = height-4+dice.pick(5)
                blob(x,y,3,3,0x183b35)
                rect(x,height,1,max(0,240-height),0x102a2d)
                if dice.pick(4) == 0 { blob(x,y+5,3,2,0x16312e) }
                if n%4 == 0 { rect(x,y,2,1,0x457453) }
            }
            for i in 0...8 {
                let x = edge+(2+dice.pick(13))*side
                let y = 126+dice.pick(51)
                let c: Ink = i%3 == 0 ? 0xffce72 : 0x7ff7af
                glow(x,y,radius:3,color:c,power:0.5)
                dot(x,y,c)
            }
        }
    }
}
