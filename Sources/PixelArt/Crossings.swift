import Foundation
import WorldCore

struct Corridor {
    let width: Int
    var west: Int { width * 4 / 24 }
    var east: Int { width * 20 / 24 }
    var riverStart: Int { width * 6 / 24 }
    var riverEnd: Int { width * 7 / 24 }
    var coast: Int { width * 22 / 24 }
    var station: Int { width * 29 / 48 }
    func center(_ tile: Int) -> Int { width * (2*tile+1) / 48 }

    // Landscape, people and animals use the same steps at both approaches.
    // The elevated footway faces the viewer, with trains behind and ferries below.
    func walkHeight(_ x: Int, era: Era, shore: Int = 5) -> Int {
        let deck = [5,8,12,6,15,13][era.rawValue]
        let distance = max(0,riverStart-x,x-riverEnd)
        if distance == 0 { return deck }
        if era < .kingdom { return shore }
        let tread = width >= 540 ? 2 : 1
        return max(shore,deck-(distance+tread-1)/tread)
    }
}

extension Raster {
    /// The track fits between two cuttings. No scheduled train nodes survive an era change.
    mutating func track(_ era: Era) {
        let line = Corridor(width: width)
        let a = line.riverStart, b = line.riverEnd
        let l = line.west, h = line.east
        let len = h - l
        switch era {
        case .camp:
            for u in stride(from: a+3, to: b, by: 9) {
                blob(u, 3 + (u/9)%2, 3, 1, P.slate)
                rect(u-1, 4, 3, 1, P.pale)
            }
        case .village:
            for u in stride(from: a, to: b+2, by: 14) {
                rect(u, 1, 2, 10, P.bark)
                rect(u, 9, 2, 2, P.canvas)
                self.line(u, 2, u+5, 6, P.wood)
            }
            trim(a-4, 5, b-a+8, P.cedar)
            for u in stride(from: a-3, to: b+3, by: 4) { rect(u, 7, 3, 1, P.gold) }
            rect(a, 9, b-a, 1, P.wood)
        case .kingdom:
            let spans = max(1, (b - a) / 33)
            for u in a-2...b+2 {
                let t = Double(u-a) * Double(spans) / Double(b-a)
                let f = 2*(t - floor(t)) - 1
                let gap = Int(8 * sqrt(max(0, 1 - f*f)))
                rect(u, gap, 1, 11-gap, P.dark)
                rect(u, gap+1, 1, 10-gap, u % 5 == 1 ? P.slate : P.iron)
                dot(u, gap+1, P.pale)
            }
            trim(a-3, 10, b-a+6, P.pale)
            rect(a-2, 14, b-a+5, 1, P.iron)
            for u in stride(from: a, through: b, by: 9) { rect(u, 11, 2, 5, P.pale) }
        case .steam:
            rect(l, 3, len, 3, P.bark)
            rect(l, 5, len, 1, P.iron)
            for u in stride(from: l, to: h, by: 5) { rect(u, 3, 2, 2, P.cedar) }
            // Exposed triangles distinguish the steel span from masonry and concrete.
            let cells = max(2,(b-a)/18)
            for i in 0..<cells {
                let x0 = a + (b-a)*i/cells, x1 = a + (b-a)*(i+1)/cells
                let middle = (x0+x1)/2
                for k in 0...1 {
                    self.line(x0, 6+k, middle, 16+k, k == 0 ? P.slate : P.iron)
                    self.line(middle, 16+k, x1, 6+k, k == 0 ? P.slate : P.iron)
                    rect(middle, 6, 1, 11, P.dark)
                }
                if i > 0 { trim(a + (b-a)*(2*i-1)/(2*cells), 16, x1-x0+1, P.iron) }
                rect(x0, 4, 2, 2, P.gold)
            }
            for i in [a, b] { rect(i-2, 0, 5, 5, P.dark) }
        case .electric:
            // A pale, shallow box girder on T-shaped piers, with space for the ferry.
            for i in 4...19 {
                let u = i*width/24
                pier(u)
                if i != 6 && width / 24 > 84 { pier(line.center(i)) }
                if i % 2 == 1 && i != 13 {
                    rect(u+8, 14, 1, 15, P.slate)
                    rect(u+3, 28, 6, 1, P.slate)
                    dot(u+3, 27, P.signal)
                }
            }
            rect(l, 11, len, 4, P.slate)
            rect(l, 12, len, 2, P.pale)
            rect(l, 14, len, 1, P.edge)
            for u in stride(from: l, to: h, by: 24) {
                rect(u, 12, 2, 2, P.iron)
                rect(u+2, 13, 4, 1, P.lamp)
            }
        case .orbital:
            for i in 4...20 {
                let u = width*i/24
                for dx in [-1,1] {
                    self.line(u,4,u+7*dx,10,Port.alloy)
                    self.line(u,3,u+6*dx,10,Port.shell)
                }
                rect(u-2,3,5,3,Port.dusk)
                rect(u,4,1,6,Port.tide)
                rect(u-2,5,5,1,Port.ember)
            }
            rect(l,10,len,3,Port.dusk)
            rect(l,12,len,1,Port.shade)
            for u in stride(from:l+2,to:h-5,by:13) {
                rect(u,11,6,1,Port.sea)
                dot(u+6,11,Port.shell)
            }
        }
        if era == .kingdom || era >= .electric {
            let shore = era == .kingdom ? 5 : 3
            let stone: Ink = era == .kingdom ? P.iron : Port.alloy
            for sign in [-1,1] {
                let edge = sign < 0 ? a : b
                for j in 1...24 {
                    let x = edge+j*sign
                    let h = line.walkHeight(x,era:era,shore:shore)
                    guard h > shore else { break }
                    rect(x,h-3,1,3,stone)
                    dot(x,h-1,era == .kingdom ? P.pale : Port.shell)
                    if era >= .electric && j%6 == 2 { dot(x,h-2,P.lamp) }
                }
            }
        }
    }

