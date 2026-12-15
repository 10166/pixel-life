import Foundation

extension Raster {
    /// A sightseeing lift climbs each support. Gardens hang from the
    /// suspended gallery, with a service capsule crossing behind the cable.
    mutating func skywalk(at x: Int, _ phase: Int) {
        for side in [-1,1] {
            let u = x+side*17
            let h = side<0 ? 32 : 26
            for j in 0...h {
                let a = max(2,6-j/6)
                rect(u-a,j,2*a+1,1,Port.dusk)
                rect(u-a+1,j,a+1,1,Port.shell)
                rect(u+1,j,a-1,1,j%5 == 0 ? P.window : Port.sea)
                if j<h-1 { dot(u-a+1,j,Port.white) }
            }
            dot(u,h+1,P.red)
            line(u,h-1,x,21,Port.shade)
            line(u,h,x,22,Port.white)
            module(u-9,3,19,8)
            module(u-8,h-11,17,8,accent:P.lamp)
            let e = abs((phase+side*8+32)%32-16)
            box(u-2,1+e,5,5,Port.tide,Port.dusk)
            rect(u-1,3+e,3,2,P.lamp)
        }
        for j in -18...18 {
            let y = 15+j*j/106
            rect(x+j,y,1,6,Port.alloy)
            rect(x+j,y+2,1,3,j%5 == 0 ? Port.sea : Port.tide)
            dot(x+j,y+5,Port.white)
            dot(x+j,y+1,P.signal)
        }
        roofGarden(x-11,21,22,3)
        let u = x+abs(phase%48-24)-12
        box(u-3,17,7,4,Port.orange,Port.ember)
        rect(u-2,19,5,1,P.lamp)
        trim(x-12,2,25,Port.shell)
        for sign in [-1,1] { line(x+sign*9,0,x+sign*12,11,Port.shade) }
    }

    mutating func cleanRoom(at x: Int, _ phase: Int) {
        // Two gantry robots pass workpieces across a sunlit glass foundry.
        for i in -23...23 {
            let top = 18+max(0,7-abs(i)/2)
            rect(x+i,0,1,top,Port.dusk)
            rect(x+i,9,1,top-10,i%6 == 0 ? Port.sea : 0x29506b)
            dot(x+i,top,Port.white)
            dot(x+i,top-1,Port.shade)
            if i%9 == 0 { rect(x+i,9,1,top-11,Port.tide) }
        }
        trim(x-25,8,51,Port.shell)
        for side in [-1,1] {
            let u = x+side*21
            rect(u-2,1,5,16,Port.alloy)
            rect(u-1,2,2,15,Port.white)
            rect(u-2,12,5,4,Port.ember)
            let d = abs((phase + (side<0 ? 0 : 12))%32-16)
            let a = x+side*13, b = x+side*(11-d/4), c = x+side*(2+d/3)
            let height = 17+d/4
            for i in -1...1 {
                line(a+i,10,b+i,height,i<1 ? Port.orange : Port.ember)
                line(b+i,height,c+i,14,i<1 ? Port.shell : Port.shade)
            }
            circle(b,height,2,Port.dusk)
            dot(b,height,P.lamp)
            rect(c-1,12,3,3,Port.orange)
            if d%4<2 { dot(c,11,P.signal) }
        }
        rect(x-13,10,27,2,Port.shade)
        for i in stride(from:-11,to:11,by:6) { rect(x+i+phase%5-2,10,3,1,Port.white) }
        module(x-26,0,53,9)
        box(x-7,0,15,9,Port.dusk,Port.shade)
        rect(x-6,6,13,1,P.lamp)
        for sign in [-1,1] {
            let u = x+sign*18
            rect(u,21,1,9,Port.alloy)
            rect(u-2,24,5,4,Port.shell)
            rect(u-2,25,5,1,Port.ember)
            dot(u,30,P.red)
        }
        let u = x+abs(phase%24-12)-6
        box(u-2,23,5,5,Port.orange,Port.alloy)
        trim(x-8,27,17,Port.white)
        rect(x-7,26,4,1,P.signal)
    }

