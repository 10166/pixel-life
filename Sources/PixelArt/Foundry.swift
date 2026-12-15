import Foundation

extension Raster {
    mutating func brickWall(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: Ink = P.brick) {
        box(x, y, w, h, color, P.bark)
        for j in stride(from: y + 2, to: y + h - 1, by: 3) {
            for i in stride(from: x + 1 + j % 2 * 2, to: x + w - 3, by: 5) {
                rect(i, j, 3, 1, (j + i) % 3 == 0 ? 0xe38554 : 0x944336)
            }
        }
        rect(x + w - 4, y + 1, 3, h - 2, P.wood)
    }

    mutating func sash(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ dim: Bool = false) {
        box(x, y, w, h, dim ? P.glass : P.window, P.bark)
        rect(x + 1, y + h - 2, w - 2, 1, P.slate)
        rect(x, y + h / 2, w, 1, P.dark)
        rect(x - 1, y, w + 2, 1, P.canvas)
    }

    mutating func rowhouse(at x: Int, _ v: Int) {
        for i in 0...1 {
            let u = x - 17 + i * 17
            let y = 17 + ((i + v) % 2) * 4
            brickWall(u, 0, 18, y, i == 1 ? 0x993f34 : 0xc75e3c)
            for j in 0..<2 {
                sash(u + 2 + j * 7, y - 8, 5, 7, j == (v + i) % 3)
            }
            sash(u + 9, 3, 5, 6)
            box(u + 2, 0, 6, 9, P.wood, P.bark)
            rect(u + 3, 6, 4, 1, P.window)
            for j in 0..<5 {
                rect(u - 1 + j, y + j, 20 - j * 2, 1, P.dark)
                rect(u + j, y + j, 11 - j, 1, j % 2 == 0 ? P.slate : P.iron)
            }
            trim(u - 2, y, 22, P.pale)
            brickWall(u + 12, y + 3, 4, 6)
            trim(u + 11, y + 8, 6, P.cedar)
            if v == 2 && i == 0 {
                box(u+3,y+2,6,5,P.window,P.dark)
                trim(u+2,y+6,8,P.iron)
                rect(u+5,y+3,1,3,P.cedar)
            }
            if v == 3 && i == 1 {
                for j in 0..<4 { rect(u+1+j*4,7,4,3,j%2 == 0 ? P.coral : P.canvas) }
                box(u+6,1,10,6,P.window,P.wood)
                rect(u+11,2,1,5,P.wood)
            }
        }
    }

    mutating func archStation(at x: Int, _ phase: Int, hour: Double?) {
        // Riveted iron truss, barrel-vault glazing, suspended clock and low platforms.
        for i in [-26, -18, 15, 23] {
            brickWall(x + i, 0, 4, 19)
            trim(x + i - 1, 16, 6, P.canvas)
        }
        for j in 0...14 {
            let a = Int((26 * sqrt(1 - pow(Double(j) / 15, 2))).rounded())
            rect(x - a, 16 + j, 2 * a + 1, 1, P.edge)
            rect(x - a + 2, 16 + j, 2 * a - 3, 1, P.glass)
            rect(x - a + 1, 17 + j, 2 * a - 1, 1, P.iron)
            for k in stride(from: -a + 2, to: a - 1, by: 5) where j % 2 == 1 {
                dot(x + k, 16 + j, P.pale)
            }
        }
        for j in -4...4 {
            let u = x + j * 5
            let high = 16 + Int(sqrt(Double(625 - j*j*25)) * 0.6)
            line(u, 17, u, high, P.dark)
            line(u + 1, 17, u + 1, high, P.iron)
        }
        for j in stride(from: -26, through: 21, by: 6) {
            line(x + j, 20, x + j + 5, 16, P.edge)
            line(x + j, 16, x + j + 5, 20, P.edge)
        }
        trim(x - 30, 15, 61, P.canvas)
        trim(x - 27, 0, 55, P.iron)
        terminalClock(x,22,hour:hour,phase:phase)
        for i in [-13, 13] {
            rect(x + i, 10, 1, 5, P.dark)
            rect(x + i - 2, 10, 5, 2, P.lamp)
        }
    }

    mutating func terminalClock(_ x: Int, _ y: Int, hour: Double?, phase: Int) {
        circle(x, y, 5, P.bark)
        circle(x, y, 4, P.canvas)
        circle(x, y, 3, P.lamp)
        let time = hour ?? (10.0 + Double(phase % 60)/60)
        let (u, v) = orbit(x,y,2,.pi/2-time * .pi/6)
        let (m, n) = orbit(x,y,3,.pi/2-time * 2 * .pi)
        line(x,y,u,v,P.bark)
        line(x,y,m,n,P.dark)
    }

