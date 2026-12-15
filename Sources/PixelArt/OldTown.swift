import Foundation

extension Raster {
    func orbit(_ x: Int, _ y: Int, _ r: Int, _ radians: Double) -> (Int, Int) {
        (x + Int((Double(r) * cos(radians)).rounded()), y + Int((Double(r) * sin(radians)).rounded()))
    }

    mutating func tent(at x: Int, _ variant: Int, _ phase: Int) {
        // Two forked poles, broad deerskin folds, an open doorway and a red streamer.
        line(x - 16, 0, x + 3, 25, P.bark)
        line(x + 16, 0, x - 3, 25, P.bark)
        for y in 0..<21 {
            let w = 15 - (y * 7 / 10)
            rect(x - w, y, 2 * w + 1, 1, P.bark)
            rect(x - w + 1, y, w - 1, 1, y % 6 == 2 ? P.gold : P.canvas)
            rect(x, y, w, 1, 0xb7643c)
            rect(x + 1, y, w / 2, 1, 0xe9974f)
            if y == 5 || y == 6 || y == 15 { rect(x - w + 1, y, w * 2 - 1, 1, P.brick) }
            if y < 12 {
                rect(x - (12-y) / 3, y, 2 + (12-y) / 2, 1, P.bark)
                dot(x - (12-y) / 3 - 1, y, P.snow)
            }
        }
        rect(x - 1, 0, 3, 4, P.window)
        line(x - 18, 0, x - 8, 10, P.wood)
        line(x + 19, 0, x + 7, 10, P.wood)
        rect(x + 2, 23, 5, 2, P.coral)
        rect(x + 6, 22 + phase % 2, 4, 2, variant == 0 ? P.coral : P.brick)
        trim(x - 15, 0, 11, P.cedar)
        trim(x + 5, 0, 11, P.cedar)
    }

    mutating func hide(at x: Int) {
        for i in [-10, -7, 9, 11] { rect(x + i, 0, 2, 13, P.bark) }
        for y in 0..<7 {
            rect(x - 14 + y, 9 + y, 29 - 2 * y, 1, y == 6 ? P.bark : P.cedar)
            rect(x - 13 + y, 10 + y, 16 - y, 1, P.canvas)
        }
        trim(x - 15, 8, 30, P.gold)
        for i in 0..<4 { box(x - 7 + i * 4, 0, 5, 5 - i % 2, 0xce8442, P.wood) }
    }

    mutating func hearth(at x: Int, _ phase: Int) {
        for j in -2...2 {
            blob(x + j * 4, j % 2 == 0 ? 1 : 2, 2, 1, P.dark)
            rect(x + j * 4 - 1, 2, 3, 1, P.iron)
        }
        for i in [0, 3] {
            line(x - 6, 3 + i, x + 6, 6 - i, P.bark)
            line(x - 6, 4 + i, x + 6, 7 - i, P.cedar)
        }
        for i in -2...2 {
            let h = 9 - abs(i) * 2 + ((phase + i + 5) * 7 % 5)
            rect(x + i * 2 - 1, 4, 3, h - 2, 0xe44126)
            rect(x + i * 2, 4, 2, h, P.flame)
            rect(x + i * 2, 4, 1, h - 3, P.fire)
        }
        rect(x - 1, 4, 3, 5 + phase % 3, P.snow)
        for i in 0..<3 {
            let k = phase + i * 5
            dot(x + k * 3 % 9 - 4, 14 + k % 10, i == 1 ? P.fire : P.flame)
        }
        // A kettle, separate from the flames.
        line(x + 9, 1, x + 14, 16, P.bark)
        line(x + 19, 1, x + 13, 16, P.bark)
        rect(x + 14, 9, 1, 5, P.dark)
        blob(x + 14, 7, 3, 2, P.edge)
        rect(x + 12, 8, 3, 1, P.iron)
    }

    mutating func thatch(_ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        for i in 0..<h {
            let a = w - i
            rect(x - a, y + i, a * 2 + 1, 1, P.bark)
            rect(x - a + 1, y + i, a * 2 - 1, 1, 0xb56e32)
            rect(x - a + 1, y + i, a + 2, 1, 0xe2a33f)
            if i % 3 != 1 { rect(x - a + 1, y + i, a - 2, 1, P.gold) }
            for j in stride(from: -a + 2, through: a - 1, by: 5) {
                dot(x + j, y + i, j < 1 ? P.honey : 0xd98a34)
            }
        }
        trim(x - w, y - 1, 2 * w + 1, 0x9d562e)
        trim(x - w + h - 2, y + h, 2 * (w - h) + 5, P.canvas)
    }

