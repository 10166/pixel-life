import Foundation
import WorldCore

/// A whole crossing is one uninterrupted flight. Species and heading change
/// only after the last tail feather has left the screen. No animation clock
/// or random sampling is added to the saved world.
public enum RiverBird: String, CaseIterable, Sendable {
    case swallow = "家燕", gull = "银鸥", goose = "大雁"

    public var mark: String {
        switch self {
        case .swallow: "红喉、叉尾，扇两下翅膀，就能贴着水面滑过一段。"
        case .gull: "白腹、黑翅尖，在入海口张开双翼，顺风寻找鱼群。"
        case .goose: "长颈，翅尖分开。跟在身后的两只，借着领头雁带起的风。"
        }
    }

    var spacing: Int {
        switch self { case .swallow: 16; case .gull: 20; case .goose: 22 }
    }
}

public struct BirdFlight: Sendable, Equatable {
    public let kind: RiverBird
    public let x, y, stroke: Int
    public let east, gliding: Bool

    public init(kind: RiverBird, x: Int, y: Int, stroke: Int, east: Bool, gliding: Bool = false) {
        self.kind = kind
        self.x = x
        self.y = y
        self.stroke = (stroke % 8 + 8) % 8
        self.east = east
        self.gliding = gliding
    }

    public static func position(_ i: Int, world: World, scene: SceneInput, width: Int) -> BirdFlight? {
        guard (0..<3).contains(i), (world.disaster?.age ?? 500) >= 300 else { return nil }
        let t = scene.reduced ? 1 : max(0,scene.time)
        let course = 0.16 + t/59
        let pass = Int(course)
        let kind: RiverBird
        switch (pass + Int(world.seed % 3)) % 3 {
        case 0: kind = .swallow
        case 1: kind = .gull
        default: kind = .goose
        }
        let weather = scene.weather ?? world.weather
        let east = pass.isMultiple(of:2)
        let sign = east ? 1 : -1
        let span = Double(width)
        let clock = t - Double(i)*0.6
        let fraction = course-Double(pass)
        let offset = Int((span+152)*fraction)-76
        let distance = kind == .goose && i == 2 ? 31 : i*kind.spacing
        var x = (east ? offset : width-offset)-sign*distance
        guard x >= -40 && x <= width+40 else { return nil }
        let at = min(1,max(0,Double(x)/span))
        let hour = scene.uniformNoon ? 12 : scene.light.local(at:at)
        let lamp = world.era >= .electric && (hour > 18.0 || hour < 5.5)
        let damp = weather.isWet || world.tiles[World.tile(at:at)].rain > 0
        let coming = scene.weather == nil && world.prediction?.weather.isWet == true
        let center = World.center(World.fordTile)
        let river = max(0,1-abs(at-center)*16)
        let ocean = min(1,max(0,(at-0.87)*14))
        let city = max(0,min(1,(at-0.37)*14,(0.86-at)*12))
        let local = kind == .gull ? ocean : (kind == .swallow ? river : 0)
        let dive = local*local*(3-2*local)
        var level = (damp ? 21.0 : (coming ? 25.0 : 29.0)) + 2.3*sin(clock*1.45)
        level -= dive*(damp ? 6 : 13)
        let formation = (i == 0 ? 0.0 : (i == 1 ? -4.0 : 3.0))
        level += formation * (1-0.35*dive)
        if lamp { level += city*max(0,33-level) }
        var scatter = 0.0
        if !scene.reduced {
            if let hover = scene.hover { scatter = max(0,1-abs(hover-at)*span/78) }
            if let wake = scene.wake, wake.active {
                let close = max(0,1-abs(wake.x-at)*span/114)
                let impulse = close*sin(wake.age*Double.pi/0.7)
                scatter = max(scatter,impulse)
                x += Int(impulse*Double(wake.direction)*12)
            }
            x += sign*Int(scatter*Double(10-9*i))
            level += scatter*Double(i == 1 ? -7 : 8)
        }
        let y = min(33,max(10,Int(level.rounded())))
        let gliding = scene.reduced || (scatter < 0.2 && (dive > 0.42 || (lamp && city>0.6) ||
            (clock+2).truncatingRemainder(dividingBy:4.8) > (kind == .gull ? 1.8 : 3.55)))
        let tempo = kind == .swallow ? 12.0 : (kind == .gull ? 8.0 : 7.5)
        let beat = Int(t*tempo) + 2*i
        return BirdFlight(kind:kind,x:x,y:y,stroke:beat,east:east,gliding:gliding)
    }
}

