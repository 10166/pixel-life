import Foundation

extension Raster {
    mutating func apartment(at x: Int, _ v: Int) {
        let h = 22 + (v % 3) * 4
        let accent: Ink = [P.coral, P.sea, P.aqua, P.gold][v]
        box(x - 12, 0, 25, h, 0xe3ddcc, P.slate)
        rect(x + 6, 1, 6, h - 2, 0x6f889e)
        rect(x - 11, 2, 2, h - 3, accent)
        for floor in 0..<(h - 2) / 5 {
            let y = h - 5 - 5 * floor
            for col in 0..<4 {
                let c: Ink = (col + 2 * floor + v) % 3 == 0 ? P.glass : P.window
                rect(x - 8 + col * 5, y, 3, 3, c)
                rect(x - 8 + col * 5, y + 2, 3, 1, P.slate)
            }
            rect(x - 13, y - 1, 12, 1, P.snow)
            rect(x - 13, y - 2, 12, 1, P.iron)
            if floor % 3 == 0 { rect(x - 8, y, 4, 1, accent) }
        }
        trim(x - 13, h - 1, 27, P.snow)
        box(x + 1, h, 9, 4, P.pale, P.slate)
        rect(x + 5, h + 1, 3, 2, P.iron)
        if v == 0 {
            rect(x - 5, h + 1, 1, 8, P.slate)
            rect(x - 8, h + 6, 7, 1, P.iron)
        }
        if v == 3 {
            rect(x-11,h,11,4,P.glass)
            trim(x-12,h+3,13,P.ice)
            for j in 0..<4 {
                let u = x-11+j*3
                rect(u,h+4,2,2+j%2,P.pine)
                dot(u,h+6+j%2,P.lime)
            }
        } else if v == 1 {
            box(x-19,0,8,h-7,0x507d9b,P.slate)
            for j in 0..<3 { rect(x-18,4+j*5,5,3,j==1 ? P.window : P.aqua) }
            trim(x-20,h-7,10,P.snow)
        } else if v == 2 {
            for i in 0..<3 { rect(x-12+i*4,h+1,3,2,P.sea) }
            rect(x-13,h+3,13,1,P.aqua)
        }
        trim(x - 12, 0, 25, P.slate)
        box(x - 3, 0, 8, 6, P.glass, P.dark)
    }

    mutating func northStation(at x: Int, _ phase: Int) {
        // Concrete deck, glass lift cores, paired platform doors and a cantilever roof.
        for i in [-24, 18] {
            box(x + i, 0, 7, 26, 0x89a6b8, P.slate)
            rect(x + i + 1, 1, 2, 24, P.pale)
            rect(x + i + 4, 3, 2, 19, P.glass)
        }
        box(x - 28, 10, 57, 14, 0x4a7c99, P.slate)
        for i in stride(from: -26, through: 22, by: 7) {
            rect(x + i, 12, 5, 10, P.glass)
            rect(x + i + 2, 12, 1, 10, P.dark)
            rect(x + i, 17, 5, 1, P.pale)
            rect(x + i, 20, 5, 1, i == -5 ? P.window : P.ice)
        }
        for i in [-18, 18] {
            line(x + i, 17, x + i - 7, 28, P.snow)
            line(x + i, 17, x + i + 7, 28, P.snow)
        }
        rect(x - 34, 24, 69, 4, P.edge)
        rect(x - 32, 27, 65, 2, P.pale)
        rect(x - 28, 29, 57, 1, P.snow)
        rect(x - 35, 26, 71, 1, P.snow)
        rect(x - 32, 25, 65, 1, P.signal)
        rect(x - 25, 23, 51, 1, P.lamp)
        box(x - 8, 20, 17, 5, P.sea, P.dark)
        for i in -2...2 { rect(x + i*3 - 1, 22, 2, 1, i == phase % 5 - 2 ? P.lamp : P.ice) }
        for i in [-29, 23] { trim(x + i, 9, 7, P.gold) }
    }

