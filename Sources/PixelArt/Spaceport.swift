import Foundation

extension Raster {
    /// White ceramic shoulders, a recessed indigo belly and illuminated seams.
    mutating func module(_ x: Int, _ y: Int, _ w: Int, _ h: Int, accent: Ink = P.signal) {
        rect(x + 2, y, w - 4, h, P.plum)
        rect(x, y + 2, w, h - 4, P.edge)
        rect(x + 1, y + 1, w - 2, h - 2, P.iron)
        rect(x + 2, y + 2, w - 4, h - 2, P.ice)
        rect(x + 1, y + h - 3, w - 2, 2, P.snow)
        rect(x + 2, y + 2, w - 4, h - 5, P.plum)
        rect(x + 3, y + 3, w - 6, h - 6, P.edge)
        rect(x + 4, y + h - 5, w - 8, 1, accent)
        rect(x + w - 6, y + 1, 3, 1, P.violet)
    }

    mutating func habitat(at x: Int, _ v: Int) {
        let reverse = v & 1 == 0 ? 1 : -1
        box(x - 6, 0, 13, 25, P.plum, P.edge)
        rect(x - 4, 0, 3, 24, P.violet)
        rect(x + 3, 1, 1, 22, P.signal)
        module(x - 18, 2, 37, 9, accent: P.neon)
        module(x - 15 + reverse * 4, 11, 31, 10)
        module(x - 10 - reverse * 3, 21, 22, 9, accent: P.neon)
        for j in -1...1 {
            rect(x - 10 + reverse * 4 + (j+1) * 8, 14, 2, 4, P.pale)
            rect(x + j*7, 5, 3, 1, P.window)
        }
        rect(x + reverse * 10, 22, 1, 11, P.plum)
        dot(x + reverse * 10, 33, P.red)
        if v == 3 {
            module(x-8,28,17,7,accent:P.signal)
            rect(x-2,31,4,2,P.neon)
        } else if v == 2 {
            rect(x-3,30,6,2,P.iron)
            rect(x-1,32,2,1,P.neon)
        } else if v == 0 {
            for j in 0...2 {
                rect(x+11+j*3,21+j,3,2,P.violet)
                rect(x+11+j*3,23+j,3,1,P.ice)
            }
        }
    }

    mutating func airlock(at x: Int, opening: Double) {
        for sign in [-1,1] {
            let u = x + 21 * sign
            box(u - 3, 0, 7, 26, P.plum, P.edge)
            rect(u - 1, 1, 2, 22, P.signal)
            for j in 0...6 {
                let end = u + j * sign
                line(u - 2, 17, end - 2, 25, P.slate)
                line(u, 17, end, 25, P.ice)
            }
            module(u - 12, 25, 25, 8, accent: sign > 0 ? P.signal : P.neon)
            for i in 0..<3 { rect(u - 7 + 5 * i, 27, 2, 2, P.plum) }
            let extensionWidth = min(14,Int((opening * 14).rounded()))
            let a = sign < 0 ? u + 7 : u - 7 - extensionWidth
            rect(a, 24, extensionWidth, 3, P.dark)
            rect(a, 25, extensionWidth, 1, P.signal)
        }
        module(x - 19, 6, 39, 8)
        rect(x - 10, 1, 21, 4, P.plum)
        rect(x - 7, 2, 15, 2, P.neon)
        for i in [-1, 1] { rect(x + i*12, 13, 1, 9, P.iron) }
    }

    mutating func skywalk(at x: Int, _ phase: Int) {
        for i in [-1, 1] {
            let u = x + i * 16
            box(u - 4, 0, 9, 28, P.plum, P.edge)
            rect(u - 3, 1, 2, 24, P.ice)
            rect(u + 2, 10, 1, 16, P.neon)
            module(u - 9, 22, 19, 11, accent: i == 1 ? P.lamp : P.signal)
            module(u - 7, 8, 15, 9)
        }
        box(x - 11, 22, 23, 6, P.violet, P.dark)
        rect(x - 11, 26, 23, 1, P.ice)
        rect(x - 11, 24, 23, 1, P.edge)
        rect(x - 11 + phase % 19, 24, 4, 1, P.signal)
    }

    mutating func cleanRoom(at x: Int, _ phase: Int) {
        module(x - 25, 1, 50, 12)
        module(x - 19, 13, 38, 13, accent: P.neon)
        rect(x - 13, 17, 26, 3, P.glass)
        for i in [-12, -5, 2, 9] {
            rect(x+i, 16, 1, 6, P.slate)
            rect(x+i+1, 18, 3, 1, P.window)
        }
        for i in [-22, 19] {
            box(x + i, 0, 4, 23, P.violet, P.plum)
            rect(x + i + 1, 4, 1, 14, P.neon)
        }
        let dx = abs((phase % 28) - 14)
        trim(x - 10, 26, 21, P.pale)
        rect(x - 9 + dx, 27, 2, 5, P.plum)
        rect(x - 11 + dx, 31, 6, 2, P.signal)
        box(x - 9, 0, 19, 8, P.edge, P.iron)
        rect(x - 6, 5, 13, 1, P.lamp)
    }

