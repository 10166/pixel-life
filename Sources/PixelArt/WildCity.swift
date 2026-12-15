import Foundation
import WorldCore

// The old freight line is one continuous street. The distant roofline and
// abandoned buildings are drawn only when the light or the location changes.
enum Patina {
    static let night: Ink = 0x0a1b21
    static let dark: Ink = 0x112729
    static let glass: Ink = 0x416061
    static let rust: Ink = 0x9e4f36
    static let copper: Ink = 0xe3934e
    static let lamp: Ink = 0xffdc88
    static let white: Ink = 0xfff2c0
    static let grove: [Ink] = [0x102b2b,0x1d4337,0x315a3b,0x557c43,0x87a742,0xc0c966]
    static let moss: [Ink] = [0x182d2a,0x283e2e,0x496439,0x71873f,0x9bac52,0xdfce83]
    static let haze: [Ink] = [0x2c5451,0x3b6355,0x4b775c,0x628b66,0x7c9d6e,0xa8b877]
}

extension Raster {
    /// Paint into existing pixels only so a Dock light cannot tint the wallpaper.
    mutating func halo(_ x: Int, _ y: Int, _ radius: Int, _ color: Ink, _ gain: Int) {
        let low = max(0,x-radius), high = min(width,x+radius+1)
        let base = max(0,y-radius), top = min(height,y+radius+1)
        guard low < high, base < top, radius > 0 else { return }
        for u in low..<high {
            for v in base..<top {
                let d = (u-x)*(u-x)+(v-y)*(v-y)
                if d >= radius*radius { continue }
                let energy = gain*(radius*radius-d)/(radius*radius)
                let ink = read(u,v)
                if ink != 0 { dot(u,v,ink.mixed(color,energy*energy/gain)) }
            }
        }
    }

    /// Irregular leaf clumps with small pools of light. Every tuft has a
    /// stable seed in world space, even when only a sliver is visible.
    mutating func thicket(_ x: Int, _ y: Int, _ span: Int, _ h: Int,
                          _ p: [Ink] = Patina.grove, salt: Int = 0) {
        let seed = x*71+y*101+salt*499
        for i in -span...span {
            let f = fleck(seed+i/3)
            let crown = (h*(span*span-i*i))/(span*span+1)+f%3
            let deep = max(0,crown/2-(f>>5)%3)
            rect(x+i,y-deep,1,deep+crown,p[0])
            let l = crown*2/3 + (f>>8)%3
            rect(x+i,y+max(0,l/2)-2,1,2+l/2,p[1])
            rect(x+i,y+l-1,1,1+crown-l,p[2])
        }
        for i in 0..<(span*2+3) {
            let f = fleck(seed+i*7919)
            let u = f%(span*2+1)-span
            let v = (h*(span*span-u*u))/(span*span+1)
            let py = y + v - (f>>6)%(max(1,h/2)+1)
            let a = 2 + ((f>>9)%3)
            let w = 2+(f>>13)%4
            rect(x+u-1,py-1,w,2,p[a-1])
            rect(x+u,py,w-1,1,p[a])
            if (f>>16)%5 == 0 {
                dot(x+u-1,py+1,p[a+1])
                dot(x+u+1,py+2,p[a])
            }
            if i%3 == 1 { dot(x+u,py-3,p[1]) }
        }
    }

    mutating func ivy(_ x: Int, _ y: Int, _ span: Int, _ drop: Int,
                      _ leaves: [Ink] = Patina.grove) {
        for i in 0..<span {
            let seed = fleck((x+i)*317+y)
            if seed%7 == 0 { continue }
            let depth = 1 + (seed>>5)%max(1,drop)
            let lean = seed%2 == 0 ? 1 : -1
            var u = x+i
            for d in 0..<depth {
                let k = fleck(seed+d*7)
                if d%6 == 4 { u += k%3-1 }
                dot(u,y-d,leaves[1+k%2])
                if k%4 > 0 {
                    dot(u+lean,y-d,leaves[2+(k>>4)%2])
                    if d < 3 || k%9 == 2 { dot(u+lean*2,y-d+1,leaves[4]) }
                }
            }
        }
        for i in stride(from:0,to:span,by:5) {
            thicket(x+i+1,y,3,2+fleck(x+y+i)%3,leaves)
        }
    }

