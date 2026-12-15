import Foundation
import WorldCore

/// The whole stop is derived from train time. No independent timers or emitters
/// can outlive an outgoing station. The doors are closed before the wheels turn.
public struct StationStop: Equatable, Sendable {
    public let rail: Rail
    public let progress: Double
    public let opening: Double
    public let transfer: Double

    public init?(_ rail: Rail, at time: Double, reduced: Bool = false) {
        guard time.isFinite, rail.journey(at:time).stopped else { return nil }
        self.rail = rail
        let position = Light.wrap(time/rail.period)*rail.period - rail.stationArrival
        let p = reduced ? 0.5 : min(1,max(0,position/rail.dwell))
        progress = p
        let edge = min(p,1-p)
        opening = max(0,min(1,(edge-0.035)/0.14))
        transfer = min(1,max(0,(p-0.19)/0.62))
    }

    public var activity: String {
        if progress < 0.175 {
            switch rail {
            case .steam: return "列车靠站，行李员放下踏板"
            case .bullet: return "车门与站台对齐"
            case .maglev: return "接驳桥伸向悬浮舱"
            }
        }
        if progress > 0.825 { return rail == .maglev ? "接驳桥收回，舱门封闭" : "车门合拢，准备发车" }
        switch rail {
        case .steam: return "行李员正把邮包送上车"
        case .bullet: return "通勤客提着行李换乘"
        case .maglev: return "接驳桥正向舱内转送物资"
        }
    }
}

extension Raster {
    mutating func exchange(_ stop: StationStop, at u: Int, trainWidth: Int, light: Sunlight) {
        guard stop.opening > 0 else { return }
        let t = stop.transfer, door = Int((stop.opening*3).rounded())
        let step = Int(t*14)
        let lifted = step%4 == 1 || step%4 == 3 ? 1 : 0
        let bone = light.color(P.pale), warm = light.color(P.lamp)
        switch stop.rail {
        case .steam:
            // Align the porter with the last real passenger door, never the tender.
            let coaches = (trainWidth-45)/29
            var doorOffset = coaches*29-6-trainWidth/2
            if doorOffset > 18 { doorOffset -= 29 }
            let x = u + doorOffset
            rect(x-4,8,9,10,P.bark)
            rect(x-3,9,7,8,light.color(P.brick))
            rect(x-door,9,2*door+1,8,P.dark)
            if door > 1 { rect(x-door,15,2*door+1,2,warm) }
            rect(x-4,8,9,1,bone)
            rect(x-3,7,7,1,light.color(P.cedar))
            rect(x-2,6,5,1,light.color(P.canvas))
            if door > 1 {
                let work = min(1,t*1.85)
                let port = x-7-Int((1-work+max(0,t-0.67)*2.96)*14)
                let lift = Int(min(1,max(0,(t-0.25)*3.5))*4)
                let y = 5 + (t < 0.5 || t > 0.7 ? lifted : 0)
                porter(at:port,y:y,step:step,light:light,coat:P.wood,cap:P.edge)
                if t < 0.78 {
                    let a = port + 3 + Int(min(1,max(0,(t-0.46)*4))*4)
                    box(a-1,7+lift,6,5,light.color(P.canvas),P.bark)
                    rect(a+1,7+lift,1,5,P.brick)
                    rect(a-1,9+lift,6,1,P.brick)
                } else if t > 0.88 {
                    line(port+2,y+4,port+5,y+10,light.color(P.canvas))
                    rect(port+5,y+9,4,3,0x63d798)
                }
            }
        case .bullet:
            let joint = (trainWidth-70)/32%2 == 0 ? u : u-16
            for sign in [-1,1] {
                let x = joint + sign*6
                // The boarding bridge is level with the train floor. A pair of
                // doors slide apart, revealing the lit vestibule behind them.
                rect(x-4,16,9,9,light.color(P.ice))
                rect(x-3,16,7,9,P.slate)
                rect(x-door,16,2*door+1,9,P.edge)
                rect(x-door,23,2*door+1,2,light.color(P.cabin))
                rect(x-door,16,2*door+1,1,warm)
                rect(x-1,25,3,1,door == 3 ? light.color(P.signal) : warm)
                if door == 3 && t > 0.025 && t < 0.975 {
                    let route = sign == -1 ? 1-t : t
                    let a = x + sign*Int(route*11)
                    let y = 15+lifted
                    porter(at:a,y:y,step:step,light:light,coat:sign < 0 ? P.pine : P.coral,cap:P.dark)
                    if route > 0.16 {
                        line(a-2,y+4,a-4,y+3,bone)
                        box(a-6,15,4,4,light.color(P.wood),P.edge)
                        rect(a-5,16,2,2,sign == 1 ? P.gold : P.ice)
                    }
                }
            }
        case .maglev:
            let pods = (trainWidth+3)/27
            let hatch = pods%2 == 0 ? u-13 : u
            let reach = Int((stop.opening*6).rounded())
            // A compression seal descends to the roof. Cargo is lowered from
            // the skybridge while the guide beam and levitation gap stay clear.
            guard reach > 0 else { return }
            let left = min(hatch-6,u-17)
            let right = max(hatch+6,u+17)
            rect(left,29,right-left+1,2,light.color(Port.sea))
            rect(left,30,right-left+1,1,light.color(P.ice))
            for sign in [-1,1] {
                rect(hatch+sign*5-1,30-reach,3,reach,light.color(P.ice))
                rect(hatch+sign*5,30-reach,1,reach,Port.alloy)
                rect(hatch+sign*5-2,29-reach,5,2,light.color(Port.orange))
            }
            if reach >= 5 {
                rect(hatch-4,18,9,7,P.edge)
                rect(hatch-4,18,9,1,light.color(P.signal))
                let drop = Int(min(1,max(0,t*1.4))*9)
                rect(hatch,27-drop,1,drop+2,bone)
                if t < 0.78 {
                    box(hatch-3,27-drop,7,6,light.color(Port.ember),Port.dusk)
                    rect(hatch-2,29-drop,5,1,light.color(Port.orange))
                    rect(hatch-1,28-drop,2,4,light.color(Port.shell))
                    dot(hatch,31-drop,Port.white)
                } else {
                    rect(hatch-2,21,5,1,light.color(P.signal))
                }
            }
        }
    }

