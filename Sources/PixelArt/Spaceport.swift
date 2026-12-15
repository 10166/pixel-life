import Foundation
import WorldCore

/// An enamel skin over a deep ocean-blue undercarriage. Colour is reserved for
/// real openings, navigation markings, planted terraces and moving equipment.
enum Port {
    static let dusk: Ink = 0x152943
    static let alloy: Ink = 0x35526c
    static let sea: Ink = 0x11738c
    static let tide: Ink = 0x21afbf
    static let light: Ink = 0x8de9e4
    static let shade: Ink = 0x8bb0c2
    static let white: Ink = 0xfdf9e8
    static let shell: Ink = 0xcde2e5
    static let ember: Ink = 0xe94e38
    static let orange: Ink = 0xff8750
}

extension Raster {
    /// Lenticular cabins taper to pointed ends. The window band is recessed
    /// from the pale top panel and the shadow below it is continuous.
    mutating func module(_ x: Int, _ y: Int, _ w: Int, _ h: Int, accent: Ink = P.signal) {
        for row in 0..<h {
            let a = row<3 ? 4-row*2 : max(0,4-(h-1-row)*2)
            let c: Ink
            switch row {
            case 0: c = Port.dusk
            case 1: c = Port.shade
            case h-1: c = Port.alloy
            case h-2: c = Port.white
            case h-3: c = Port.shell
            default: c = row == 2 ? Port.alloy : Port.dusk
            }
            rect(x+a,y+row,w-2*a,1,c)
        }
        rect(x+3,y+h-3,w-8,1,Port.white)
        rect(x+3,y+2,w-6,1,Port.shell)
        rect(x+4,y+1,w/3,1,accent)
        guard h >= 8 else { return }
        let level = y+h-5
        rect(x+2,level-1,w-4,2,Port.sea)
        rect(x+3,level-1,(w-6)/2,2,Port.tide)
        for u in stride(from:x+5,to:x+w-5,by:5) {
            rect(u,level-1,1,2,Port.dusk)
            dot(u+1,level,(u-x)%3 == 0 ? P.window : accent)
        }
        rect(x+1,y+3,2,h-6,Port.white)
        rect(x+w-4,y+3,3,h-6,Port.ember)
        dot(x+w-4,level,Port.orange)
    }

    /// Trunks and buds break up the smooth outer shell of a garden deck.
    mutating func roofGarden(_ x: Int, _ y: Int, _ w: Int, _ v: Int) {
        for i in 0..<(w/5) {
            let u = x+2+i*5, h = 1+(i*7+v)%3
            rect(u-1,y,2,h+1,P.pine)
            blob(u,y+h,2,1,(i+v)%3 == 1 ? 0x37b789 : 0x4b9862)
            rect(u-1,y+h+1,2,1,i%2 == 0 ? P.lime : 0x93e9ab)
            if i%3 == 2 { dot(u+2,y+h,Port.orange) }
        }
    }

    /// Glazed arch with an off-centre reflection, a planted interior
    /// and a thick sill. Square-root profiles avoid a faceted top.
    mutating func bubble(_ x: Int, _ floor: Int, _ r: Int, _ h: Int, _ v: Int, garden: Bool = true) {
        for j in 0...h {
            let a = 1+Int((Double(r)*sqrt(max(0,1-pow(Double(j)/Double(h),2)))).rounded())
            rect(x-a,floor+j,2*a+1,1,Port.dusk)
            rect(x-a+1,floor+j,2*a-1,1,Port.shade)
            rect(x-a+2,floor+j,2*a-3,1,j<h/3 ? Port.alloy : Port.sea)
            rect(x-a+2,floor+j,a,1,j<h/4 ? Port.sea : Port.tide)
            rect(x-a+1,floor+j,2,1,Port.white)
            if j > h/2 { dot(x+a-1,floor+j,Port.light) }
            if j>h/2 && j<h-1 { rect(x-a+4,floor+j,max(1,r/4),1,Port.light) }
            if j > 0 && j%2 == 0 { dot(x+a/2,floor+j,Port.tide) }
        }
        rect(x-max(2,r/3),floor+h,max(2,r/3)*2+1,1,Port.shell)
        if garden {
            roofGarden(x-r+3,floor+1,r*2-4,v)
            if h > 8 {
                let t = x+(v%3-1)*3
                rect(t,floor,1,h-3,P.pine)
                blob(t,floor+h-5,3,2,0x469778)
                blob(t-1,floor+h-4,2,1,P.lime)
                dot(t-1,floor+h-3,0xecffae)
            }
        }
        trim(x-r-2,floor-1,2*r+5,Port.white,shadow:Port.alloy)
    }