    mutating func waysideTree(_ x: Int, _ y: Int, _ h: Int, _ p: [Ink] = Patina.grove) {
        let side = fleck(x)%2 == 0 ? 1 : -1, r = max(1,h/12)
        for i in 0...r {
            line(x+i,y,x+side*3+i,y+h*2/3,i == r ? p[2] : p[0])
            line(x+side*3+i,y+h*2/3,x-side*2+i,y+h-2,p[0])
        }
        for i in 0..<9 {
            let f = fleck(x*13+i*525)
            let a = x + (f%max(1,h*3/4))-h*3/8
            let b = y+h/2+((f>>8)%max(1,h/2))
            let m = (a+x)/2
            line(x+side*2,b-h/3,m,b-4,p[0])
            line(m,b-4,a,b,p[1])
            thicket(a,b,3+h/9+f%6,2+h/10,p,salt:i)
        }
        thicket(x,y+h,4+h/4,2+h/8,p)
    }

    mutating func looseWire(_ x: Int, _ y: Int, _ end: Int, _ top: Int, sag: Int,
                            ink: Ink, green: Bool = false) {
        let w = end-x
        guard w > 0 else { return }
        var prior = y
        for u in 0...w {
            let v = y + (top-y)*u/w - (4*sag*u*(w-u))/(w*w)
            if green && u%17 == 2 && fleck(u+x)%3 == 0 { ivy(x+u,v,3,8) }
            line(x+u,prior,x+u,v,ink)
            prior = v
        }
    }

    mutating func drownedSky(dawn: Bool, coast: Homeland, district: World? = nil, signal: LastLight? = nil) {
        let blue: Ink = dawn ? 0x497c8c : 0x2c525f
        let mist: Ink = dawn ? 0xffcb86 : 0xafd3c3
        let sun: Ink = dawn ? 0xffe199 : 0xffecb4
        for y in 0..<height {
            let t = min(256,max(0,(height-y)*235/105))
            rect(0,y,width,1,blue.mixed(mist,t/9*9))
        }
        for i in 0..<350 {
            let n = fleck(i*1831)
            let x = (n%width), y = 50+(n>>6)%103
            let c = read(x,y).mixed(i%3==0 ? blue : mist,20+(n>>9)%31)
            let r = 4 + (n>>15)%38
            rect(x-r,y,r*2,2,c)
            rect(x-r/2,y+2,r,2,c)
            rect(x-r/3,y+4,r/2,1,c)
        }
        let sources = [83,448,904,1_118]
        for x in sources {
            let y = 102 + (x%21)
            halo(x,y,108,sun,dawn ? 218 : 144)
            halo(x,y,44,0xffedba,dawn ? 232 : 138)
            if dawn {
                for j in -11...11 {
                    let w = Int(sqrt(Double(132-j*j)))
                    rect(x-w,y+j,1+2*w,1,0xfff3cd)
                }
            }
            for j in 0..<7 {
                let u = x-33+fleck(x+j)%50
                let h = y + j*3 - 9
                rect(u,h,10+fleck(j)%36,1,read(u,h).mixed(mist,92))
            }
        }
        // Distant blocks appear through two bands of sea mist.
        for layer in 0..<2 {
            var x = -12
            while x < width {
                let n = fleck(431*x+89*layer)
                let w = 11+n%(layer == 0 ? 23 : 32)
                var top = (layer == 0 ? 76 : 46) + (n>>5)%(layer == 0 ? 52 : 46)
                if sources.contains(where:{ abs($0-x-w/2) < 30 }) { top -= 18 }
                let a = max(0,min(width-1,x+w/2))
                let face = read(a,top).mixed(layer == 0 ? 0x38515c : 0x1b3e48,layer == 0 ? 71 : 143)
                let edge = face.mixed(0x203943,42)
                rect(x,22,w,top-22,face)
                rect(x,22,w/3,top-22,edge)
                if n%3 == 2 {
                    rect(x+3,top,w/2,5,edge)
                    rect(x+6,top,1,12,face)
                } else {
                    for j in stride(from:1,to:w-2,by:4) { rect(x+j,top,1,fleck(x+j)%5,edge) }
                }
                if layer > 0 || n%4 == 1 {
                    for i in stride(from:x+2,to:x+w-1,by:4) {
                        for j in stride(from:35,to:top-2,by:6) where fleck(i+j)%5 != 0 {
                            rect(i,j,2,3,edge.mixed(face,(i+j)%3==0 ? 168 : 35))
                        }
                    }
                }
                x += w+3+n%9
            }
            for v in 20..<(layer == 0 ? 114 : 79) {
                let amount = max(0,(layer == 0 ? 118 : 82)-v)
                for u in 0..<width { dot(u,v,read(u,v).mixed(mist,amount*2)) }
            }
        }
        if let signal, let district { rememberedSkyline(district,signal) }
        // Leave the regional crossing visible behind the ruined station.
        for center in [110,443,928,1_171] {
            let c: Ink = dawn ? 0x955f43 : (coast == .pacific ? 0x89574c : 0x49686a)
            let left = center-40, right = center+41
            switch coast {
            case .pacific:
                for p in [left,right] {
                    rect(p-2,33,5,61,c)
                    rect(p-3,89,7,2,c)
                    rect(p-3,82,7,2,c)
                    rect(p,94,1,2,0xcc9968)
                }
                looseWire(left,91,right,91,sag:26,ink:c)
                line(left-32,57,left,91,c)
                line(right,91,right+32,57,c)
                for i in stride(from:4,to:90,by:6) {
                    rect(left+i,50,1,41-(104*i*(91-i))/(91*91),c)
                }
                rect(left-36,48,162,3,c)
            case .jiangnan:
                for k in 0..<4 {
                    let p = left+k*29
                    for d in -14...14 {
                        let arch = (d*d)/13
                        rect(p+d,50-arch,1,5+arch,c)
                    }
                }
                for i in -5...5 { rect(center+i*10,55,1,5,c) }
                rect(left-10,58,119,1,c)
                for k in 0..<4 {
                    let top = 72+9*k, span = 15-k*2
                    rect(left+9-span/2,top-7,span,7,c)
                    rect(left+9-span,top,span*2,2,c)
                    line(left+9-span-1,top+3,left+9-span+3,top,c)
                    line(left+8+span,top+3,left+6+span,top,c)
                }
                rect(left+9,99,1,10,c)
            case .setouchi:
                for k in 0..<3 {
                    let p = left+16+k*23
                    rect(p-7,38,13,20,c)
                    for j in 0...6 { rect(p-11+j,58+j,23-j*2,1,c) }
                    rect(p-10,56,21,2,c)
                    rect(p+10,50,3,3,0xa99263)
                }
                rect(right,39,4,45,c)
                for i in 0..<3 {
                    rect(right-4,79-7*i,8-i,3,c)
                    dot(right-5,80-7*i,0xd6ac74)
                }
                looseWire(left-26,79,right,84,sag:8,ink:c)
            }
        }
        for x in stride(from:0,to:width,by:8) {
            thicket(x,32+fleck(x)%12,11,8,Patina.haze)
        }
        rect(0,15,width,15,0x335355)
    }
}

