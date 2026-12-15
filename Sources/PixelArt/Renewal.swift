import WorldCore
import Foundation

/// A retiring train has one final stretch of track. Once it clears the cutting,
/// the right of way, both bridgeheads and the station are replaced in one pass.
/// No second departure timer, action or delayed callback survives the upgrade.
public struct Renewal: Sendable {
    public let previous: World
    public let departure: Double
    public var elapsed: Double
    public static let transfer = 3.0
    public static let duration = 5.2
    public var oldNetwork: Bool { elapsed < Self.transfer }
    public init(from world: World, departure: Double, elapsed: Double = 0) {
        previous = world
        self.departure = departure
        self.elapsed = elapsed
    }

    public func valid(for world: World) -> Bool {
        elapsed >= 0 && elapsed < Self.duration && previous.epoch == world.epoch &&
            previous.seed == world.seed && previous.homeland == world.homeland &&
            [1,-1,-2].contains(world.era.rawValue-previous.era.rawValue) &&
            world.disaster == nil && previous.disaster == nil
    }

    public var outbound: Double? {
        guard let rail = Rail(era:previous.era), oldNetwork else { return nil }
        let initial = rail.journey(at:departure)
        // Once the train has left the west cutting, never dispatch another one.
        guard initial.center > 0.108 && initial.center < 0.926 else { return nil }
        let u = min(1,elapsed / (Self.transfer - 0.2))
        let ramp = u < 0.22 ? u*u/0.44 : u-0.11
        return initial.center + (1.04-initial.center) * ramp/0.89
    }

    func progress(_ tile: Int) -> Double {
        let start: Double
        switch tile {
        case World.stationTile: start = Self.transfer - 0.68
        case 5, 6, 21: start = Self.transfer - 0.44
        default: start = 0.18 + Double((tile * 7 + 9) % 19) * 0.19
        }
        return max(0,min(1,(elapsed - start)/1.36))
    }
}

extension Raster {
    /// Two cross-braced bays, a moving deck, hoist and bright construction dust.
    /// The palette follows the local clock and never paints above the ground band.
    mutating func scaffold(x: Int, progress p: Double, phase: Int, light: Sunlight, span: Int) {
        let wood = light.color(0x94523b), trim = light.color(0xf0b154)
        let iron = light.color(0x3d4c5e), lamp = light.color(P.lamp)
        let k = min(1, min(p,1-p)*4.5)
        let height = Int(6 + 27*k)
        let end = max(5,min(23,span/2-2))
        for i in -1...1 {
            let a = x+end*i
            rect(a,5,2,height-4,wood)
            rect(a,5,1,height-4,trim)
            guard i < 1 else { continue }
            for y in stride(from:6,to:height-2,by:9) {
                let top = min(y+9,height)
                line(a+1,y,a+end,top,iron)
                line(a+1,top,a+end,y,iron)
                rect(a,y,end,1,trim)
            }
        }
        rect(x-end-2,height,2*end+6,2,iron)
        rect(x-end-1,height+1,2*end+4,1,trim)
        rect(x+end-4,height+2,5,2,lamp)
        let hook = x-end+3+Int(Double(2*end-6)*p)
        let depth = min(13+phase%4,height-5)
        rect(hook,height-depth,1,depth,iron)
        box(hook-3,height-depth,7,4,trim,wood)
        if p < 0.81 {
            for j in 0..<8 {
                let t = (phase+3*j)%11
                let u = x-end + (j*11+phase)%(end*2)
                rect(u,5+t,1+t%2,2,j%3 == 0 ? lamp : light.color(P.pale))
            }
        }
    }
}