    /// Three individually tracked fans. One slim glint follows the tilt, with
    /// no flashing surface. In reduced motion both tilt and glint remain fixed.
    mutating func solarArray(at x: Int, _ phase: Int) {
        for i in -1...1 {
            let u = x+i*16, top = 20-i*i*6
            rect(u-1,0,3,top,Port.alloy)
            rect(u-1,0,1,top,Port.shell)
            for side in [-1,1] { line(u,10,u+side*5,top,Port.shade) }
            let skew = (phase/8+6+i)%12
            for j in 0...12 {
                let slide = (j-6)*(skew<6 ? skew : 12-skew)/9
                let a = u-7+slide
                rect(a,top-3+j,15,1,Port.dusk)
                rect(a+1,top-3+j,13,1,j%4 == 0 ? Port.shade : 0x355693)
                if j%4 != 0 {
                    for k in 0...2 {
                        rect(a+2+k*4,top-3+j,3,1,k == skew/4 ? 0x4f9fd1 : 0x2b70b7)
                        dot(a+1+k*4,top-3+j,Port.alloy)
                    }
                }
                if j==12 { rect(a,top-3+j,15,1,Port.white) }
                dot(a,top-3+j,Port.light)
            }
            module(u-7,0,15,8,accent:P.signal)
        }
        rect(x-1,30,3,2,Port.orange)
        dot(x,32,P.lamp)
    }

    mutating func dish(at x: Int, _ phase: Int, _ v: Int) {
        let theta = (v%2 == 0 ? 0.63 : -0.57)+0.21*cos(Double(phase)*Double.pi/24)
        let cosine = cos(theta), sine = sin(theta)
        func point(_ i: Int, _ j: Int) -> (Int,Int) {
            let a = Double(i), b = Double(j)
            return (x+Int((a*cosine-b*sine).rounded()),15+Int((a*sine+b*cosine).rounded()))
        }
        for d in [-1,1] {
            for k in -1...1 { line(x+d*11+k,5,x+k,16,k == 0 ? Port.white : Port.alloy) }
        }
        module(x-16,0,33,8,accent:P.lamp)
        circle(x,14,4,Port.alloy)
        circle(x,14,3,Port.ember)
        circle(x,14,1,Port.white)
        for j in -15...15 {
            let p = point(j,10), q = point(j,j*j/23)
            let col = j < -5 ? Port.white : j<5 ? Port.shell : Port.shade
            for k in 0...1 {
                let b = point(min(15,j+k),10)
                line(q.0,q.1,b.0,b.1,col)
            }
            dot(q.0,q.1,Port.alloy)
            if j%6 == 0 { line(q.0,q.1,p.0,p.1,Port.shade) }
        }
        let apex = point(0,18)
        for (n,ink) in [(9,Port.tide),(10,Port.white)] {
            let a = point(-15,n), b = point(15,n)
            line(a.0,a.1,b.0,b.1,ink)
        }
        for i in [-12,0,12] {
            let p = point(i,10)
            line(p.0,p.1,apex.0,apex.1,i == 0 ? Port.white : Port.alloy)
        }
        blob(apex.0,apex.1,2,1,Port.ember)
        dot(apex.0,apex.1,phase%12<4 ? P.lamp : P.signal)
    }

    mutating func shuttle(at x: Int, _ phase: Int) {
        module(x-19,0,39,8)
        for side in [-1,1] {
            let u = x+side*13
            rect(u-1,6,3,11,Port.alloy)
            rect(u-1,6,1,11,Port.white)
            line(u,17,u+side*4,21,Port.white)
            dot(u+side*4,21,P.lamp)
        }
        trim(x-15,13,31,Port.white)
        let y = 16+abs(phase%32-16)/3
        for side in [-1,1] {
            rect(x+side*6-2,y,5,4,Port.alloy)
            rect(x+side*6-1,y-1,3,2,P.signal)
            rect(x+side*9-3,y+4,7,1,Port.orange)
            rect(x+side*10-2,y+5,5,1,Port.white)
        }
        bubble(x,y+3,5,5,0,garden:false)
        module(x-9,y,19,7,accent:P.lamp)
        rect(x-3,y+4,7,2,Port.sea)
        rect(x-2,y+5,4,1,Port.light)
    }
}