extension Raster {
    /// The upper stories have lost their skin. Remaining floor plates, bent
    /// railings, stair wells and rooms don't share one rectangular roof line.
    mutating func derelict(_ x: Int, _ w: Int, _ top: Int, near: Bool, salt: Int) {
        let dark: Ink = near ? 0x112327 : 0x223f43
        let pane: Ink = near ? 0x1b383b : 0x365556
        let concrete: Ink = near ? 0x50605a : 0x607671
        let sill: Ink = near ? 0x72806b : 0x819584
        let brick: Ink = near ? 0x69473b : 0x745a47
        let shade: Ink = near ? 0x283d3e : 0x45635c
        let columns = max(1,w/13), floor = 15
        let high = max(1,(top-17)/floor)
        let lip = salt%2 == 1 ? 0 : 1
        for i in 0..<columns {
            let u = x+i*13
            let cut = (i == columns-1 || (i < 2 && lip == 1)) ? 1+fleck(salt+i)%2 : fleck(salt+i)%2
            let levels = max(1,high-cut)
            rect(u,18,13,levels*floor,dark)
            for j in 0..<levels {
                let y = 18+j*floor, n = fleck(u*51+j*199+salt)
                let side: Ink = n%7 == 2 ? brick : concrete
                let band = (n>>5)%3
                rect(u,y+2,13,12,(i%4 == 0 || n%5==0) ? shade : side)
                rect(u+2,y+5,10,8,dark)
                if band != 0 {
                    rect(u+3,y+6,8,6,pane)
                    rect(u+7,y+5,1,8,shade)
                    rect(u+2,y+8,10,1,shade)
                    rect(u+3,y+10,3,2,sill.mixed(pane,154))
                    if n%4 == 2 { line(u+6,y+11,u+4,y+7,dark) }
                } else {
                    rect(u+8,y+6,3,7,shade)
                    line(u+3,y+5,u+11,y+10,pane)
                }
                if n%7 == 0 {
                    rect(u-2,y+1,16,2,dark)
                    rect(u-2,y+2,16,1,sill)
                    for k in 0...4 { rect(u-2+k*3,y+3,1,4,shade) }
                    rect(u-2,y+6,16,1,concrete)
                }
                rect(u,y,13,1,dark)
                rect(u,y+1,13,1,shade)
                for k in 0...3 {
                    let p = fleck(n+k*971)
                    dot(u+p%13,y+3,shade)
                    rect(u+p%12,y+13,(p>>4)%4,1,sill)
                    dot(u,y+6+(p>>3)%7,dark)
                }
                if n%4 == 1 { ivy(u-3,y+3,4+n%8,9+n%17) }
            }
            let v = 18+floor*levels
            rect(u-1,v,15,2,shade)
            rect(u-1,v+2,15,1,sill)
            for k in 0..<5 {
                let f = fleck(k*9+u+salt)
                let h = 2+f%10
                rect(u+2*k,v,1,h,dark)
                line(u+2*k,v+h,u+2*k+3,v+h+4,dark)
                rect(u+2*k,v,3,(f>>4)%6,shade)
            }
            if i%3 != 1 { ivy(u,v+2,12,8+fleck(u)%24,Patina.moss) }
            if i%4 == 1 { waysideTree(u+3,v+1,17+fleck(u)%16) }
        }
        let outer = x + columns*13
        for j in 0...2 {
            let u = lip == 1 ? x+1+j*2 : outer-3-j*2
            let h = max(24,top-39-j*2)
            rect(u,20,1,h-20,dark)
            rect(u+1,20,1,h-20,j == 1 ? brick : shade)
            for k in stride(from:28,to:h,by:15) { rect(u-1,k,3,1,concrete) }
        }
        if high > 4 {
            let u = x+11
            for step in 0..<4 {
                let y = step*15+27
                let a = step%2 == 0 ? u : u+20
                let b = step%2 == 0 ? u+20 : u
                line(a,y,b,y+15,dark)
                line(a,y+1,b,y+16,dark)
                line(a,y+5,b,y+20,dark)
                rect(a-4,y,9,2,dark)
                rect(a,y,1,6,dark)
            }
            ivy(x+7,73,7,22)
        }
        thicket(x+5,24,13,11)
        thicket(outer-4,25,14,15,Patina.moss)
    }

