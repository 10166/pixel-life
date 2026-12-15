import Foundation
import WorldCore

/// A bounded presentation lifetime keeps miracles legible during the accelerated
/// tour. Echoes do not grant extra food, cause fires or enter the save file.
public struct SpellEcho: Sendable {
    public let cast: Cast
    public let started: Double
    public let conducted: Bool
    public let contained: Bool
    public init(_ cast: Cast, at time: Double, conducted: Bool = false, contained: Bool = false) {
        self.cast = cast
        started = time
        self.conducted = conducted
        self.contained = contained
    }
    public var duration: Double {
        switch cast.spell {
        case .rain: 5.4
        case .grow: 4.0
        case .wind: 3.4
        case .shield: 2.8
        case .bolt: conducted ? 2.5 : 1.7
        case .meteor: cast.fatal ? 2.9 : 1.65
        }
    }
    public func isVisible(at t: Double) -> Bool { t >= started && t < started+duration }
}

public struct BellPulse: Sendable {
    public let position: Double
    public let age: Double
    public let orbital: Bool
    public init(at x: Double, age: Double, orbital: Bool) {
        position = x
        self.age = age
        self.orbital = orbital
    }
}

extension Raster {
    /// Effects that stay inside the strip, also used when the user suppresses
    /// large effects. A reduced-motion marker never strobes or scrolls.
    mutating func echoes(_ s: SceneInput, world: World) {
        let route = Corridor(width:width)
        for echo in s.spells where echo.isVisible(at:s.time) {
            let cast = echo.cast
            let t = s.time - echo.started
            let p = t / echo.duration
            let a = cast.range.lowerBound*width/24, b = (cast.range.upperBound+1)*width/24
            let strike = cast.spell == .bolt && echo.conducted ?
                LightningAnchor(world,width:width,tile:cast.end) : nil
            let center = strike?.x ?? route.center(cast.end)
            guard !s.reduced else {
                rect(a,2,b-a,1,cast.spell == .meteor ? P.coral : P.honey)
                rect(center-2,31,5,1,P.honey)
                rect(center,29,1,5,P.honey)
                continue
            }
            switch cast.spell {
            case .rain:
                let groups = min(5,max(1,(b-a)/180))
                for j in 0..<groups {
                    let u = (a+b)/2 + (b-a)*(2*j+1-groups)/(groups*2) + Int(sin(t*1.3)*4)
                    let length = Int(min(1,min(p,1-p)*9)*11)
                    let y = 32+j%2
                    if length > 1 {
                        blob(u,y,length,2,0x497193)
                        blob(u-2,y+2,max(1,length-4),3,0x81b1c8)
                        blob(u+4,y+1,max(1,length-6),2,0x83bfd9)
                        rect(u-4,y+4,min(7,length),1,0xc8eef3)
                        rect(u-length+1,y-2,2*length-2,1,0x6d98b8)
                    }
                }
            case .grow:
                for i in 0..<min((b-a)/7,84) {
                    let n = fleck(i*27+cast.end)
                    let u = a + (n % max(1,b-a-3))
                    let h = max(0, min(1,(t - Double(n%17)*0.063)/0.6))
                    guard h > 0 else { continue }
                    let y = 5+Int(Double(5+n%9)*h*min(1, (1-p)*4))
                    rect(u,5,1,y-4,P.leaf)
                    line(u,y-3,u+2,y,P.lime)
                    line(u,y-2,u-3,y+1,0x60ae62)
                    if h > 0.9 { rect(u-1,y+1,3,2,i%2==0 ? P.honey : 0xf78792) }
                    if p < 0.46 && i%4 == 1 { dot(u+1,y+4,P.snow) }
                }
            case .wind:
                let direction = cast.end < cast.start ? -1 : 1
                for i in 0..<7 {
                    let q = Light.wrap(p*1.28 + Double(i)*0.253)
                    let u = direction == 1 ? a + Int(q*Double(b-a)) : b-Int(q*Double(b-a))
                    let y = 12 + (i*7)%17 + Int(sin(q*10)*3)
                    line(u,y,u-direction*7,y,0x97d4c0)
                    rect(u,y+1,3,1,i%2==0 ? 0xbfe476 : 0xf2b953)
                    dot(u+direction,y+2,P.lime)
                }
            case .shield:
                for id in cast.range {
                    let x = route.center(id)
                    let angle = Double.pi * p
                    let u = x+Int(cos(angle)*Double(min(31,width/48)))
                    let y = 5 + Int(sin(angle)*31)
                    rect(u-2,y,5,1,0xb9ffef)
                    rect(u,y-2,1,5,0xffffff)
                }
            case .bolt:
                if (echo.contained || s.closeUp) && t < 0.37 {
                    let contact = strike?.y ?? 8
                    let pivot = min(37,(contact+39)/2)
                    let sweep = strike == nil ? 3 : 21
                    for dx in -1...1 {
                        let color: Ink = dx == 0 ? 0xffffe0 : 0x8299ec
                        line(center+sweep+dx,39,center-6+dx,pivot,color)
                        line(center-6+dx,pivot,center+3+dx,pivot,color)
                        line(center+3+dx,pivot,center+dx,contact,color)
                    }
                    if strike != nil {
                        for j in [-1,1] {
                            line(center,contact,center+j*8,contact-6,0xfff899)
                            line(center,contact,center+j*2,contact-8,P.aqua)
                        }
                    }
                }
                if echo.conducted {
                    let maxX = Int(Double(width)*min(1, p*1.3))
                    for tile in 1...22 {
                        let x = route.center(tile)
                        if x > maxX || maxX-x > width/4 { continue }
                        // Only illuminate the already painted parts of a street.
                        for j in -12...12 {
                            for y in 4...25 {
                                let c = read(x+j,y)
                                if c != 0 { dot(x+j,y,c.mixed(0xffdb79,108-abs(j)*6)) }
                            }
                        }
                        if world.tiles[tile].site != nil {
                            rect(x,8,3,2,0xfff599)
                            if world.era >= .electric { rect(x+3,18,4,1,0xffed9f) }
                        }
                    }
                } else if t < 1.1 {
                    for i in 0..<11 {
                        let v = Double(i)*2.4
                        let x = center + Int(cos(v)*t*18)
                        let y = 7 + Int((Double(i%5)+3)*7*t - 28*t*t)
                        rect(x,y,2,2,i%2 == 0 ? 0xffbe4d : 0xffef79)
                    }
                }
            case .meteor:
                let span = cast.fatal ? width : 80
                if echo.contained && p < 0.6 {
                    let r = Int((1-p)*7)
                    blob(center,5+r,r,r,0xda501f)
                    blob(center,6+r,max(0,r-2),max(0,r-2),P.honey)
                }
                for side in [-1,1] {
                    let x = center + Int(sqrt(p)*Double(span))*side
                    if x < -10 || x >= width+10 { continue }
                    for i in 0..<9 {
                        let y = 5+(i*5)%7
                        rect(x-i*side*3,y,3,1,i<3 ? P.honey : 0xc88561)
                    }
                }
            }
        }

        if let dust = s.stardust {
            let x = Int(dust.x*Double(width)), p = s.reduced ? 0.4 : dust.age
            for j in 0..<11 {
                let u = x + Int(cos(Double(j)*1.77)*p*27)
                let y = 15 + Int(sin(Double(j)*1.77)*p*17-6*p*p)
                rect(u,y,j%3 == 0 ? 2 : 1,1,j%2 == 0 ? P.honey : P.ice)
            }
        }
        if let pulse = s.bell, pulse.age >= 0 && pulse.age < 2.2 {
            let x = Int(pulse.position*Double(width))
            for i in 0..<2 {
                let t = s.reduced ? 0.3 : pulse.age - Double(i)*0.38
                guard t >= 0 && t < 1.7 else { continue }
                let u = x + i*8 - 5 + Int(2*sin(t*4))
                let y = min(34,21 + Int(t*5) + i*2)
                let c: Ink = pulse.orbital ? 0x88f7fa : 0xffdf6d
                if pulse.orbital {
                    rect(u-2,y,5,1,c)
                    rect(u,y-2,1,5,c)
                    dot(u,y,P.snow)
                } else {
                    blob(u,y,2,1,P.wood)
                    rect(u-1,y,3,1,c)
                    rect(u+2,y,1,6,c)
                    rect(u+2,y+4,3,2,c)
                }
            }
        }
    }
}
