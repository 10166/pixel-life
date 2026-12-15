import Foundation

extension Raster {
    /// Swept tiled ridge with a lifted tip on either side.
    mutating func eaves(_ x: Int, _ y: Int, _ w: Int, _ h: Int, jade: Bool = false) {
        let c: Ink = jade ? 0x27746c : 0x3d5270
        let l: Ink = jade ? 0x74b39a : 0x8193a5
        for j in 0..<h {
            let span = w - (j * (w - 3)) / h
            rect(x - span, y + j, 2 * span + 1, 1, P.edge)
            rect(x - span + 1, y + j, span + 1, 1, c)
            rect(x - span + 1, y + j, 3, 1, l)
            for i in stride(from: 1, to: span - 1, by: 4) {
                dot(x + i, y + j, c)
                dot(x - i, y + j, l)
            }
        }
        trim(x - 5, y + h, 11, P.gold)
        trim(x - w, y - 1, 2 * w + 1, l)
        for i in [-1, 1] {
            line(x + i * (w - 5), y, x + i * (w + 1), y + 2, P.edge)
            line(x + i * (w - 4), y + 1, x + i * (w + 1), y + 3, l)
            dot(x + i * (w + 1), y + 4, P.gold)
        }
    }

    mutating func lantern(_ x: Int, _ y: Int) {
        rect(x, y - 4, 1, 9, P.bark)
        blob(x, y, 2, 2, 0xb82f31)
        rect(x - 1, y - 1, 3, 3, P.red)
        rect(x, y - 1, 1, 3, P.lamp)
        dot(x, y - 3, P.flame)
    }

    mutating func court(at x: Int, _ v: Int) {
        let w = 13 + v, h = 12 + (v % 2) * 3
        box(x - w, 0, 2 * w + 1, h, 0xefc387, P.wood)
        rect(x + 6, 1, w - 6, h - 1, 0xcc7e58)
        for i in stride(from: -w+2, through: w-1, by: 6) {
            box(x + i, h - 9, 5, 7, P.window, P.bark)
            rect(x + i + 2, h - 8, 1, 5, P.brick)
            rect(x + i - 1, 1, 1, h - 1, P.brick)
        }
        trim(x - w - 1, 0, 2 * w + 3, P.iron)
        box(x - 2, 0, 7, 10, P.wood, P.bark)
        rect(x + 1, 0, 1, 9, P.cedar)
        eaves(x, h, w + 3, 7, jade: v == 2)
        if v != 1 { lantern(x - w - 2, h - 5) }
    }

    mutating func wall(_ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        box(x, y, w, h, 0x746979, P.dark)
        for j in stride(from: 1, through: h - 1, by: 3) {
            rect(x + 1, y + j, w - 2, 1, P.slate)
            for i in stride(from: 1 + j % 2 * 3, through: w - 5, by: 6) {
                rect(x + i, y + j + 1, 4, 1, P.iron)
            }
        }
        for k in stride(from: 0, through: w - 4, by: 6) {
            box(x + k, y + h - 1, 4, 4, P.iron, P.dark)
        }
        trim(x - 1, y + h - 2, w + 2, P.pale)
    }

    mutating func gate(at x: Int, _ phase: Int) {
        wall(x - 28, 0, 57, 10)
        wall(x - 17, 0, 35, 15)
        box(x - 13, 14, 27, 9, P.brick, P.wood)
        for i in stride(from: -11, through: 10, by: 5) {
            box(x + i, 16, 4, 6, P.window, P.bark)
            rect(x + i - 1, 15, 1, 7, P.gold)
        }
        eaves(x, 22, 19, 8, jade: true)
        trim(x - 16, 14, 33, P.gold)
        for j in [-1, 1] {
            flag(x + j * 24, 11, phase: phase)
            lantern(x + j * 10, 10)
        }
        blob(x, 6, 6, 5, P.dark)
        rect(x - 6, 0, 13, 7, P.dark)
        blob(x, 5, 5, 5, P.bark)
        rect(x - 5, 0, 11, 5, P.bark)
        rect(x - 3, 0, 7, 8, P.edge)
        box(x - 5, 12, 11, 5, P.gold, P.bark)
        rect(x - 3, 14, 3, 1, P.wood)
        rect(x + 1, 14, 3, 1, P.wood)
        rect(x, 31, 1, 4, P.cedar)
        dot(x, 34, P.gold)
    }

    mutating func belfry(at x: Int, _ phase: Int) {
        wall(x - 10, 0, 21, 7)
        for i in [-9, -6, 6, 9] { rect(x + i, 6, 2, 17, P.bark) }
        for i in [-8, 8] { rect(x + i, 7, 1, 14, P.brick) }
        eaves(x, 21, 14, 9)
        rect(x, 28, 1, 6, P.wood)
        blob(x, 33, 1, 1, P.gold)
        let u = x + (phase % 6 == 1 ? 1 : 0)
        rect(x, 18, 1, 4, P.bark)
        box(u - 3, 11, 7, 8, P.cedar, P.wood)
        rect(u - 2, 12, 2, 6, P.gold)
        trim(u - 5, 10, 11, P.honey)
        dot(u, 9, P.gold)
        lantern(x - 12, 15)
        lantern(x + 12, 15)
    }

    mutating func waterwheel(at x: Int, _ phase: Int) {
        court(at: x - 8, 1)
        let u = x + 11
        circle(u, 10, 10, P.bark)
        circle(u, 10, 9, P.cedar)
        circle(u, 10, 7, P.dark)
        for blade in 0..<8 {
            let a = Double(blade) * .pi / 4 + Double(phase) * .pi / 24
            let (s, t) = orbit(u, 10, 10, a)
            line(u, 10, s, t, P.canvas)
            rect(s - 1, t - 1, 3, 2, P.wood)
        }
        blob(u, 10, 2, 2, P.gold)
        rect(x + 5, 0, 13, 1, P.aqua)
    }

    mutating func stonePier(at x: Int) {
        wall(x - 13, 0, 27, 4)
        rect(x - 3, 4, 2, 12, P.wood)
        rect(x + 7, 4, 2, 12, P.wood)
        eaves(x + 3, 15, 10, 5)
        lantern(x - 5, 10)
    }

    mutating func watchtower(at x: Int, _ phase: Int) {
        wall(x - 10, 0, 21, 11)
        for i in [-7, 6] { rect(x + i, 11, 2, 11, P.wood) }
        eaves(x, 21, 12, 6, jade: true)
        flag(x, 25, phase: phase)
        lantern(x, 16)
    }
}