    mutating func floodShelter(_ x: Int, _ y: Int, region: Homeland, lit: Int) {
        let dark = Patina.night
        // The station clock stopped at 07:12. A timber roof and improvised
        // bunks now straddle the ticket windows.
        rect(x-41,y+1,83,41,0x263b38)
        rect(x-37,y+8,77,28,0x7d593c)
        for i in stride(from:-37,to:40,by:7) {
            rect(x+i,y,2,35,0x3d3930)
            rect(x+i+2,y+1,1,34,0xa57745)
        }
        rect(x-14,y,27,30,dark)
        rect(x-12,y,23,25,0x915330)
        rect(x-11,y+2,20,21,0xd88036)
        rect(x-9,y+2,15,15,0xf7bc5e)
        rect(x-6,y+2,4,13,0xffdf91)
        rect(x+4,y+2,2,20,0x55382a)
        for i in [1,5,10] { rect(x-11,y+i,20,1,0x6a4129) }
        for i in [-31,-21,16,26] {
            box(x+i,y+7,9,15,lit > (i+31)/21 ? 0xfcb85d : 0x3a544d,dark)
            rect(x+i+4,y+7,1,15,dark)
            rect(x+i,y+15,8,1,dark)
            rect(x+i+1,y+18,3,2,lit > (i+31)/21 ? Patina.white : 0x758372)
            rect(x+i-1,y+5,11,2,0x30403a)
        }
        // Clock tower and water tank.
        rect(x-13,y+29,26,30,dark)
        rect(x-11,y+36,22,22,0x6c563d)
        rect(x-10,y+39,20,19,0xa98052)
        rect(x-12,y+57,24,2,0x384946)
        for i in -8...8 {
            let dy = Int(sqrt(Double(72-i*i)))
            rect(x+i,y+48-dy,1,dy*2+1,dark)
            let inner = max(0,dy-2)
            if abs(i) < 7 { rect(x+i,y+48-inner,1,2*inner+1,0xe4d099) }
        }
        line(x,y+48,x+5,y+50,dark)
        line(x,y+48,x-2,y+45,dark)
        dot(x,y+48,0xb25030)
        rect(x-17,y+59,34,3,0x203332)
        switch region {
        case .jiangnan:
            for i in 0..<6 { rect(x-16+2*i,y+61+i,33-4*i,1,i%2==0 ? 0x294448 : 0x476260) }
            for side in [-1,1] {
                line(x+side*11,y+62,x+side*19,y+66,dark)
                rect(x+side*15-2,y+51,5,6,0xc24929)
                rect(x+side*15-1,y+52,2,4,0xff9d4a)
                rect(x+side*15,y+48,1,3,0xf3a344)
            }
        case .setouchi:
            for i in 0...11 { rect(x-16+i,y+61+i,33-i*2,1,i%3 == 2 ? 0x385859 : 0x23393f) }
            rect(x-4,y+73,8,2,0xbe884a)
            rect(x+19,y+39,1,37,dark)
            for j in 0...1 {
                let b = y+72-j*7
                rect(x+20,b,13,4,j == 0 ? 0xc95b3c : 0x5c97a5)
                dot(x+22,b+2,Patina.white)
                line(x+31,b+2,x+35,b-1,0x903f33)
                line(x+31,b+2,x+35,b+4,0x903f33)
            }
        case .pacific:
            rect(x-14,y+61,28,5,0x863f30)
            rect(x-12,y+66,24,1,0xcb7543)
            rect(x-13,y+64,26,1,0x3c3d36)
            rect(x-9,y+62,16,1,0xddab75)
        }
        let tiles: Ink = region == .jiangnan ? 0x395358 : (region == .setouchi ? 0x283d4c : 0x98422f)
        let ridges: Ink = region == .pacific ? 0xca723b : 0x6f8273
        rect(x-48,y+24,96,5,dark)
        for i in 0..<11 {
            let c: Ink = i%3 == 0 ? tiles.mixed(dark,90) : tiles
            rect(x-48+i,y+29+i,97-2*i,1,c)
        }
        for i in stride(from:-40,to:48,by:7) {
            line(x+i,y+29,x+i*3/4,y+38,ridges)
        }
        rect(x-49,y+27,99,2,0xd5a066)
        rect(x-48,y+24,96,2,0x192c2a)
        for i in [-38,-15,13,37] { rect(x+i,y,3,25,dark); rect(x+i+1,y,1,22,0x996244) }
        rect(x-11,y+26,22,11,0x152e32)
        // District 15 is North Gate on the live map.
        rect(x-5,y+28,1,7,0xffd58a)
        rect(x-7,y+28,5,1,0xffd58a)
        rect(x-6,y+33,2,1,0xffd58a)
        for n in [28,31,34] { rect(x+1,y+n,6,1,0xffd58a) }
        rect(x+1,y+31,1,4,0xffd58a)
        rect(x+6,y+28,1,4,0xffd58a)
        switch region {
        case .jiangnan:
            for side in [-1,1] {
                for j in 0...11 {
                    let u = x + side*(42+j)
                    rect(u,y+26+j*j/15,1,5,0x1f373a)
                    dot(u,y+30+j*j/15,0xa1b595)
                }
                let u = x+side*32
                rect(u,y+15,1,10,0x472d24)
                rect(u-3,y+15,7,8,0xb7331e)
                rect(u-2,y+17,5,5,0xec5426)
                rect(u-1,y+17,2,4,0xffad44)
                rect(u,y+11,1,4,0xffb248)
                halo(u,y+19,9,0xff6831,73)
            }
        case .setouchi:
            rect(x-37,y+28,74,2,0xb23e2a)
            for i in -3...3 {
                if abs(i) > 1 {
                    rect(x+10*i,y+14,9,10,0x274252)
                    rect(x+10*i+3,y+18,4,2,0xf2d695)
                }
            }
        case .pacific:
            // Lumber water tank on the old maintenance shed.
            for a in [-43,-28] { rect(x+a,y+32,2,19,dark) }
            line(x-42,y+34,x-28,y+51,dark)
            line(x-42,y+51,x-28,y+34,dark)
            box(x-45,y+50,21,17,0x80523a,dark)
            for a in stride(from:-42,to:-24,by:4) { rect(x+a,y+51,1,15,0xb37040) }
            for a in [52,62] { rect(x-45,y+a,21,2,dark) }
            for a in 0...5 { rect(x-47+a*2,y+67+a,25-a*4,1,0x405350) }
        }
        ivy(x-47,y+32,17,17)
        ivy(x+26,y+34,18,18)
        ivy(x-35,y+40,15,6,Patina.moss)
        thicket(x-40,y+5,15,9)
        thicket(x+38,y+3,14,6)
        rect(x-14,y,29,2,0x6a6350)
        rect(x-12,y+2,24,1,0xd4a263)
        for dx in [-17,15] {
            rect(x+dx,y+21,3,3,Patina.white)
            halo(x+dx+1,y+22,10,0xff8f31,118)
        }
        halo(x,y+11,22,0xffb34a,62)
    }