    mutating func hut(at x: Int, _ variant: Int) {
        let w = 10 + variant, h = 10 + variant % 2
        box(x - w, 0, 2 * w + 1, h + 1, P.canvas, P.bark)
        rect(x + 3, 1, w - 4, h, 0xbf7840)
        for dx in [-w+2, -2, 3, w-2] { rect(x + dx, 1, 1, h, P.wood) }
        box(x - 1, 0, 6, 9, P.wood, P.bark)
        box(x - 8, 3, 5, 6, P.window, P.wood)
        rect(x - 6, 4, 1, 4, P.bark)
        rect(x + 7, h + 4, 3, 9, P.wood)
        thatch(x, h, w + 4, 9)
        rect(x + 5, 6, 2, 3, P.lamp)
    }

    mutating func yurt(at x: Int, _ v: Int) {
        box(x - 14, 0, 29, 13, P.snow, P.bark)
        for i in 0..<6 {
            rect(x - 15 + i, 12 + i, 31 - 2 * i, 1, P.wood)
            rect(x - 14 + i, 12 + i, 29 - 2 * i, 1, P.canvas)
            rect(x - 12 + i, 12 + i, 14 - i, 1, P.snow)
        }
        rect(x + 8, 1, 5, 11, P.canvas)
        trim(x - 15, 10, 31, P.sea)
        trim(x - 14, 2, 29, P.coral)
        box(x - 3, 0, 8, 10, P.window, P.wood)
        for i in [-12, -9, -6, 7, 10] {
            dot(x + i, 6, v == 0 ? P.coral : P.sea)
            rect(x + i - 1, 7, 3, 1, P.sea)
        }
        trim(x - 4, 18, 9, P.coral)
        rect(x + 3, 18, 2, 5, P.bark)
    }

    mutating func granary(at x: Int, _ phase: Int) {
        for i in [-13, -7, 5, 10] { rect(x + i, 0, 3, 8, P.bark) }
        box(x - 14, 4, 29, 15, 0x9f5439, P.bark)
        for i in stride(from: -12, through: 12, by: 3) {
            rect(x + i, 5, 1, 12, i < 5 ? 0xdb8c49 : P.cedar)
        }
        box(x - 4, 4, 9, 12, P.wood, P.bark)
        line(x - 3, 5, x + 3, 14, P.canvas)
        line(x - 3, 14, x + 3, 5, P.canvas)
        trim(x - 16, 3, 33, P.gold)
        thatch(x, 17, 18, 10)
        for i in 0..<3 { rect(x - 4 - i, 3 - i, 9 + i * 2, 1, P.wood) }
    }

    mutating func market(at x: Int, _ phase: Int) {
        for i in [-14, 12] { rect(x + i, 0, 2, 17, P.bark) }
        box(x - 15, 0, 31, 6, P.cedar, P.wood)
        for i in 0..<7 {
            blob(x - 12 + i * 4, 7, 2, 1, [P.coral,P.gold,P.lime][i % 3])
            let c = i % 2 == 0 ? P.coral : P.canvas
            rect(x - 17 + i * 5, 12, 5, 6, c)
            rect(x - 16 + i * 5, 11 + ((phase + i) % 5 == 0 ? 1 : 0), 3, 2, c)
        }
        trim(x - 17, 17, 35, P.honey)
        rect(x - 10, 3, 20, 1, P.wood)
    }

    mutating func mill(at x: Int, _ phase: Int) {
        for y in 0..<22 {
            let w = 9 - y / 6
            rect(x - w, y, 2 * w + 1, 1, P.wood)
            rect(x - w + 1, y, w + 2, 1, P.canvas)
        }
        thatch(x, 19, 10, 6)
        box(x + 2, 0, 5, 8, P.window, P.bark)
        for blade in 0..<4 {
            let a = Double(blade) * .pi / 2 + Double(phase) * .pi / 24
            let end = orbit(x, 20, 14, a)
            line(x, 20, end.0, end.1, P.bark)
            for j in 5..<14 {
                let (u, v) = orbit(x, 20, j, a)
                let (s, t) = orbit(u, v, 3, a + .pi / 2)
                line(u, v, s, t, j % 4 == 0 ? P.cedar : P.snow)
            }
        }
        blob(x, 20, 2, 2, P.bark)
        dot(x, 20, P.honey)
    }

    mutating func jetty(at x: Int) {
        for i in [-12, 0, 10] { rect(x + i, 0, 2, 9, P.bark) }
        trim(x - 16, 3, 33, P.cedar)
        rect(x - 11, 9, 1, 7, P.wood)
        box(x - 13, 11, 5, 5, P.lamp, P.wood)
        line(x + 1, 9, x + 9, 21, P.wood)
        line(x + 9, 21, x + 15, 5, P.cedar)
    }
}
