import AppKit
import Combine
import PixelArt
import WorldCore

/// Publish animated pixels straight to the compositing layer. Moving the
/// camera should never re-layout the transcript, buttons or tuning dial.
@MainActor final class RelayScreen: ObservableObject {
    weak var canvas: RelayCanvas?
    var picture: Raster? {
        didSet { if let picture { canvas?.show(picture) } }
    }
    @Published var focus: Int?
    var cinema = LastLightCinema()
    var fraction: Double = 0
    var time = 0.0
    struct Shot: Equatable {
        let frame, column: Int
        let focus: Int?
        let phase: LastLight.Phase
        let signal, reduced: Bool
    }
    var lastShot: Shot?

    func shot(_ story: LastLight, reduced: Bool) -> Shot {
        Shot(frame:reduced ? 0 : Int(time*12),column:Int(story.position(fraction:fraction).rounded()),
             focus:focus,phase:story.phase,signal:story.inRange,reduced:reduced)
    }

    func reset(at step: Int = 0) {
        focus = nil
        fraction = 0
        time = Double(step)/5
        lastShot = nil
        cinema = LastLightCinema()
        picture = nil
    }
}

@MainActor
extension Host {
    /// The crisis is already committed by advanceCivilization. Never open or
    /// focus a window here. An existing watch and the strip change together.
    func nightBegan() {
        guard let story = world.listening else { return }
        disarm()
        clearFlight(settle:false)
        endTour()
        endDuet()
        resetCues()
        renewal = nil
        crisisBegan = nil
        subject = nil
        momentary = nil
        followTrain = false
        selectedResident = nil
        audio.stopEffects()
        relayScreen.reset(at:story.elapsed)
        driver = Driver()
        if panelVisible && section == .watch { refreshRadio() }
        if prefs.sound && !prefs.quiet && story.phase == .incoming { audio.play(Score.radio(reply:false)) }
        updateStatusIcon()
        objectWillChange.send()
    }

    /// Write choices before publishing them. A moving tuning needle only
    /// needs the next normal save or phase transition.
    @discardableResult
    func sendRadio(_ order: RadioOrder) -> Bool {
        guard world.listening != nil && storeHealthy && !updates.committing else { return false }
        var next = world
        guard next.radio(order) else { return false }
        let tuning: Bool
        if case .tune = order { tuning = true } else { tuning = false }
        if !tuning {
            var file = archive()
            file.world = next
            guard save(file,sync:true) else { return false }
        }
        world = next
        switch order {
        case .depart, .finish, .rebuild, .answer: relayScreen.focus = nil
        default: break
        }
        if case .finish = order, prefs.sound && !prefs.quiet { audio.chime(.orbital,alternative:false) }
        if !tuning && panelVisible && section == .watch { refreshRadio() }
        objectWillChange.send()
        return true
    }

    func refreshRadio() {
        guard let story = world.listening else { return }
        let display = relayScreen
        let quiet = reduced
        display.picture = display.cinema.frame(story,time:display.time,fraction:display.fraction,
                                                center:display.focus,reduced:quiet,town:world,light:sky)
        display.lastShot = display.shot(story,reduced:quiet)
    }

    func radioTick(_ delta: Double, at time: Double) {
        guard let before = world.listening else { return }
        let display = relayScreen
        if !before.paused && !options.has("render-ui") && time >= retryRebirthAt {
            var next = world
            var clock = driver
            clock.advance(&next,elapsed:delta,pace:prefs.pace)
            let changed = next.listening?.phase != before.phase
            if changed && (next.listening == nil || next.listening?.phase == .dawn) {
                var file = archive()
                file.world = next
                guard save(file,sync:true) else {
                    retryRebirthAt = time+8
                    return
                }
            }
            driver = clock
            display.fraction = clock.pending
            display.time += delta
            if next.tick != world.tick { world = next }
            if changed {
                display.focus = nil
                if world.listening?.phase == .escort && prefs.sound && !prefs.quiet {
                    audio.play(Score.radio(reply:true))
                }
                if world.listening != nil && world.listening?.phase != .dawn { persist() }
                updateStatusIcon()
            }
        }
        guard let current = world.listening else {
            audio.stopEffects()
            relayScreen.reset()
            lastFrame = now
            lastDisplayCheck = 0
            presentation = PresentationPositions()
            driver = Driver()
            frameTile(World.stationTile)
            lastToast = world.journal.last?.text ?? "北门亮起来了。"
            scheduleBell(delay:0.6)
            objectWillChange.send()
            return
        }
        var scene = SceneInput(time:display.time,light:sky)
        scene.showSun = false
        scene.showMoon = false
        scene.groundOnly = true
        scene.reduced = reduced
        scene.radioFraction = display.fraction
        input = scene
        if presenting {
            let bitmap = strip.paint(world,in:layout.viewport,input:scene)
            ground.draw(bitmap,view:layout.viewport,input:scene,weather:current.ending == nil ? .rain : .clear,emphasizeEdges:emphasizeEdges)
        }
        if panelVisible && section == .watch {
            if display.picture == nil || display.lastShot != display.shot(current,reduced:scene.reduced) {
                refreshRadio()
            }
            let stepping = current.walking || current.phase == .incoming || current.phase == .searching || current.restoring
            if (stepping && current.elapsed != before.elapsed) || current.phase != before.phase ||
               current.waitTicks.map({ ($0+4)/5 }) != before.waitTicks.map({ ($0+4)/5 }) || time-lastPanelRefresh >= 1 {
                objectWillChange.send()
                lastPanelRefresh = time
            }
        } else if display.picture != nil && !options.has("render-ui") {
            display.picture = nil
            display.cinema = LastLightCinema()
        }
        // The live crisis owns the desktop, not the history player's clock.
        // Keep a remembered scene, a comparison or a screening moving while
        // the same crew continues to walk out on the Dock.
        if panelVisible && section != .watch {
            if section == .journal || (section == .legends && cabinetItem == nil) {
                if screening != nil { tickScreening() }
                scene.groundOnly = false
                detailFrame(world,scene)
            }
            if time-lastPanelRefresh > 0.9 || current.phase != before.phase {
                objectWillChange.send()
                lastPanelRefresh = time
            }
        }
        if options.has("probe") || options.has("smoke") { stat.update(time:time,frameTime:now-time,host:self) }
    }

    func radioMenu(_ story: LastLight) {
        menu.addItem(ActionItem("观察苇湾…","binoculars",key:"o") { [weak self] in self?.open(.watch) })
        menu.addItem(ActionItem(story.paused ? "继续搜救" : "暂停搜救",story.paused ? "play" : "pause",key:"p") {
            [weak self] in self?.sendRadio(.pause)
        })
        if story.phase == .decision {
            for way in SafeHaven.allCases {
                menu.addItem(ActionItem(way.rawValue,way == .lights ? "lightbulb" : "ferry") {
                    [weak self] in self?.sendRadio(.finish(way))
                })
            }
        }
        if story.phase == .dawn && !story.restoring {
            menu.addItem(ActionItem("开始重建","sunrise") { [weak self] in self?.sendRadio(.rebuild) })
        }
        menu.addItem(ActionItem("编年史…","book",key:"j") { [weak self] in self?.open(.journal) })
        menu.addItem(.separator())
    }
}