    mutating func strandedTram(_ x: Int, _ y: Int, compact: Bool = false) {
        let d = Patina.night
        let h = compact ? 15 : 26, w = compact ? 47 : 96
        let left = x-w/2
        for i in 0..<w {
            let u = left+i, v = y+(compact ? i/18 : i/12)
            let q = compact ? 6 : 12
            let edge = i == 0 || i == w-1
            rect(u,v,1,h,edge ? d : 0xb06338)
            if edge { continue }
            rect(u,v,1,3,d)
            rect(u,v+3,1,2,0x7c3d2a)
            rect(u,v+5,1,1,0xdea050)
            rect(u,v+h-3,1,3,0x314447)
            rect(u,v+h-1,1,1,0x657b6d)
            if i%q>1 && i%q<q-1 {
                rect(u,v+h/2-1,1,h/2-2,d)
                if i%q>2 && i%q<q-2 { rect(u,v+h/2,1,h/2-5,0x345057) }
                if i%q == 4 { rect(u,v+h/2+2,1,3,0x678579) }
            }
            if i<w/5 { rect(u,v+4,1,3,d) }
        }
        if !compact {
            for k in 0...1 {
                let u = x+2+k*10
                box(u,y+8,10,18,0x6c4138,d)
                box(u+1,y+14,8,10,0x27403e,d)
                rect(u+4,y+9,1,4,0xd19151)
            }
            line(x-33,y+24,x-26,y+19,0xc3c499)
            line(x-27,y+20,x-30,y+15,0x73907d)
            line(x+7,y+31,x+24,y+46,d)
            line(x+24,y+46,x+8,y+54,d)
            rect(x+2,y+54,27,2,d)
            rect(x+33,y+22,9,3,0xf5c46d)
            for j in 0..<3 { ivy(x-26+j*20,y+h+j*2+3,12,12) }
            thicket(x-37,y+h,14,10,Patina.moss)
        }
        ivy(left+2,y+h-1,w/5,h/2)
        ivy(x+w/3,y+h+(compact ? 2 : 7),w/6,h)
        // Water laps over the lower windows on the subsided end of the
        // platform. The reflection breaks up around the submerged doors.
        let water = y+(compact ? 4 : 9)
        for i in (-w/2-8)...(w/2+5) {
            let f = fleck(i+89)
            let line = water + (i < 0 ? 0 : -i/16)
            for v in y...line {
                let depth = line-v
                let gleam = read(x+i+fleck(depth+7)%5-2,water+1+depth)
                let current = gleam.mixed(0x476a68,95+(f/13)%76)
                dot(x+i,v,current.mixed(0x122f36,depth*13))
            }
            if f%7 == 1 { rect(x+i,line,compact ? 2 : 5,1,0x86a593) }
        }
    }