    private mutating func porter(at x: Int, y: Int, step: Int, light: Sunlight, coat: Ink, cap: Ink) {
        let stride = step%4 == 2 ? 2 : 1
        rect(x-stride,y,2,3,P.dark)
        rect(x+1,y,2,3,P.dark)
        rect(x-2,y+2,5,4,P.edge)
        rect(x-1,y+3,4,3,light.color(coat))
        rect(x+1,y+3,1,3,light.color(P.canvas))
        rect(x-1,y+6,4,3,light.color(P.canvas))
        rect(x-2,y+6,2,3,P.bark)
        dot(x+2,y+7,P.edge)
        rect(x-2,y+9,5,1,light.color(cap))
        rect(x-2,y+8,6,1,light.color(cap))
        dot(x+2,y+9,light.color(P.lamp))
    }
}

extension Rail {
    /// On narrow desktops the distance beyond a portal may be shorter than
    /// half a carriage set. Ease farther into the tunnel *behind* the portal.
    /// The station, running times and visible landscape stay in the same place.
    func anchor(for center: Double, width: Int, length: Int) -> Int {
        let normal = center*Double(width)
        let path = Corridor(width:width)
        let half = Double(length/2+3)
        if normal < Double(path.west) {
            let span = max(1,Double(path.west)-0.105*Double(width))
            let extra = max(0,half-span)
            let k = (Double(path.west)-normal)/span
            return Int((normal-extra*k*k).rounded())
        }
        if normal > Double(path.east) {
            let span = max(1,0.93*Double(width)-Double(path.east))
            let extra = max(0,half-span)
            let k = (normal-Double(path.east))/span
            return Int((normal+extra*k*k).rounded())
        }
        return Int(normal.rounded())
    }
}

extension Raster {
    /// The outer walls occlude each end of the vehicle. Signal aspects are
    /// local to their approach so an unseen passing train never lights a city.
    mutating func portals(_ rail: Rail, at center: Double?, light: Light, weather: Weather, uniform: Bool) {
        let path = Corridor(width:width)
        let compact = width/24 < 34
        let span = compact ? 7 : 12
        for side in [1,-1] {
            let entry = side == 1
            let u = entry ? path.west : path.east
            let sun = Sunlight(hour:uniform ? 12 : light.local(at:Double(u)/Double(width)),weather:weather)
            let near = center.map { abs(Double(u) - Double(width)*$0) < 75 } ?? false
            let signal = sun.color(near ? P.red : P.signal)
            switch rail {
            case .steam:
                for i in 0..<span {
                    let x = u - side*i
                    let roof = 23 + min(5,i/2)
                    rect(x,5,1,roof-5,sun.color(i%4 == 1 ? P.bark : P.slate))
                    rect(x,roof,1,2,sun.color(P.leaf))
                    if i%3 == 0 { dot(x,roof+2,sun.color(P.lime)) }
                    if i < 5 {
                        rect(x,5,1,18-i/2,sun.color(P.dark))
                    } else {
                        for j in stride(from:6+i%2,to:roof-2,by:4) { dot(x,j,sun.color(P.iron)) }
                    }
                }
                for k in 0...3 {
                    line(u-side*6,5+k,u-side*6,18+k,sun.color(P.brick))
                    line(u-side*6,18+k,u+side,23+k,sun.color(k < 2 ? P.wood : P.cedar))
                }
                rect(u-side*5-1,9,3,10,sun.color(P.iron))
                rect(u-side*5-1,19,3,3,P.edge)
                dot(u-side*5,20,signal)
            case .bullet:
                let a = entry ? u-span : u
                box(a,10,span+1,17,sun.color(P.pale),sun.color(P.slate))
                for j in 0..<span {
                    let x = u-j*side
                    let height = min(6,j/2)
                    rect(x,26,1,height+1,sun.color(P.iron))
                    rect(x,27+height,1,2,sun.color(P.snow))
                    if j > 1 { rect(x,16,1,9,sun.color(j%3 == 2 ? P.slate : P.glass)) }
                }
                rect(a,12,span+1,2,sun.color(P.ice))
                rect(u-1,15,3,11,sun.color(P.edge))
                rect(u-1,26,3,1,signal)
                rect(u-side*span,5,2,6,sun.color(P.iron))
            case .maglev:
                let x = u - side*(span/2)
                for k in [0,1,2,3] {
                    let col = sun.color(k == 1 ? P.signal : (k == 2 ? Port.light : Port.alloy))
                    line(x+k,6,u+k,13,col)
                    line(u+k,13,u+k,24,col)
                    line(u+k,24,x+k,31,col)
                    line(x+k,31,x+k-side*4,31,col)
                }
                rect(x-3,4,9,4,sun.color(Port.dusk))
                rect(x-2,5,7,1,sun.color(Port.tide))
                rect(u,17,4,4,P.edge)
                rect(u+1,18,2,2,signal)
            }
        }
    }
}
