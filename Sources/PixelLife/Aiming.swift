import AppKit
import PixelArt
import WorldCore

/// Shared by the tiny desktop hit strip and the larger observation lens. Mouse
/// distances are in display points. Only normalized positions become world tiles.
@MainActor
final class Aim {
    let spell: Spell
    let expires: Double
    private(set) var tile: Int
    private(set) var startTile: Int?
    private(set) var entered = false
    private(set) var gesture = false
    private var start: NSPoint?
    private var began: Double?
    private var last: NSPoint = .zero
    private var trace: [TracePoint] = []
    private var path: [TracePoint] = []

    init(_ spell: Spell, x: Double, now: Double) {
        self.spell = spell
        tile = World.tile(at:x)
        expires = now+15
    }

    func begin(_ point: NSPoint, x: Double, option: Bool, time: Double) {
        start = point
        last = point
        began = time
        entered = true
        gesture = option && spell != .meteor
        trace.removeAll()
        path.removeAll()
        tile = World.tile(at:x)
        startTile = tile
    }

    /// Returns false if the user left the allowed strip or moved during a meteor hold.
    func move(_ point: NSPoint, in bounds: NSRect, x: Double, span: Double) -> Bool {
        entered = true
        last = point
        guard gesture || bounds.insetBy(dx:-2,dy:-2).contains(point) else { return false }
        if let start, spell == .meteor {
            return hypot(point.x-start.x,point.y-start.y) <= 8
        }
        let normalized = min(1, max(0,x))
        let distance = abs(World.center(tile)-normalized)*span
        if point == start || distance > span/48 + min(8,span/120) { tile = World.tile(at:normalized) }
        if gesture && trace.count < 2048 {
            trace.append(TracePoint(point.x,point.y))
            path.append(TracePoint(normalized,min(1,max(0,point.y/max(1,bounds.height)))))
        }
        return true
    }

    func resolve(at time: Double, preview: Bool = false) -> Cast? {
        if !preview && (startTile == nil || began == nil || time >= expires) { return nil }
        let held = began.map { time - $0 } ?? 0
        if gesture {
            let shape = Gesture.interpret(trace)
            guard let selected = shape ?? (preview ? spell : nil) else { return nil }
            if selected == .rain || selected == .shield {
                let horizontal = path.map(\.x)
                let from = World.tile(at:horizontal.min() ?? World.center(tile))
                let to = World.tile(at:horizontal.max() ?? World.center(tile))
                return Cast(selected,tile:to,from:from)
            }
            return Cast(selected,tile:tile,from:startTile)
        }
        let sweep = spell == .bolt && abs(last.x-(start?.x ?? last.x)) >= 18
        return Cast(sweep ? .rain : spell,tile:tile,from:startTile,held:held)
    }

    func decorate(_ scene: inout SceneInput, now: Double, drawTrail: Bool) {
        guard let cast = resolve(at:now,preview:true) else { return }
        scene.highlight = Double(cast.range.lowerBound)/24...Double(cast.range.upperBound+1)/24
        scene.highlightColor = switch cast.spell {
        case .rain: 0x69dff6
        case .grow: 0xbaf772
        case .shield: 0x73f3dc
        case .wind: 0xeaf2c4
        case .bolt: 0xffdb6c
        case .meteor: cast.fatal ? 0xff5234 : 0xff9e47
        }
        if spell == .meteor { scene.charge = min(1,cast.held/1.5) }
        if drawTrail && gesture { scene.stroke = Gesture.resample(path) }
    }
}

@MainActor
extension Host {
    func toggleLensSpell(_ spell: Spell) {
        let previous = lensAim?.spell
        disarm()
        guard previous != spell && section == .watch && pendingImpact == nil else { return }
        endTour()
        followTrain = false
        selectedResident = nil
        lensAim = Aim(spell,x:camera,now:now)
    }

    func finishInLens(_ aim: Aim) {
        let result = aim.resolve(at:now)
        lensAim = nil
        if let result {
            selection = result.end
            cast(result)
            if prefs.continuous && result.spell != .meteor {
                lensAim = Aim(aim.spell,x:World.center(selection),now:now)
            }
        } else if aim.gesture { miss(at:aim.tile) }
    }

    func miss(at tile: Int) {
        stardust = (World.center(tile),timetable.seconds)
    }
}