    mutating func wreck(_ x: Int, _ y: Int, reverse: Bool) {
        var car = Raster(width:49,height:22)
        car.rect(1,4,46,8,0x803e2e)
        car.rect(7,11,27,5,0x803e2e)
        car.rect(10,16,21,2,0xb57447)
        car.rect(10,11,21,5,0x1c3134)
        car.rect(20,11,2,5,0x744335)
        car.line(33,16,38,11,0x73392b)
        car.rect(2,11,5,2,0xd7924d)
        car.rect(34,10,12,1,0xb77749)
        car.rect(41,7,5,2,0xdacf96)
        for u in [10,38] {
            car.box(u-4,1,8,7,0x273336,Patina.night)
            car.rect(u-1,3,3,3,0x60584a)
        }
        car.thicket(10,16,7,3)
        car.ivy(1,12,7,9)
        car.thicket(34,5,7,3,Patina.moss)
        stamp(car,x:x-24,y:y,flip:reverse)
    }
}

extension Raster {
    mutating func roofGarden(_ x: Int, _ y: Int) {
        let shade: Ink = 0x2c4d48
        let d = Patina.night
        rect(x-49,y,98,29,d)
        for i in stride(from:-46,to:46,by:16) {
            box(x+i,y+3,14,23,shade,0x54675c)
            rect(x+i+1,y+8,12,14,d)
            rect(x+i+4,y+11,4,10,0x314e4c)
            rect(x+i+5,y+11,1,10,0x6e8a73)
            rect(x+i+1,y+15,10,1,shade)
        }
        rect(x-52,y+26,104,3,0x7f8a6e)
        rect(x-52,y+24,104,2,0x213835)
        for k in 0...1 {
            let center = x-23+k*42
            for i in -21...21 {
                let h = 34-abs(i)*2/3
                rect(center+i,y+29,1,h,i%7==0 ? d : (i%3 == 0 ? 0x608e76 : 0x477760))
                rect(center+i,y+28+h,1,2,d)
                if i%5 != 0 { rect(center+i,y+30+h,1,1,0xa4b998) }
                if i%7 > 3 { rect(center+i,y+24+h,1,3,0x98b095) }
            }
            for i in 0...4 { thicket(center-17+i*8,y+36,5,6+i%3,Patina.moss) }
            rect(center-21,y+37,43,1,d)
            rect(center-21,y+48,43,2,d)
            for u in -4...4 { dot(center+u*4,y+34+fleck(u)%6,0xff7646) }
            rect(center,y+29,2,34,d)
            if k == 0 {
                for j in 0...2 { line(center-12+j,y+51,center-7+j,y+56,0x384d48) }
            }
        }
        ivy(x+16,y+31,32,21)
        ivy(x-47,y+32,25,16,Patina.moss)
        for i in 0...7 { rect(x-9,y+i*4,15,1,0x926040) }
        for i in [-9,5] { rect(x+i,y,1,33,0xc0a26a) }
        rect(x-1,y+59,1,23,d)
        rect(x,y+74,13,7,0xc75832)
        rect(x+1,y+77,11,1,Patina.lamp)
    }

