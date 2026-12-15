import Foundation
import WorldCore

/// Integer hashing keeps distant scenery still as the camera is resized or reloaded.
@inline(__always) func fleck(_ n: Int) -> Int {
    let a = (n ^ (n >> 16)) &* 0x45d9f3b
    let b = (a ^ (a >> 16)) &* 0x45d9f3b
    return (b ^ (b >> 16)) & 0x7fff_ffff
}

extension Raster {
    mutating func earth(_ tiles: [Tile], _ seed: Int, _ weather: Weather) {
        for tile in tiles {
            let a = tile.id * width / 24, b = (tile.id + 1) * width / 24
            let dead = tile.vegetation < 15
            let fair = tile.vegetation > 52
            let green: Ink = weather == .snow ? 0xe7f5ff : (fair ? 0x99c85c : 0xb99852)
            let sand = tile.id == 21 || tile.id == 7
            for x in a..<b {
                let n = fleck(x + seed)
                if tile.ground.water {
                    rect(x, 0, 1, 4, 0x1f526f)
                    rect(x, 2, 1, 2, 0x2888a4)
                    if n % 5 == 0 { dot(x, 1, 0x329aaa) }
                    if n % 9 == 0 { dot(x, 3, 0x8ee1d0) }
                    continue
                }
                let pit = tile.crater > 0 && abs(x-(a+b)/2) < min(tile.crater, (b-a)/2)
                let h = pit ? (abs(x-(a+b)/2) < 8 ? 2 : 3) : (tile.altitude == 3 ? 6 : 5)
                rect(x, 0, 1, h, dead ? 0x403943 : 0x593d40)
                dot(x, 0, 0x302b3c)
                if n % 4 == 0 { dot(x, 1, 0xa46749) }
                if n % 9 == 0 { dot(x, 2, 0x573339) }
                if dead || pit {
                    dot(x, h-1, n % 3 == 0 ? 0x8e7170 : 0x5f5358)
                } else {
                    dot(x, h - 2, sand ? 0xbd804e : (fair ? 0x447650 : 0x895536))
                    dot(x, h - 1, sand ? 0xf4c77f : green)
                    if n % 8 == 1 { dot(x, h - 2, green) }
                    if n % 5 == 1 && !sand { dot(x, h, green) }
                    if n % 19 < 2 && fair && !sand {
                        rect(x, h, 1, 2, P.leaf)
                        dot(x, h+2, n % 7 == 0 ? P.honey : P.lime)
                    }
                }
            }
        }
    }

    static func willow(_ v: Int, season: Int, gust: Int, memory: Bool) -> Raster {
        var r = Raster(width: 36, height: 35)
        let h = 16 + v % 5
        let colors: [Ink] = switch season {
        case 1: [0x234546,0x24645a,0x398558,0x7db54a,0xb7d561]
        case 2: [0x653943,0x964631,0xcd5c32,0xf8903d,0xffcf53]
        case 3: [0x233956,0x2f6468,0x498984,0x83b9b3,0xe6f6ec]
        default: [0x224853,0x277363,0x50a055,0x87c553,0xd0dd69]
        }
        r.line(9, 0, 17, 5, P.bark)
        r.line(27, 0, 18, 5, P.bark)
        r.rect(15, 0, 6, h+3, P.bark)
        r.rect(16, 2, 2, h, P.cedar)
        r.rect(17, 0, 2, 8, P.wood)
        r.line(18, 7, 10, h-2, P.bark)
        r.line(18, 8, 10, h-1, P.wood)
        r.line(19, 6, 25, h-1, P.wood)
        let clusters = [(17, h+7, 8), (10, h+4, 7), (25, h+4, 7), (8, h, 6), (27,h-1,5), (18,h,7)]
        for (index, p) in clusters.enumerated() {
            let dx = p.0 + gust + (v+index*3)%3 - 1, dy = p.1 + (v+index)%3 - 1
            r.blob(dx, dy, p.2+1, p.2, colors[0])
        }
        for (index, p) in clusters.enumerated().reversed() {
            let dx = p.0 + gust + (v+index*3)%3 - 1, dy = p.1 + (v+index)%3 - 1
            let m = p.2
            r.blob(dx, dy, m, m-1, colors[1])
            r.blob(dx-1, dy+1, m-1, m-2, colors[2])
            r.blob(dx-2, dy+3, m-2, 2, colors[3])
            r.rect(dx-3, dy+m-1, 5, 1, colors[4])
            r.rect(dx-m+1, dy+2, 2, 2, colors[4])
            for j in 0...5 {
                let n = fleck(index*9+j*5+v)
                r.rect(dx - m + n%(m*2-2), dy-3+n%7, 2, 1, colors[1+n%4])
            }
            if season == 0 && v % 3 == 0 { r.rect(dx+1, dy, 2, 2, 0xffb697) }
        }
        if memory {
            r.rect(15, 7, 6, 2, P.red)
            r.line(19, 7, 24, 4, P.coral)
            r.line(19, 7, 21, 2, P.red)
        }
        return r
    }

    static func fir(_ v: Int, snowy: Bool) -> Raster {
        var r = Raster(width: 24, height: 33)
        r.rect(10, 0, 4, 9, P.bark)
        r.rect(11, 1, 1, 7, P.cedar)
        for j in 0...2 {
            let w = 10 - 2*j, y = 4 + j*6 + v%3
            for i in 0...10 {
                let a = w * (10-i) / 10
                r.rect(12-a, y+i, 2*a+1, 1, P.pine)
                r.rect(12-a, y+i+1, a+1, 1, i%4 == 0 ? 0x23665d : 0x408856)
                r.rect(12-a, y+i+1, min(a+1, 3), 1, snowy ? 0xd0ebe5 : 0x78aa4a)
                if i%3 == 2 { r.rect(13, y+i, a, 1, 0x295956) }
            }
        }
        return r
    }

    static func hedge(_ v: Int) -> Raster {
        var r = Raster(width: 27, height: 13)
        for i in 0...3 {
            let n = fleck(v + i*13)
            let x = i*5+5, y = 2 + n%3
            r.blob(x, y, 5, 4, P.pine)
            r.blob(x, y+1, 4, 3, i%2 == 0 ? P.leaf : 0x579853)
            r.rect(x-3, y+4, 5, 1, P.lime)
            r.rect(x-3, y+3, 2, 2, 0x90c252)
            r.dot(x+1, y+2, n%2==0 ? P.gold : P.coral)
        }
        return r
    }

    static func rock(_ v: Int) -> Raster {
        var r = Raster(width: 25, height: 11)
        r.blob(11, 2, 7, 4, P.dark)
        r.blob(10, 3, 6, 3, P.iron)
        r.rect(7, 6, 6, 1, P.pale)
        r.rect(5, 3, 3, 2, P.pale)
        r.blob(17, 1, 4, 2, P.slate)
        r.rect(16, 3, 4, 1, P.iron)
        if v % 2 == 1 { r.rect(10, 6, 4, 1, P.leaf) }
        return r
    }
}
