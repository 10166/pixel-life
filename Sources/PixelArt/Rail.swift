import Foundation
import WorldCore

public enum Rail: String, Sendable, CaseIterable {
    case steam, bullet, maglev
    public init?(era: Era) {
        switch era {
        case .steam: self = .steam
        case .electric: self = .bullet
        case .orbital: self = .maglev
        default: return nil
        }
    }
    public var deck: Int {
        switch self { case .steam: 6; case .bullet: 15; case .maglev: 13 }
    }
    public var clearance: Int { self == .maglev ? 2 : 0 }
    public var speed: Double {
        switch self { case .steam: 1; case .bullet: 1.7; case .maglev: 2.2 }
    }
    public var drivingTime: Double { 46 / speed }
    public var dwell: Double { self == .steam ? 4.4 : 2.8 }
    public var period: Double { drivingTime + dwell }
    public var stationArrival: Double { drivingTime*(World.center(World.stationTile)-0.105)/0.825 }

    /// The station is a fixed domain point. The integral of the speed ramp is
    /// matched on the inbound and outbound legs, including their zero-speed join.
    public func journey(at seconds: Double) -> (center: Double, speed: Double, stopped: Bool) {
        let entry = 0.105, exit = 0.93
        let station = World.center(World.stationTile)
        let t = Light.wrap(seconds / period) * period
        let approach = stationArrival
        let ramp = 0.24
        func eased(_ u: Double) -> (Double, Double) {
            let k = 1 / (1 - ramp / 2)
            return u < ramp ? (k * u * u / (2 * ramp), k * u / ramp) : ((u - ramp / 2) * k, k)
        }
        if t < approach {
            let (d, v) = eased(1 - t / approach)
            return (station - (station - entry)*d, v, false)
        }
        if t < approach + dwell { return (station, 0, true) }
        let (d, v) = eased((t - approach - dwell) / (drivingTime - approach))
        return (station + (exit - station)*d, v, false)
    }

    public func train(width: Int, phase: Int) -> Raster {
        let count = min(4, max(1, (width - 250) / 630 + 1))
        switch self {
        case .steam: return .steamTrain(coaches: count, phase: phase)
        case .bullet: return .bulletTrain(coaches: count)
        case .maglev: return .maglev(units: min(5, count + 2))
        }
    }
}

extension Raster {
    static func steamTrain(coaches: Int, phase: Int) -> Raster {
        // Articulated low tenders, brass-rimmed boiler and an eight-frame connecting rod.
        let stride = 29, tender = coaches * stride, head = tender + 17
        var r = Raster(width: head + 28, height: 17)
        r.rect(3, 3, r.width - 5, 2, P.edge)
        for i in 0..<coaches {
            let x = i * stride
            r.box(x + 1, 3, 26, 10, i % 2 == 0 ? 0x993e31 : P.pine, P.bark)
            r.trim(x, 12, 28, P.iron)
            r.rect(x + 2, 5, 24, 1, P.gold)
            for j in 0..<5 {
                r.box(x + 3 + j * 4, 7, 4, 5, P.window, P.edge)
                r.rect(x + 3 + j * 4, 10, 4, 1, P.canvas)
            }
            for j in [6,21] {
                r.circle(x+j, 2, 2, P.edge)
                r.dot(x+j, 2, P.pale)
            }
        }
        r.box(tender, 3, 15, 6, 0x414353, P.edge)
        r.rect(tender+2, 6, 11, 1, P.cedar)
        for j in 0..<5 { r.blob(tender + 3 + j*2, 9, 2, 1+j%2, P.edge) }
        for i in [4,11] { r.circle(tender+i, 2, 2, P.edge); r.dot(tender+i, 2, P.iron) }
        r.box(head+1, 5, 10, 10, 0x994032, P.edge)
        r.trim(head, 14, 13, P.iron)
        r.box(head+3, 9, 6, 5, P.lamp, P.edge)
        r.rect(head+5, 10, 1, 3, P.bark)
        r.box(head+10, 5, 14, 7, 0x354451, P.edge)
        r.rect(head+11, 10, 11, 1, P.iron)
        r.rect(head+12, 6, 1, 5, P.gold)
        r.rect(head+20, 6, 1, 5, P.gold)
        r.rect(head+13, 11, 4, 2, P.bark)
        r.rect(head+19, 11, 4, 6, P.edge)
        r.rect(head+18, 15, 6, 2, P.dark)
        r.rect(head+18, 15, 6, 1, P.gold)
        r.rect(head+23, 7, 2, 3, P.lamp)
        r.rect(head, 4, 26, 2, P.brick)
        r.line(head+24, 4, head+27, 1, P.coral)
        let dx = [0,1,2,1,0,-1,-2,-1][phase & 7]
        let dy = [2,1,0,-1,-2,-1,0,1][phase & 7]
        for j in [5,13,21] {
            r.circle(head+j, 3, 3, P.edge)
            r.circle(head+j, 3, 2, 0xbd5636)
            r.dot(head+j, 3, P.gold)
        }
        r.rect(head+5+dx, 3+dy, 17, 1, P.pale)
        return r
    }