    private mutating func pier(_ u: Int) {
        rect(u - 2, 3, 5, 7, P.slate)
        rect(u - 2, 4, 3, 7, P.pale)
        rect(u - 4, 9, 9, 2, P.iron)
        rect(u - 6, 10, 13, 2, P.slate)
        rect(u - 6, 11, 13, 1, P.pale)
    }

    mutating func train(_ rail: Rail, center: Double, phase: Int, hour: Light, weather: Weather, moving: Bool, uniform: Bool = false,
                        stop: StationStop? = nil, reduced: Bool = false) {
        let route = Corridor(width: width)
        let wheelPhase = reduced ? 0 : max(0,Int(Double(width)*center))*8/19
        let art = rail.train(width:width,phase:wheelPhase)
        let u = rail.anchor(for:center,width:width,length:art.width)
        guard u + art.width / 2 >= route.west, u - art.width / 2 < route.east else { return }
        if rail == .maglev {
            for i in stride(from: route.west+2, to: route.east-5, by: 13) where abs(i-u) < art.width/2 + 16 {
                rect(i, 11, 6, 1, 0x78f8ff)
                if abs(i-u) < art.width/2 { rect(i+1, 10, 4, 1, 0x23b5c4) }
            }
        }
        let left = u - art.width/2, bottom = rail.deck + rail.clearance
        let palette = Sunlight(hour: uniform ? 12 : hour.local(at: center), weather: weather)
        if rail == .steam {
            let nose = left + art.width - 7
            for j in 0..<4 {
                let age = ((phase + j*5) % 20)
                let x = nose - (moving ? age*2 : age/2), y = 23 + age * (moving ? 2 : 3) / 4
                if route.west+6..<route.east-6 ~= x {
                    let c = palette.color(age <= 8 ? 0xe6e5d0 : 0xa6b1b5)
                    if age < 15 { blob(x, y, 2 + age/5, 1 + age/6, c) }
                    else { rect(x, y, 3, 1, c) }
                }
            }
        }
        // Light is local even within a long train straddling the terminator.
        let start = max(left, route.west), end = min(route.east, left + art.width)
        for x in stride(from: start, to: end, by: 8) {
            let local = Sunlight(hour: uniform ? 12 : hour.local(at: Double(x+4)/Double(width)), weather: weather)
            place(art, u, bottom, local, clip: x..<min(x+8,end))
        }
        if let stop { exchange(stop,at:u,trainWidth:art.width,light:palette) }
    }
}