    mutating func radioMast(_ x: Int, _ y: Int) {
        let dark = Patina.night
        for j in 0..<10 {
            let a = x+j/2
            let half = 12-j
            let bottom = y+10*j
            let steel: Ink = j%4 < 2 ? 0x934936 : 0x536865
            rect(a-half,bottom,half*2+1,2,steel)
            for side in [-1,1] {
                line(a+side*half,bottom,a-side*(half-1),bottom+10,steel)
                line(a+side*half,bottom,a+side*(half-1),bottom+10,dark)
                line(a+side*half+1,bottom,a+side*(half-1)+1,bottom+10,steel)
            }
            if j%3 == 1 {
                rect(a-half-4,bottom+9,half*2+9,2,dark)
                rect(a-half-4,bottom+11,half*2+9,1,0xbd8861)
                for i in [-1,1] { rect(a+i*(half+4),bottom+10,1,5,dark) }
            }
        }
        rect(x+4,y+99,2,15,dark)
        for j in [70,84,93] {
            rect(x-11,y+j,32,1,dark)
            rect(x-12,y+j-3,2,8,0x984c35)
            rect(x+20,y+j-5,2,10,dark)
        }
        line(x-35,y+10,x,y+68,dark)
        line(x+48,y+9,x+9,y+83,dark)
        box(x-40,y,42,28,0x785740,dark)
        rect(x-45,y+27,52,4,0x274243)
        rect(x-40,y+31,42,1,0xa37f57)
        for i in [-34,-25,-16] { box(x+i,y+10,8,12,0x436665,dark) }
        rect(x-6,y+1,9,18,dark)
        ivy(x-45,y+29,19,19)
        ivy(x-5,y+32,14,9)
        ivy(x-7,y+61,7,16)
        thicket(x-37,y+3,9,7)
    }

    mutating func oldLamp(_ x: Int, _ y: Int, left: Bool) {
        let sign = left ? -1 : 1
        rect(x,y,3,38,Patina.night)
        rect(x+2,y+2,1,34,0x555a43)
        for d in 0...1 {
            line(x,y+37+d,x+8*sign,y+46+d,Patina.night)
            line(x+7*sign,y+46+d,x+18*sign,y+46+d,Patina.night)
        }
        rect(x+sign*17-5,y+44,11,3,0x263735)
        rect(x+sign*17-3,y+44,7,1,0xad895d)
        if x%5 == 0 {
            box(x-3,y+23,10,12,0x865336,Patina.night)
            rect(x-1,y+30,6,1,0xdbac61)
            rect(x-1,y+27,4,1,0xdbac61)
        }
        ivy(x,y+19,3,13)
        thicket(x,y+2,7,6)
    }

    mutating func greenRoad() {
        let road: Ink = 0x223637
        rect(0,0,width,20,road)
        rect(0,19,width,2,0x172d30)
        for x in stride(from:0,to:width,by:23) {
            rect(x,20,22,1,0x626952)
            rect(x,17,21,1,0x354641)
        }
        for i in 0..<96 {
            let x = fleck(i*523)%width
            let v = 2+fleck(i*49)%11
            rect(x,v,5+fleck(i*8951)%38,1,0x2e4948)
            rect(x+3,v+1,3+fleck(i*33)%12,1,0x3d5951)
        }
        // Broken, displaced reflections. Copy a different depth at each
        // shoreline, with a glancing stripe of gold in front of the door.
        for (c,r) in [(45,53),(150,84),(324,52),(436,59),(539,36),(641,52),(813,38),(947,77),(1_070,55),(1_178,54)] {
            for i in -r...r {
                let u = c+i
                let f = fleck(u/5)
                let top = 13-(6*i*i)/(r*r) - f%3
                let base = max(0,1+(4*i*i)/(r*r)+(f>>6)%3)
                if base >= top { continue }
                for v in base...top {
                    let offset = fleck(v*341+u/9)%9-4
                    let reflected = read(u+offset,21+4*(top-v))
                    let amount = min(230,92+fleck(v/2+c)%61+abs(i)/3)
                    dot(u,v,reflected.mixed(road,amount))
                }
                if f%8 == 2 { dot(u,top,0x536c60) }
            }
        }
        for x in stride(from:4,to:width,by:31) {
            let n = fleck(x)
            if n%4 < 3 { rect(x,14,7+n%9,1,0x86734a) }
            if n%3 == 0 {
                line(x,16,x-3,12,0x122428)
                line(x-3,12,x+3,10,0x122428)
            }
        }
        for i in 0..<800 {
            let f = fleck(i*89513+52)
            let u = f%width, v = (f>>11)%19
            let ink: Ink = f%9 == 0 ? 0xb5a557 : (f%7 == 0 ? 0x698359 : 0x162727)
            rect(u,v,1+i%3,1,ink)
        }
        for x in stride(from:1,to:width,by:17) {
            if fleck(x)%3 == 2 { thicket(x,20,6,3) }
            if fleck(x)%4 == 1 { thicket(x,1,10,5,Patina.moss) }
        }
    }

