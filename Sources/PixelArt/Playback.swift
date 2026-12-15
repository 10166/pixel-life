import Foundation
import WorldCore

/// A memory is rendered inside the inspector's lens. The drawing surface never
/// becomes a desktop overlay and the animation has no game-side completion event.
public enum Playback: Sendable {
    case launch(Double)
    case impact(Double, Int)
}

extension Raster {
    mutating func playMemory(_ clip: Playback, view: Viewport) {
        let path = Corridor(width:width)
        switch clip {
        case .launch(let age):
            guard age >= 0 && age < 5.6 else { return }
            let t = min(1,max(0,(age-0.62)/3.05))
            let height = 121.0
            let rise = t*t*(2-t)*height
            let slide = Int(min(rise,max(0,rise-8)))
            let origin = path.center(World.launchTile)
            let x = origin - Int(37*t*t*t)
            let y = 10+Int(rise)-slide
            if slide > 0 {
                var frame = Raster(width:width,height:self.height)
                if slide < self.height { frame.stamp(self,x:0,y:-slide) }
                self = frame
            }
            if rise > 19 {
                for i in 0..<66 {
                    let n = fleck(i*408+19)
                    let u = origin - 130 + n%240
                    let v = 55+n%155-slide
                    if v < 3 || v >= self.height-3 { continue }
                    let bright = n%6 == 0
                    dot(u,v,bright ? P.ice : 0x7291a7)
                    if bright { rect(u-1,v,3,1,0x829cb1) }
                }
            }
            if age < 1.6 {
                for i in 0..<18 {
                    let phase = Light.wrap(Double(i)/18+age*0.97)
                    let direction = i%2 == 0 ? 1 : -1
                    let u = origin+direction*Int((7+Double(i%4)*9)*phase)
                    let v = 7+Int(phase*8)-slide
                    blob(u,v,1+Int(phase*4),1+Int(phase*2),i%2 == 0 ? 0xc2d0dc : 0x8eabc1)
                }
            }
            if age < 3.56 {
                if age > 0.55 {
                    for i in 0..<22 {
                        let p = max(0,t-Double(i)*0.007)
                        let u = origin-Int(37*p*p*p)+Int(sin(Double(i*7))*Double(i/9))
                        let v = y-1-i
                        if i<7 { rect(u-1,v,3,1,i<3 ? 0xffe487 : 0xf77c3e) }
                        else if i%3 != 2 { rect(u,v,1+i%2,1,0x9dc3cd) }
                    }
                }
                stamp(.rocket,x:x-7,y:y)
            } else {
                let unfold = min(1,max(0.15,(age-3.56)*1.8))
                let w = Int(14*unfold)
                let v = y+8+Int(2*sin((age-3.6)*2.9))
                rect(x-10,v-1,20,2,P.pale)
                for a in [x-6-w,x+6] {
                    box(a,v-4,w,10,0x326092,0x203755)
                    for j in stride(from:1,to:w-1,by:4) { rect(a+j,v-3,1,8,0x7ea8e5) }
                    rect(a+1,v,w-2,1,0x94beef)
                    rect(a,v+5,w,1,P.aqua)
                }
                box(x-5,v-6,10,13,0xf1ad5d,P.edge)
                rect(x-4,v+1,8,4,P.snow)
                rect(x+1,v-5,2,5,P.wood)
                let ring = (age-3.56).truncatingRemainder(dividingBy:0.65)
                for sign in [-1,1] {
                    let d = Int(4+ring*12)
                    line(x+sign*d,v-7-d,x+sign*(d+3),v-5-d,0x89fff5)
                }
            }
        case .impact(let age,let tile):
            guard age >= 0 && age < 3.4 else { return }
            let x = path.center(tile)
            if age < 1.2 {
                let u = 1-pow(age/1.2,2)
                let sign = tile > 11 ? -1 : 1
                let q = x+sign*Int(70*u)
                let y = 6+Int(Double(height-11)*u)
                for i in 0..<17 {
                    let color: Ink = i < 5 ? 0xffdc85 : (i<10 ? P.coral : P.wood)
                    rect(q+sign*i*2,y+i+(i%2),2,1+i%3,color)
                }
                let radius = 2+Int(5*(1-u))
                circle(q,y,radius+1,P.coral)
                circle(q,y,radius,0xffd45a)
                circle(q,y,radius-1,0x793e3c)
                dot(q-1,y+1,P.brick)
            } else {
                let p = age-1.2
                for j in 0..<32 {
                    let speed = Double(fleck(j+5)%90+13)
                    let f = p * (1+Double(j%4)*0.25)
                    if f > 1.65 { continue }
                    let u = x+(j%2==0 ? 1 : -1)*Int(speed*f)
                    let y = 5+Int(Double(25+j%5*11)*f-41*f*f)
                    if y >= 4 { rect(u,y,j%3+1,2,[P.pale,P.coral,P.iron,P.bark][j%4]) }
                }
            }
        }
    }
}
