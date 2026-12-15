import Foundation
import WorldCore

/// The same two sprites are composited into exported frames and positioned on
/// independent, tiny CALayers on the desktop. No full-width sky buffer is needed.
public struct Orb: Equatable, Sendable {
    public let isSun: Bool
    public let x: Int
    public let y: Int
    public let radius: Int
    public let dimmed: Bool
    public var size: Int { radius * 2 + 9 }
    public init(sun: Bool, view: Viewport, light: Light, weather: Weather) {
        isSun = sun
        let norm = sun ? light.sun : light.moon
        x = Int((Double(view.width)*norm).rounded())
        let r = max(4,Int(Double(view.sky)*0.33)) - (sun ? 2 : 0)
        let extent = sun ? r+4 : r
        y = max(extent,min(view.sky-extent-1,view.sky/2 - 1 - Int(cos(norm * 2 * .pi) * Double(view.sky) * 0.075)))
        radius = r
        dimmed = weather == .storm || weather == .mist || weather == .rain
    }

    public func image() -> Raster {
        let x = size/2, y = size/2, r = radius
        var a = Raster(width:size,height:size)
        if isSun {
            let rim: Ink = dimmed ? 0xc58344 : 0xe57328
            for i in 0...7 {
                let angle = Double(i)*Double.pi/4
                let (u,v) = a.orbit(x, y, r+2, angle)
                let (s,t) = a.orbit(x, y, r+4, angle)
                a.line(u,v,s,t,rim)
                a.dot(u,v,dimmed ? 0xdfa840 : 0xffca36)
            }
            a.circle(x,y,r,rim)
            a.circle(x,y,r-1,dimmed ? 0xeeb352 : 0xffbe2c)
            a.circle(x,y+1,r-2,dimmed ? 0xebc177 : 0xffdf57)
            a.rect(x-r/2, y+r/2, max(2,r-2), 1, 0xfff7ac)
        } else {
            let d = max(2,r/2)
            for j in -r...r {
                for i in -r...r {
                    let d1 = i*i+j*j, d2 = (i-d)*(i-d)+(j-d)*(j-d)
                    if d1 > r*r + r/2 || d2 <= r*r { continue }
                    let edge = d1 > (r-1)*(r-1) || d2 < (r+1)*(r+1)
                    a.dot(x+i,y+j,edge ? 0x708daa : (dimmed ? 0xb5ccd2 : 0xfff3b5))
                }
            }
            a.dot(x + r - 1, y + r - 2, 0xffe391)
        }
        return a
    }
}

extension Raster {
    mutating func sky(_ view: Viewport, input: SceneInput, weather: Weather) {
        for day in [true,false] {
            if day ? !input.showSun : !input.showMoon { continue }
            let orb = Orb(sun:day,view:view,light:input.light,weather:weather)
            let art = orb.image()
            for x in [orb.x-width,orb.x,orb.x+width] where x > -15 && x < width+15 {
                stamp(art,x:x-art.width/2,y:view.band+orb.y-art.height/2)
            }
        }
    }

    mutating func ripples(_ path: Corridor, phase: Int, light: Light, uniform: Bool = false) {
        for (lo, hi) in [(path.riverStart, path.riverEnd), (path.coast, width)] {
            for i in 0..<max(1,(hi-lo)/10) {
                let n = fleck(27+i*331)
                let u = lo + (n + phase/(1+i%2)) % (hi-lo-3)
                let v = 1 + (n + phase/4) % 3
                let palette = Sunlight(hour: uniform ? 12 : light.local(at: Double(u)/Double(width)), weather: .clear)
                let glint: Ink = palette.lit ? 0xa9e8ed : 0xe0ffeb
                rect(u, v, 2 + i%3, 1, (i+phase/3)%5==0 ? glint : palette.color(P.aqua))
            }
        }
    }
}