    mutating func waterTank(at x: Int) {
        for i in [-9, 7] { rect(x + i, 0, 3, 17, P.edge) }
        for i in [0, 7] {
            line(x - 7, i, x + 7, i + 8, P.slate)
            line(x - 7, i + 8, x + 7, i, P.slate)
        }
        brickWall(x - 11, 14, 23, 12, 0xab6246)
        for i in stride(from: -8, to: 8, by: 3) { rect(x + i, 15, 1, 11, P.cedar) }
        for i in [13, 17, 22] { trim(x - 12, i, 25, P.iron) }
        for i in 0..<6 { rect(x - 12 + i * 2, 26 + i, 25 - i * 4, 1, i % 2 == 0 ? P.dark : P.slate) }
        rect(x + 12, 4, 2, 15, P.bark)
        rect(x + 12, 4, 5, 1, P.iron)
    }

    mutating func works(at x: Int, _ phase: Int) {
        for j in [0,1] {
            let xx = x - 20 + j * 11, h = 30 - j * 4
            brickWall(xx, 2, 7, h - 2)
            rect(xx + 1, 3, 2, h - 4, 0xe08050)
            for k in 0...1 { trim(xx-1, h-1-5*k, 9, k == 0 ? P.iron : P.canvas) }
        }
        brickWall(x - 24, 0, 49, 14)
        for i in 0..<3 {
            let u = x - 24 + i * 16
            for j in 0..<9 {
                rect(u + 2*j, 13 + j, 17 - 2*j, 1, j == 8 ? P.edge : P.wood)
                rect(u + 2*j, 14 + j, 4, 1, P.iron)
                rect(u + 2*j, 13 + j, 4, 1, P.dark)
                if j < 5 { rect(u + 8 + j, 13 + j, 5 - j, 1, P.glass) }
            }
            rect(u + 16, 13, 1, 9, P.edge)
            sash(u + 3, 5, 5, 7)
            sash(u + 9, 5, 5, 7, i == 1)
        }
        box(x + 11, 0, 11, 9, P.edge, P.bark)
        for j in 0..<4 { rect(x + 13 + j*2, 1, 1, 3 + (phase + j*3) % 4, j % 2 == 0 ? P.fire : P.red) }
    }

    mutating func crane(at x: Int, _ phase: Int) {
        let u = x - 8
        brickWall(x - 20, 0, 23, 10)
        rect(u - 3, 9, 7, 16, P.dark)
        for j in 0..<3 {
            line(u - 2, 9 + j * 5, u + 2, 13 + j * 5, P.gold)
            line(u + 2, 9 + j * 5, u - 2, 13 + j * 5, P.cedar)
        }
        box(u - 7, 22, 14, 7, P.cedar, P.bark)
        rect(u - 1, 24, 6, 3, P.window)
        line(u - 4, 28, x + 17, 32, P.dark)
        line(u + 3, 23, x + 17, 32, P.edge)
        line(u + 4, 24, x + 17, 33, P.gold)
        let y = 10 + abs(phase % 20 - 10)
        rect(x + 16, y, 1, 33 - y, P.edge)
        rect(x + 14, y, 3, 2, P.dark)
        box(x + 10, y - 8, 10, 8, P.cedar, P.bark)
        line(x + 11, y - 7, x + 18, y - 2, P.gold)
        line(x + 18, y - 7, x + 11, y - 2, P.gold)
    }

    mutating func coalQuay(at x: Int) {
        trim(x - 16, 0, 33, P.iron)
        box(x - 11, 1, 18, 9, P.wood, P.bark)
        for j in 0..<6 { blob(x - 9 + j*3, 10 + j % 3, 2, 1, P.dark) }
        rect(x + 11, 0, 2, 17, P.edge)
        box(x + 9, 14, 6, 5, P.lamp, P.dark)
    }

    mutating func beacon(at x: Int, _ phase: Int) {
        for i in 0..<23 {
            let w = 7 - i / 7
            rect(x - w, i, w * 2 + 1, 1, P.bark)
            rect(x - w + 1, i, w * 2 - 1, 1, (i / 6) % 2 == 0 ? P.canvas : P.brick)
            rect(x + w - 2, i, 2, 1, (i / 6) % 2 == 0 ? P.cedar : P.wood)
        }
        trim(x - 7, 21, 15, P.iron)
        box(x - 4, 23, 9, 7, P.lamp, P.edge)
        rect(x - 3 + phase % 6, 24, 2, 5, P.snow)
        trim(x - 6, 29, 13, P.brick)
        trim(x - 3, 31, 7, P.coral)
        rect(x, 32, 1, 3, P.dark)
    }
}