    mutating func dish(at x: Int, _ phase: Int, _ v: Int) {
        module(x - 13, 0, 27, 9, accent: P.neon)
        rect(x - 2, 8, 5, 10, P.plum)
        rect(x - 1, 8, 2, 9, P.pale)
        for j in [-1, 1] { line(x + 8*j, 8, x, 16, P.slate) }
        let theta = (v % 2 == 0 ? 0.64 : -0.59) + 0.19 * cos(Double(phase) * .pi / 24)
        let normal = theta + .pi / 2
        func point(_ tangent: Int, _ altitude: Int) -> (Int,Int) {
            let u = Double(tangent) * cos(theta) - Double(altitude) * sin(theta)
            let w = Double(tangent) * sin(theta) + Double(altitude) * cos(theta)
            return (x + Int(u.rounded()), 16 + Int(w.rounded()))
        }
        let apex = point(0, 17)
        for j in -13...13 {
            let p = point(j, 9)
            let q = point(j, j*j / 21)
            line(q.0, q.1, p.0, p.1, j < 3 ? P.pale : P.iron)
            if j < 12 {
                let next = point(j+1, 9)
                line(q.0, q.1, next.0, next.1, j < 3 ? P.pale : P.iron)
            }
            dot(q.0, q.1, P.plum)
        }
        let a = point(-13, 9), b = point(13, 9)
        line(a.0, a.1, b.0, b.1, P.snow)
        for i in [-10, 10] {
            let p = point(i, 9)
            line(p.0, p.1, apex.0, apex.1, P.slate)
        }
        let center = orbit(x, 16, 9, normal)
        line(center.0, center.1, apex.0, apex.1, P.ice)
        rect(apex.0-1, apex.1-1, 3, 3, P.plum)
        dot(apex.0, apex.1, phase % 8 == 0 ? P.red : P.neon)
    }

    mutating func shuttle(at x: Int, _ phase: Int) {
        module(x - 16, 2, 33, 8, accent: P.neon)
        rect(x - 11, 10, 2, 8, P.plum)
        trim(x - 13, 17, 22, P.ice)
        rect(x + 5, 12 + phase % 4, 2, 3, P.signal)
        rect(x + 11, 0, 2, 3, P.slate)
    }

    mutating func gantry(at x: Int, _ phase: Int, launched: Bool, assembly: Double) {
        // The rocket anchor is exactly the centre of tile 21, 5 px above the pad.
        module(x - 20, 0, 41, 6)
        for j in 0...4 {
            let y = 5 + 5*j
            box(x - 14, y, 8, 6, P.plum, P.iron)
            line(x - 13, y+1, x - 8, y+4, P.coral)
            line(x - 13, y+4, x - 8, y+1, P.coral)
        }
        rect(x - 15, 5, 2, 26, P.coral)
        rect(x - 8, 5, 2, 27, P.ice)
        rect(x - 16, 30, 11, 2, P.snow)
        rect(x - 13, 31, 1, 3, P.slate)
        dot(x - 13, 34, phase % 6 < 3 ? P.red : P.coral)
        for y in [12, 23, 28] { trim(x - 8, y, launched ? 6 : 10, P.gold) }
        if !launched {
            var rocket = Raster.rocket
            let height = min(30,7 + Int(max(0,assembly)*26))
            if height < 30 {
                rocket.keepLowestRows(height)
                rect(x-7,4+height,15,2,P.gold)
                rect(x-5,5+height,11,1,P.iron)
                dot(x+(phase%9)-4,6+height,P.lamp)
                if phase%4 == 1 { dot(x+5,7+height,P.signal) }
            }
            stamp(rocket,x:x-7,y:5)
        }
        module(x + 7, 2, 15, 9, accent: P.lamp)
        rect(x + 17, 11, 1, 9, P.pale)
        dot(x + 17, 20, P.red)
    }

    public static let rocket: Raster = {
        var r = Raster(width: 15, height: 30)
        for j in 0..<6 {
            r.rect(j, j+2, 15-2*j, 2, P.coral)
        }
        r.box(3, 3, 9, 20, P.pale, P.plum)
        r.rect(4, 5, 4, 18, P.snow)
        r.rect(9, 5, 2, 17, P.iron)
        r.rect(3, 7, 9, 2, P.coral)
        r.rect(3, 18, 9, 2, P.coral)
        r.rect(5, 12, 5, 4, P.plum)
        r.rect(6, 13, 3, 2, P.aqua)
        for j in 0..<7 { r.rect(4+j/2, 23+j, 7-2*(j/2), 1, P.coral) }
        r.rect(5, 0, 5, 4, P.edge)
        r.rect(4, 0, 7, 1, P.iron)
        return r
    }()
}
