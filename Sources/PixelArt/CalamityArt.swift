import Foundation
import WorldCore

/// All motion is reconstructed from time. Nothing owns an emitter or timer.
public struct CalamityFrame: Sendable {
    public enum State: Sendable { case warning, strike, sheltered }
    public let kind: Calamity
    public let tile: Int
    public let state: State
    public let age: Double
    public init(_ kind: Calamity, tile: Int, state: State, age: Double) {
        self.kind = kind
        self.tile = max(0,min(23,tile))
        self.state = state
        self.age = age.isFinite ? min(1e8,max(0,age)) : 0
    }

    static func current(_ world: World) -> Self? {
        if let warning = world.threat {
            return Self(warning.kind,tile:warning.tile,state:warning.sheltered ? .sheltered : .warning,
                        age:Double(max(0,125-world.warningTicks))/5)
        }
        guard let trace = world.activeTrace else { return nil }
        let age = Double(world.tick-trace.tick)/5
        guard age < (trace.consequence == .saved ? 5 : 11) else { return nil }
        return Self(trace.kind,tile:trace.tile,state:trace.consequence == .saved ? .sheltered : .strike,age:age)
    }
}

extension Raster {
    /// Keep all warnings on the narrow strip. At rest, one small beacon and
    /// a few moving pixels mark the affected plot without masking neighbours.
    mutating func portent(_ event: CalamityFrame, input s: SceneInput, phase: Int) {
        let u = Corridor(width:width).center(event.tile)
        guard s.intersects(u,margin:124) else { return }
        let strike = event.state == .strike
        let age = s.reduced ? 2.3 : event.age
        let n = s.reduced ? 0 : phase
        let spread = strike ? min(68,max(22,width/36)) : min(32,max(12,width/64))
        let size = strike ? min(1,0.4+age*0.56,max(0,(11-age)/4)) : 0.33
        func mark(_ safe: Bool) {
            let y = 32+((n/6)%2)
            let main: Ink = safe ? 0x67ffcd : 0xffb231
            blob(u,y,5,5,0x23263e)
            blob(u,y,4,4,main)
            if safe {
                line(u-3,y,u-1,y-2,P.pine)
                line(u-1,y-2,u+3,y+2,P.pine)
            } else {
                rect(u-1,y-1,3,4,P.bark)
                rect(u-1,y-3,3,1,P.bark)
                rect(u-2,y+3,4,1,0xffe994)
            }
            rect(u-1,y-7,3,2,0x23263e)
            dot(u,y-6,main)
        }
        if event.state == .sheltered {
            for i in -spread...spread {
                let j = 7+Int(sqrt(max(0,1-Double(i*i)/Double(spread*spread)))*18)
                if (i+spread)%4 != 0 { dot(u+i,j,0x5de6cd) }
                if (i+spread+n/2)%11 == 0 { dot(u+i,j+1,0xdafff3) }
            }
            mark(true)
            return
        }
        switch event.kind {
        case .flood:
            for i in -spread...spread {
                // Rounded water front with two faster waves travelling inland.
                let d = Double(i)/Double(spread)
                let envelope = sqrt(max(0,1-d*d))
                let current = Double(i)*0.238+Double(n)*Double.pi/12
                let crest = sin(current)+0.4*sin(2*current-0.8)
                let h = 3+Int((3+size*(10+4*crest))*envelope)
                let x = u+i, k = (n+i+2*spread)%12
                rect(x,2,1,h-1,0x1d5c90)
                rect(x,3+(h-3)/3,1,2*(h-3)/3+1,0x227eb8)
                rect(x,h-2,1,3,0x2fb6cf)
                dot(x,h,0x72e5d8)
                dot(x,h+1,0xecfff5)
                if crest>0.8 && envelope>0.4 {
                    dot(x-1,h+2,0xf4fff2)
                    if k==1 { rect(x-3,h+4,2,1,0xf4fff2) }
                }
                if k==5 && h>7 { rect(x,h-4,3,1,0x6bdfed) }
            }
        case .quake:
            for i in -spread...spread {
                let k = (i+spread+2*n)%13
                let j = 3+abs(k-6)/2
                rect(u+i,j-2,1,3,P.dark)
                if k<4 { dot(u+i,j,0xc37548) }
                if i%5==0 {
                    let lift = (n*2+i+spread)%9
                    blob(u+i,6+Int(Double(9-lift)*size),2,1,lift<4 ? 0xa68c70 : 0xe5bc82)
                }
            }
            for i in 0..<(strike ? 8 : 3) {
                let a = u+(i*19+5)%(2*spread)-spread
                let h = 8+(i*7+n)%13
                rect(a,h,3,2,0x97877c)
                dot(a+2,h+2,P.canvas)
            }
        case .fire:
            for i in stride(from:-spread+3,through:spread,by:7) {
                let k = (n+i*3+3*spread)%12
                let h = 3+Int(size*Double(9+abs(k-6)*2))
                for j in 0..<h {
                    let f = j*8/h
                    let x = u+i+[0,0,0,1,2,2,1,1][f]+(k/4-1)*f/3
                    let r = max(0,4-(f+1)/2)
                    rect(x-r,4+j,2*r+1,1,0xc53e33)
                    if f<6 { rect(x-r+1,4+j,2*r-1,1,0xff853b) }
                    if f<4 { rect(x-1,4+j,3,1,0xffda64) }
                }
                if k<5 { dot(u+i+3+k/2,h+6+k/2,0xffdc70) }
            }
            for i in 0..<(strike ? 7 : 2) {
                let j = (n+i*7)%21
                let a = u+i*13%(2*spread)-spread+j/2
                blob(a,10+j,2+j/6,2,j>12 ? 0xb4a794 : 0x817b79)
            }
        case .drought:
            for i in -spread...spread {
                let k = (n+spread+i)%17
                rect(u+i,1,1,3,k%7 == 0 ? 0x8e5940 : 0xd9934c)
                if k%7<3 { dot(u+i,4,0xffdc88) }
            }
            for i in 0..<(strike ? 13 : 5) {
                let k = (n+i*5)%16, a = u+i*19%(2*spread)-spread
                let h = 5+k
                rect(a+k/4,h,3,1,k>8 ? 0xffde92 : 0xf2b450)
                rect(a+k/4+2,h+1,2,1,0xf5c874)
            }
        case .war:
            // Closed market barriers, torn pennants and a halted caravan.
            for sign in [-1,1] {
                let a = u+sign*(spread-7)
                rect(a-1,4,3,20,P.bark)
                rect(a,4,1,20,P.canvas)
                for j in 0...10 {
                    let k = (n+18-j/2)%8, h = 16+abs(k-4)/2
                    let c: Ink = sign<0 ? 0xcf5241 : 0x389ab5
                    rect(a+j*sign,h,1,j==9 ? 4 : 6,c)
                    dot(a+j*sign,h+4,P.canvas)
                }
                if strike {
                    rect(a-6,4,13,6,P.wood)
                    for j in 0...2 { line(a-6+4*j,5,a-3+4*j,8,P.honey) }
                    rect(a-7,9,15,1,P.canvas)
                    rect(a-5,3,2,4,P.bark)
                    rect(a+4,3,2,4,P.bark)
                }
            }
        case .blackout:
            if strike {
                for i in -spread...spread where abs(i) < min(spread,8+Int(age*27)) {
                    for j in 6...36 {
                        let c = read(u+i,j)
                        if c != 0 { dot(u+i,j,c.mixed(0x112438,158)) }
                    }
                }
            }
            for i in -2...2 {
                let a = u+i*spread/2, active = (n/6+3+i)%5 == 2
                rect(a-1,5,2,13,P.slate)
                rect(a-3,17,7,3,P.dark)
                rect(a-2,18,5,1,active ? 0xffaf43 : P.iron)
                if active {
                    line(a+2,16,a+5,12,P.honey)
                    line(a-2,16,a-5,13,P.aqua)
                }
            }
        case .runawayAI:
            for i in 0..<(strike ? 11 : 5) {
                let j = (i*11+n/3)%23, a = u+(i*13+n/3)%(spread*2)-spread
                rect(a,6+j,4+j%6,2,i%2 == 0 ? 0xe0609c : 0x5ae4ed)
                rect(a+2,8+j,2,1,P.ice)
            }
            box(u-8,11,17,12,0x162e49,0xb69afa)
            for d in [-4,3] { rect(u+d,16,3,3,0xff706a) }
            rect(u-3,13,7,1,0x52e7e6)
            for d in [-6,-2,2,6] { rect(u+d,10,1,2,P.pale) }
        case .solar:
            for j in -spread...spread {
                let offset = (j+2*spread+n/2)%26
                let h = 20+abs(offset-13)/2
                let bottom = 6+Int(size*Double((j+2*spread)%16))
                if j%3 != 0 { rect(u+j,h,1,min(38-h,bottom),0x469bb9) }
                rect(u+j,h,1,3,0x67efd4)
                if j%2 == 0 { dot(u+j,h+3,0xc1f9a1) }
                dot(u+j,h-1,0xc694fe)
            }
        }
        if !strike { mark(false) }
    }
}