    static func bulletTrain(coaches: Int) -> Raster {
        // A continuous ribbon of smoked glass. Both cabs have a long double-slope nose.
        let w = coaches * 32 + 70
        var r = Raster(width: w, height: 12)
        let cut = [9,3,1,0,1,3,6,9,12,15,19,22]
        for y in 0..<12 {
            let i = cut[y]
            let col: Ink = switch y {
            case 0: P.edge
            case 1: P.iron
            case 2: P.pale
            case 3: 0x167ec0
            case 5...8: 0x132a4a
            case 11: 0x657789
            default: 0xf8f9ef
            }
            r.rect(i, y, w - 2*i, 1, col)
            if (5...8).contains(y) {
                let nose = 15 - i
                r.rect(i, y, max(0, nose), 1, P.snow)
                r.rect(w-15, y, max(0, nose), 1, P.snow)
            }
        }
        for j in 0..<(coaches + 2) {
            let u = 3 + j * 32
            if j > 0 {
                r.rect(u-1, 1, 2, 10, P.slate)
                r.rect(u, 4, 1, 7, P.iron)
                r.rect(u+2, 5, 2, 3, P.glass)
                r.rect(u-4, 5, 2, 3, P.glass)
                r.rect(u-3, 0, 6, 1, P.dark)
            }
            for i in 0..<5 {
                let x = u + 5 + i * 5
                if x > 18 && x < w-20 {
                    r.rect(x, 6, 4, 2, P.cabin)
                    r.dot(x, 7, P.aqua)
                }
            }
        }
        for i in 0...3 {
            r.rect(6+i*2, 6+i, 5, 1, P.edge)
            r.rect(w-11-i*2, 6+i, 5, 1, P.edge)
        }
        r.rect(3, 4, 5, 1, P.red)
        r.rect(w-8, 4, 6, 1, P.lamp)
        r.rect(w-6, 3, 5, 1, P.snow)
        return r
    }

    static func maglev(units: Int) -> Raster {
        let step = 27
        var r = Raster(width: units * step - 3, height: 10)
        r.rect(9, 4, r.width-18, 2, P.violet)
        for j in 0..<units {
            let u = j * step
            for y in 0..<10 {
                let a = [6,4,2,1,0,0,1,2,3,5][y]
                let col: Ink = switch y {
                case 0: P.signal
                case 1: P.edge
                case 9: P.violet
                case 2: P.violet
                case 4...6: P.edge
                default: P.ice
                }
                r.rect(u+a, y, 24-a*2, 1, col)
            }
            r.rect(u+4, 5, 16, 1, P.signal)
            r.rect(u+6, 2, 12, 1, 0x6752db)
            r.rect(u+5, 7, 13, 1, P.neon)
            for i in [7,12,17] { r.rect(u+i, 4, 1, 2, P.plum) }
            if j == 0 { r.rect(1, 4, 3, 1, P.red) }
            if j == units - 1 { r.rect(u+20, 4, 4, 2, P.signal) }
        }
        return r
    }
}