extension Raster {
    /// Two joints per wing. The elbow leads the wrist on the recovery stroke.
    /// A bird never draws more than six pixels above its shoulder.
    public mutating func bird(_ flight: BirdFlight, close: Bool, night: Bool = false) {
        let x = flight.x, y = flight.y, k = flight.stroke
        let f = flight.east ? 1 : -1
        let tip = flight.gliding ? 2 : [5,4,1,-3,-4,-2,1,4][k]
        let elbow = flight.gliding ? 1 : [2,1,0,-1,-1,0,2,3][k]
        let out = flight.gliding ? 7 : [3,5,7,5,3,4,5,4][k]
        let swift = flight.kind == .swallow
        let gull = flight.kind == .gull
        let edge: Ink = gull ? P.slate : (night ? 0x536b90 : P.edge)
        let feather: Ink = gull ? 0xccd9d9 : (swift ? (night ? 0x80acc8 : 0x375476) : (night ? 0xda9e7e : 0x996955))
        if !close {
            let lift = tip*3/4
            let reach = max(2,out-2)
            line(x-1,y,x-reach,y+lift,edge)
            line(x,y,x+reach,y+lift,edge)
            rect(x-1,y-1,3,1,P.snow)
            dot(x+2*f,y,gull ? P.canvas : edge)
            if swift {
                dot(x+f,y-1,P.coral)
                dot(x-3*f,y-2,edge)
            } else if !gull { line(x+2*f,y,x+4*f,y+1,P.dark) }
            return
        }
        // Distant wing and tail, then breast and nearer wing.
        line(x+f,y+1,x+4*f,y+elbow+1,edge)
        line(x+4*f,y+elbow+1,x+out*f,y+tip+1,edge)
        line(x+2*f,y+1,x+(out-1)*f,y+tip,feather)
        if swift {
            line(x-2*f,y,x-7*f,y+2,edge)
            line(x-2*f,y-1,x-7*f,y-3,edge)
        } else {
            line(x-f,y,x-6*f,y+1,edge)
            line(x-f,y-1,x-6*f,y,feather)
        }
        rect(x-3,y-1,7,2,edge)
        rect(x-2,y-2,5,1,P.snow)
        rect(x-(f == 1 ? 1 : 2),y-1,4,1,gull ? P.snow : feather)
        if flight.kind == .goose {
            line(x+2*f,y,x+6*f,y+2,P.dark)
            line(x+2*f,y-1,x+6*f,y+1,P.pale)
            rect(x+6*f-1,y+2,3,2,P.dark)
            dot(x+7*f,y+2,P.snow)
            dot(x+8*f,y+2,P.honey)
        } else {
            let head = x+3*f
            rect(head-1,y,3,2,edge)
            dot(head,y+1,P.snow)
            dot(head+2*f,y,P.gold)
            dot(head,y-1,swift ? P.coral : P.snow)
        }
        line(x,y,x-3*f,y+elbow,feather)
        line(x-3*f,y+elbow,x-out*f,y+tip,edge)
        line(x-f,y,x-(out-1)*f,y+tip,feather)
        if gull { dot(x-2*f,y+elbow,P.snow) }
        if flight.kind == .goose && abs(tip) > 2 {
            dot(x-(out+1)*f,y+tip,edge)
            dot(x-(out+2)*f,y+tip-1,edge)
        }
    }
}