    mutating func offices(at x: Int, _ phase: Int) {
        // High blue glazing, recessed lift and a moving yellow car.
        box(x - 16, 0, 24, 32, 0x41759a, P.edge)
        box(x + 6, 0, 12, 24, 0x6c91ad, P.slate)
        rect(x - 15, 1, 3, 30, P.aqua)
        rect(x - 2, 1, 8, 30, 0x204562)
        for j in 0..<7 {
            for i in 0..<4 {
                let tone: Ink = (i * 7 + j * 3) % 5 < 2 ? P.window : P.glass
                rect(x - 11 + i * 4, 3 + j * 4, 3, 3, tone)
            }
            rect(x - 14, 2 + j * 4, 19, 1, P.slate)
            if j < 5 { rect(x + 13, 3 + j * 4, 3, 2, j % 3 == 1 ? P.window : P.glass) }
        }
        for i in 0..<14 {
            rect(x - 14 + i, 21 + i / 2, 2, 2, 0x88cdd3)
            dot(x - 14 + i, 19 + i / 2, 0x82b3cb)
        }
        rect(x + 7, 1, 5, 22, P.dark)
        rect(x + 8, 2, 1, 20, P.iron)
        box(x + 7, 2 + abs((phase % 32) - 16), 5, 5, P.lamp, P.cedar)
        trim(x - 17, 31, 25, P.pale)
        trim(x + 6, 23, 13, P.snow)
        rect(x - 12, 33, 10, 1, P.iron)
        dot(x - 12, 34, P.red)
    }

    mutating func sorting(at x: Int, _ phase: Int) {
        box(x - 24, 0, 31, 21, P.pale, P.slate)
        rect(x - 23, 12, 29, 6, P.sea)
        for i in stride(from: -22, through: 1, by: 4) {
            rect(x + i, 13, 3, 4, i < -10 ? P.glass : P.window)
        }
        trim(x - 25, 19, 33, P.snow)
        rect(x - 23, 10, 29, 2, P.coral)
        box(x - 16, 0, 19, 10, P.dark, P.slate)
        rect(x - 11, 3, 36, 3, P.dark)
        for i in stride(from: -10, through: 20, by: 4) { dot(x + i + phase % 4, 4, P.iron) }
        let k = abs(phase % 24 - 12)
        let u = x + 7 + k, h = 12 + min(k, 12-k)
        rect(x + 11, 6, 5, 8, P.slate)
        for j in -1...1 {
            line(x + 13 + j, 9, x + 5 + j, 21, P.coral)
            line(x + 5 + j, 21, u + j, h, P.gold)
        }
        circle(x + 5, 21, 2, P.dark)
        dot(x + 5, 21, P.snow)
        rect(u - 2, h - 1, 5, 2, P.slate)
        box(u - 2, h - 6, 6, 5, P.canvas, P.bark)
    }

    mutating func turbine(at x: Int, _ phase: Int) {
        rect(x - 1, 0, 3, 20, P.slate)
        rect(x - 1, 1, 2, 19, P.snow)
        for blade in 0..<3 {
            let a = Double(blade) * 2 * .pi / 3 + Double(phase) * .pi / 24
            let (s,t) = orbit(x, 20, 14, a)
            let (u,v) = orbit(x, 20, 8, a - 0.19)
            line(x+1, 20, s+1, t, P.slate)
            line(x, 20, s, t, P.snow)
            line(x, 20, u, v, P.pale)
            line(u, v, s, t, P.snow)
            dot(s, t, P.red)
        }
        circle(x, 20, 2, P.iron)
        dot(x, 20, P.snow)
    }

    mutating func ferryStop(at x: Int, _ phase: Int) {
        box(x - 11, 2, 20, 11, P.pale, P.slate)
        rect(x - 10, 5, 18, 6, P.glass)
        for i in [-7, -3, 1, 5] { rect(x + i, 5, 1, 6, P.slate) }
        trim(x - 15, 12, 31, P.snow)
        trim(x - 12, 1, 29, P.pale)
        rect(x + 10, 3, 2, 8, P.slate)
        rect(x + 9, 9, 4, 2, phase % 8 == 1 ? P.lamp : P.signal)
    }

    mutating func airport(at x: Int, _ phase: Int) {
        box(x - 4, 0, 9, 21, P.pale, P.slate)
        rect(x + 1, 1, 2, 17, P.sea)
        for j in 0..<8 {
            let w = 6 + j / 2
            rect(x - w, 17 + j, 2*w+1, 1, P.slate)
            rect(x - w + 1, 17 + j, w*2 - 1, 1, j > 2 ? P.glass : P.iron)
        }
        for i in [-5,0,5] { rect(x + i, 20, 1, 5, P.dark) }
        trim(x - 11, 25, 23, P.snow)
        rect(x - 9, 24, 19, 1, P.lamp)
        rect(x, 26, 1, 7, P.slate)
        dot(x, 33, phase % 8 < 4 ? P.red : P.coral)
        let dx = Int(cos(Double(phase) * .pi / 12) * 5)
        line(x - dx, 29, x + dx, 29, P.iron)
    }
}
