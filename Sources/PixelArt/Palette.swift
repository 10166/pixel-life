import Foundation
import WorldCore

/// Common pigments. Light is applied to opaque sprite texels only, before compositing.
enum P {
    static let edge: Ink = 0x202039
    static let dark: Ink = 0x322e46
    static let slate: Ink = 0x49546f
    static let iron: Ink = 0x687c91
    static let pale: Ink = 0xb6c9ce
    static let snow: Ink = 0xfff9df
    static let canvas: Ink = 0xf6d38c
    static let wood: Ink = 0x79453c
    static let bark: Ink = 0x4b3038
    static let cedar: Ink = 0xb26340
    static let brick: Ink = 0xb6533c
    static let coral: Ink = 0xf26a45
    static let flame: Ink = 0xff9d38
    static let gold: Ink = 0xf1b343
    static let honey: Ink = 0xffdc72
    static let leaf: Ink = 0x43804d
    static let pine: Ink = 0x235860
    static let lime: Ink = 0xb8d758
    static let sea: Ink = 0x216089
    static let blue: Ink = 0x288ec0
    static let aqua: Ink = 0x56d0cf
    static let ice: Ink = 0xc9f6ea
    static let violet: Ink = 0x7667ca
    static let plum: Ink = 0x48467a
    static let pink: Ink = 0xe87997
    // Special light-emitting materials never appear as their sentinel values.
    static let window: Ink = 0x010001
    static let lamp: Ink = 0x010002
    static let signal: Ink = 0x010003
    static let red: Ink = 0x010004
    static let fire: Ink = 0x010005
    static let neon: Ink = 0x010006
    static let glass: Ink = 0x010007
    static let cabin: Ink = 0x010008
}

struct Sunlight: Equatable {
    var day: Int
    var amber: Int
    var lit: Bool
    var cold: Bool
    var chorus = false

    init(hour: Double, weather: Weather, delay: Double = 0) {
        let noon = 6 - abs(hour - 12)
        let wet = weather == .storm || weather == .rain
        self.day = Int(max(0, min(1, 0.5 + noon / 3.8)) * (wet ? 200 : 256))
        self.amber = Int(max(0, 1 - abs(noon) / 2.5) * (wet ? 23 : (hour > 12 ? 80 : 55)))
        self.lit = (noon < delay || weather == .storm)
        self.cold = weather == .snow
    }

    @inline(__always) func color(_ c: Ink) -> Ink {
        let c = c & 0xffffff
        switch c {
        case P.window: return chorus ? 0xfff7cc : lit ? 0xffc455 : 0x385375
        case P.glass: return lit ? 0x30527c : 0x559db3
        case P.lamp: return lit ? 0xffeb94 : 0xffcf65
        case P.signal: return lit ? 0x89fff5 : 0x22c9da
        case P.red: return 0xff553c
        case P.fire: return 0xffdd62
        case P.neon: return lit ? 0xc1abff : 0x967aff
        case P.cabin: return lit ? 0xffec9e : 0x225175
        default: break
        }
        if day == 256 && amber == 0 { return c }
        let deep = ((c >> 1) & 0x7f7f7f).mixed(0x1f3b76, 104)
        let dusk = day == 256 ? c : deep.mixed(c, day)
        return amber == 0 ? dusk : dusk.mixed(0xfe8040, amber)
    }
}

extension Raster {
    /// Apply the material palette to an isolated sprite, such as a portrait
    /// or a contact-sheet cell. The scene normally does this at placement time.
    public func illuminated(at hour: Double = 12, weather: Weather = .clear) -> Raster {
        var art = Raster(width:width,height:height)
        art.place(self,width/2,0,Sunlight(hour:hour,weather:weather))
        return art
    }

    /// Octagonal pixel cluster, useful for leaves, steam and wheels.
    public mutating func blob(_ x: Int, _ y: Int, _ rx: Int, _ ry: Int, _ c: Ink) {
        guard rx > 0 && ry > 0 else { dot(x, y, c); return }
        for j in -ry...ry {
            let inset = max(0, (abs(j) * rx) / ry - (rx + 1) / 2)
            rect(x - rx + inset, y + j, (rx - inset) * 2 + 1, 1, c)
        }
    }

    public mutating func circle(_ x: Int, _ y: Int, _ radius: Int, _ c: Ink) {
        for j in -radius...radius {
            let k = Int(sqrt(Double(radius * radius + radius / 2 - j * j)))
            rect(x - k, y + j, k * 2 + 1, 1, c)
        }
    }

    mutating func trim(_ x: Int, _ y: Int, _ w: Int, _ c: Ink, shadow: Ink = P.edge) {
        rect(x, y, w, 2, shadow)
        rect(x + 1, y + 1, w - 2, 1, c)
    }

    mutating func flag(_ x: Int, _ y: Int, color: Ink = P.coral, phase: Int) {
        rect(x, y, 1, 9, P.bark)
        rect(x + 1, y + 5, 4, 4, color)
        let flutter = phase % 3 - 1
        rect(x + 5, y + 5 + flutter, 3, 3, color)
        rect(x + 1, y + 8, 4, 1, P.honey)
        dot(x, y + 9, P.gold)
    }
}