    mutating func habitat(at x: Int, _ v: Int, region: Homeland, phase: Int) {
        let mirror = v%2 == 0 ? -1 : 1
        for sign in [-1,1] {
            line(x+sign*11,0,x+sign*6,10,Port.dusk)
            line(x+sign*10,0,x+sign*5,10,Port.shell)
            rect(x+sign*11-2,0,5,2,Port.alloy)
        }
        box(x-6,0,13,20,Port.alloy,Port.dusk)
        rect(x-4,1,2,18,Port.white)
        rect(x+2,1,2,17,Port.tide)
        module(x-16,1,33,8,accent:P.lamp)
        switch region {
        case .jiangnan:
            // Recurved, offset decks with gardens above the windows.
            let u = x+mirror*4, t = x-mirror*5
            module(u-15,9,31,9)
            for sign in [-1,1] {
                line(u+sign*11,16,u+sign*17,19,Port.white)
                dot(u+sign*17,18,P.signal)
            }
            roofGarden(u-13,17,26,v)
            if v<2 {
                bubble(t,18,9,11,v)
                module(t-13,16,27,8,accent:P.lamp)
                rect(u+mirror*11,17,1,13,Port.alloy)
                rect(u+mirror*11,26,1,5,Port.white)
                dot(u+mirror*11,31,P.red)
            } else {
                module(t-12,18,25,9,accent:P.lamp)
                bubble(t,26,7,6,v,garden:false)
            }
            rect(x-1,9,2,7,Port.shell)
        case .setouchi:
            // A group of tide pearls on a staggered mast.
            let a = x-mirror*7, b = x+mirror*10
            rect(a-3,6,7,16,Port.alloy)
            rect(a-2,6,2,16,Port.shell)
            bubble(a,18,10,12+v%2*2,v)
            module(a-12,11,25,9)
            rect(b-2,6,4,13,Port.alloy)
            rect(b-1,6,2,13,Port.white)
            bubble(b,14,7,6+v%3,v,garden:false)
            module(b-9,8,19,8,accent:P.lamp)
            rect(a,20,1,5,Port.tide)
            rect(a-2,20,5,1,Port.ember)
            trim(a-4,30+v%2*2,9,Port.orange)
        case .pacific:
            // A tall solar sail above a cantilevered observation room.
            let u = x+mirror*6
            for j in 0...24 {
                let a = 2+(24-j)*(24-j)/45
                let t = u-mirror*(j/4)
                rect(t-a,j+8,2*a+1,1,Port.alloy)
                rect(t-a+1,j+8,a+1,1,Port.white)
                rect(t-1,j+8,a+1,1,j%6 < 2 ? Port.tide : Port.sea)
                dot(t+a,j+8,Port.ember)
            }
            let h = 12+v*2
            module(x-17-mirror*4,h,35,9,accent:P.lamp)
            roofGarden(x-11-mirror*8,h+8,13,v)
            rect(x-2,32,5,2,Port.orange)
            dot(x,34,P.lamp)
            if v<2 { module(x-8,23,17,8) }
        }
        let elevator = 1+abs((phase/2+v*7)%24-12)
        rect(x-2,0,4,16,Port.alloy)
        rect(x-1,0,1,16,Port.light)
        box(x-2,elevator,5,4,P.window,Port.dusk)
        rect(x-1,elevator+2,3,1,P.lamp)
    }