    static func abandoned(_ place: LastLight, street: World?) -> Raster {
        var r = Raster(width:LastLight.length,height:LastLightCinema.height)
        r.drownedSky(dawn:place.ending != nil,coast:place.region,
                     district:street ?? World.filmTown(place),signal:place)
        for (i,x) in [6,91,241,300,354,399,619,668,748,901,985,1_157,1_201].enumerated() {
            if i%3 == 0 || i%3 == 1 {
                r.derelict(x-11,39+13*(i%3),89+fleck(x)%47,near:false,salt:i)
            }
            r.waysideTree(x+8,25,36+fleck(x)%31,Patina.haze)
        }
        for u in 410...515 {
            for v in 22...38 {
                let ink: Ink = place.ending == nil ? 0x779187 : 0xb49865
                let f = fleck(u/6+v*83)
                let offset = u + f%7 - 3
                let source = r.read(offset,39+2*(38-v))
                r.dot(u,v,source.mixed(ink,92+f%110))
                if f%7 == 2 { r.dot(u,v,ink.mixed(0xe5c783,67)) }
            }
        }
        for x in stride(from:5,to:r.width,by:23) {
            if (412...505).contains(x) || (860...941).contains(x) { continue }
            let k = fleck(x)
            if k%5 < 2 { r.waysideTree(x,22,26+k%30) }
            else { r.thicket(x,27,20,12+k%10) }
        }
        for (i,block) in [(0,65,170),(275,65,127),(323,65,184),(660,78,159),(724,39,84),(950,52,136),(1_195,65,173)].enumerated() {
            r.derelict(block.0,block.1,block.2,near:true,salt:i*21+3)
        }
        for x in [43,264,346,386,602,677,741,891,984,1_189] {
            r.waysideTree(x,20,50+fleck(x)%32)
        }
        for (a,y,b,z) in [(21,110,271,88),(61,89,226,72),(348,141,580,122),(371,117,580,114),
                          (580,122,693,113),(683,133,941,94),(953,95,1_069,122),(1_068,112,1_223,78)] {
            r.looseWire(a,y,b,z,sag:18,ink:0x1a3033,green:true)
            r.looseWire(a,y+3,b,z-1,sag:26,ink:0x2a4040)
        }
        for x in [226,580,941] {
            r.rect(x,21,3,x == 580 ? 104 : 77,0x233338)
            if x == 580 { r.rect(x-7,118,17,2,0x17282c) }
            r.rect(x-7,88,17,2,0x17282c)
            r.rect(x-7,81,15,2,0x17282c)
            r.ivy(x-6,89,7,17)
        }
        for x in [60,252,390,630,739,882,1_016,1_190] { r.oldLamp(x,19,left:x%3==0) }
        for x in [110,311,642,731,938,1_171] { r.wreck(x,17,reverse:x%3 == 0) }
        r.strandedTram(Refuge.tram.position,19)
        r.floodShelter(LastLight.shelter,19,region:place.region,lit:place.rescued.count)
        r.roofGarden(Refuge.garden.position,19)
        r.radioMast(Refuge.relay.position,19)
        r.damagedStation(place)
        for x in [51,102,230,272,328,376,607,696,716,761,878,959,1_005,1_090,1_218] {
            r.thicket(x,21,19,6+fleck(x)%6)
        }
        r.greenRoad()
        if place.ending == .lights {
            for x in stride(from:40,to:r.width-12,by:43) {
                let y = 27 + fleck(x)%9
                r.rect(x-1,y,3,5,Patina.lamp)
                r.dot(x,y+1,Patina.white)
                r.halo(x,y+1,17,0xff9636,135)
            }
        }
        // A cool wash in the rain. The final call opens a gap in the cloud.
        for y in 0..<r.height {
            for x in 0..<r.width {
                let sky = r.read(x,y)
                let dapple = (x*7-y*4+2_000)%373
                let shaft = (dapple<46 || (56...65).contains(dapple) || (91...103).contains(dapple))
                let lift = max(0,y-14)
                let gain = min(80,lift/5 + (shaft ? lift/5 : 0))
                if place.ending != nil { r.dot(x,y,sky.mixed(0xffdb93,15+gain)) }
                else { r.dot(x,y,sky.mixed(0x81b9af,gain/2)) }
            }
        }
        return r
    }
}
