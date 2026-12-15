extension Raster {
    mutating func agriculture(at x: Int, style: Structure, _ phase: Int) {
        if style == .hydroponics {
            for j in 0...1 {
                let u = x + (j == 0 ? -11 : 11)
                circle(u, 9, 10, P.plum)
                circle(u, 9, 9, P.aqua)
                circle(u, 9, 8, P.sea)
                line(u - 7, 12, u - 4, 15, P.snow)
                line(u + 4, 3, u + 7, 6, P.ice)
                for dx in [-4, 0, 3] {
                    rect(u+dx, 4, 1, 7+dx, P.lime)
                    rect(u+dx-2, 7 + dx, 3, 2, P.leaf)
                    rect(u+dx, 9 + dx, 3, 2, P.lime)
                }
            }
            module(x - 23, 0, 47, 7)
            return
        }
        if style == .corral {
            for j in [3, 7] { trim(x - 26, j, 52, P.cedar) }
            for j in stride(from: -25, to: 26, by: 6) {
                rect(x+j, 0, 2, 11, P.bark)
                rect(x+j, 1, 1, 9, P.canvas)
            }
            return
        }
        if style == .greenhouse {
            for i in -1...1 {
                let u = x + i*16
                for j in 0...6 {
                    rect(u - 8 + j, 9+j, 17-2*j, 1, P.iron)
                    rect(u - 7 + j, 9+j, 15-2*j, 1, P.aqua)
                    rect(u - 6 + j, 9+j, 5, 1, P.ice)
                }
                box(u - 8, 0, 17, 10, 0x51a897, P.slate)
                rect(u, 1, 1, 9, P.pale)
                for k in [-6,-3,2,5] { rect(u+k, 2, 2, 4+(k+7)%3, P.lime) }
                trim(u - 8, 9, 17, P.pale)
            }
            rect(x - 25, 1, 52, 1, P.ice)
            return
        }
        for i in 0..<3 {
            let y = i*2, u = x - 26 + i*3
            rect(u, y, 52 - i*6, 2, i == 0 ? P.sea : P.cedar)
            if style == .terrace { rect(u, y+1, 52 - i*6, 1, P.lime) }
        }
        for j in 0..<22 {
            let k = (j*7 + 3) % 5, edge = (phase + j/5) % 3 - 1
            let u = x - 24 + j*2, y = 3 + (j % 3) * 2
            line(u, 2, u + edge, y + k, k < 2 ? P.leaf : P.gold)
            rect(u + edge, y + k, 2, 3, j % 7 == 1 ? P.lime : P.gold)
            dot(u + edge, y+k+3, P.honey)
        }
        if style == .allotment {
            box(x + 9, 0, 15, 9, P.wood, P.edge)
            rect(x + 12, 4, 6, 4, P.window)
            trim(x + 7, 8, 19, P.iron)
            rect(x + 22, 6, 1, 9, P.slate)
            rect(x + 20, 14, 7, 1, P.iron)
        }
    }
}