    /// Draw opposite halves on opposite sides of a spire. A light physically
    /// disappears behind the building on the far side of its orbit.
    mutating func halo(_ x: Int, _ y: Int, _ r: Int, _ depth: Int, tilt: Int, phase: Int, front: Bool,
                       accent: Ink = P.signal) {
        let angle = Double(phase%48)*Double.pi/24
        let marker = Int((Double(r)*cos(angle)).rounded())
        for i in -r...r {
            let arch = sqrt(max(0,1-pow(Double(i)/Double(r),2)))
            let d = Int((arch*Double(depth)).rounded())
            let h = y+tilt*i/r+(front ? -d : d)
            rect(x+i,h-1,1,2,front ? Port.alloy : Port.sea)
            dot(x+i,h,front ? Port.white : Port.shade)
            if front && abs(i)<r-3 { dot(x+i,h-1,accent) }
            if (sin(angle) < 0) == front && marker == i {
                blob(x+i,h,2,2,Port.ember)
                rect(x+i-1,h-1,3,3,P.lamp)
                dot(x+i,h+1,Port.white)
            }
        }
    }

    /// The ring, hangar doors and cargo seal are separate depth layers.
    /// The clear zone at rows 10...19 admits a full-width levitating pod.
    mutating func airlock(at x: Int, region: Homeland, phase: Int, opening: Double) {
        let tilt = region == .jiangnan ? 4 : region == .setouchi ? -3 : 0
        let glow: Ink = region == .pacific ? P.lamp : P.signal
        halo(x,25,32,5,tilt:tilt,phase:phase,front:false,accent:glow)
        for sign in [-1,1] {
            let base = x+sign*20
            let top = region == .pacific ? 32 : (region == .jiangnan ? 22 : (sign == -1 ? 24 : 31))
            for j in 0...top {
                let u = base+sign*max(0,j-8)/4
                let w = j<5 ? 6-j/2 : (j>top-7 ? max(1,(top+1-j)/2) : 4)
                rect(u-w,j,2*w+1,1,Port.dusk)
                rect(u-w+1,j,2*w-1,1,Port.shade)
                rect(u-w+1,j,w,1,Port.white)
                if j<top-4 { rect(u,j,2,1,j%9<3 ? Port.ember : Port.sea) }
                if j>7 && j<top-5 { dot(u-1,j,glow) }
            }
            trim(base-7,1,15,Port.shell)
            rect(base-3,3,7,2,Port.alloy)
            rect(base-3,4,5,1,P.lamp)
            let tip = base+sign*((top-8)/4)
            dot(tip,top+1,P.red)
            if region == .pacific { line(tip,top,x+sign*9,19,Port.orange) }
        }
        if region == .jiangnan {
            for j in 0...16 {
                let w = max(1,(16-j)*(16-j)/17)
                rect(x-w,18+j,2*w+1,1,Port.sea)
                rect(x-w,18+j,w+1,1,Port.white)
                rect(x,18+j,1,1,j>12 ? P.lamp : Port.tide)
                dot(x+w,18+j,Port.shell)
            }
            for sign in [-1,1] { bubble(x+sign*11,20,5,7,1,garden:false) }
        } else if region == .setouchi {
            bubble(x-3,19,15,13,0,garden:false)
            bubble(x+11,19,7,9,1,garden:false)
            circle(x-4,26,4,Port.shell)
            circle(x-4,26,3,Port.ember)
            dot(x-5,27,P.lamp)
        } else {
            bubble(x,19,14,9,0,garden:false)
            for side in [-1,1] {
                let u = x+side*13
                rect(u-1,18,3,12,Port.dusk)
                rect(u,18,1,12,Port.orange)
                dot(u,30,P.lamp)
            }
        }
        module(x-24,14,49,9,accent:glow)
        let extensionWidth = Int((opening*16).rounded())
        for side in [-1,1] {
            let left = side == -1 ? x-24 : x+16-extensionWidth
            trim(left,23,8+extensionWidth,Port.white,shadow:Port.alloy)
            rect(left+1,22,extensionWidth+6,1,opening>0.5 ? P.lamp : Port.orange)
        }
        halo(x,25,32,5,tilt:tilt,phase:phase,front:true,accent:glow)
        module(x-17,0,35,9,accent:glow)
        rect(x-6,0,13,7,Port.alloy)
        rect(x-4,0,9,6,Port.dusk)
        for side in [-1,1] {
            rect(x+side*(2+Int(opening*3))-1,0,3,6,Port.sea)
            rect(x+side*(2+Int(opening*3)),1,1,4,glow)
        }
        rect(x-3,6,7,1,P.lamp)
    }
}
