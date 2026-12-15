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
    var clock = Driver()
    var fraction: Double { clock.pending }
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
        clock = Driver()
        time = Double(step)/5
        lastShot = nil
        cinema = LastLightCinema()
        picture = nil
    }
}

@MainActor
extension Host {
    var canOpenRadio: Bool {
        world.canListen && pendingImpact == nil && storeHealthy && !updates.committing
    }

    func listenToRadio() {
        if world.listening == nil {
            guard canOpenRadio else { return }
            guard sendRadio(.connect) else {
                open(.watch)
                return
            }
            disarm()
            clearFlight(settle:false)
            endTour()
            resetCues()
            renewal = nil
            audio.stopEffects()
            followTrain = false
            if prefs.sound && !prefs.quiet && world.listening?.phase == .incoming { audio.play(Score.radio(reply:false)) }
        }
        open(.watch)
        refreshRadio()
    }

    /// Save the transition before switching away from the current scene.
    /// A tuning gesture can send many samples and does not touch the disk.
    @discardableResult
    func sendRadio(_ order: RadioOrder) -> Bool {
        if case .connect = order, !canOpenRadio { return false }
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
        case .connect, .restart, .disconnect, .dismiss:
            lastFrame = now
            relayScreen.reset(at:world.listening?.elapsed ?? 0)
            updateStatusIcon()
        case .depart, .finish: relayScreen.focus = nil
        default: break
        }
        if case .finish = order, prefs.sound && !prefs.quiet { audio.chime(.orbital,alternative:false) }
        if case .disconnect = order {
            audio.stopEffects()
            lastToast = "已返回河湾。可以从小屋菜单继续「余灯」。"
            lastDisplayCheck = 0
        } else if !tuning { refreshRadio() }
        objectWillChange.send()
        return true
    }

    func refreshRadio() {
        guard let story = world.listening else { return }
        let display = relayScreen
        let quiet = reduced
        display.picture = display.cinema.frame(story,time:display.time,fraction:display.fraction,
                                                center:display.focus,reduced:quiet)
        display.lastShot = display.shot(story,reduced:quiet)
    }

    func radioTick(_ delta: Double, at time: Double) {
        guard let before = world.listening else { return }
        let display = relayScreen
        if !before.paused && !options.has("render-ui") {
            display.time += delta
            display.clock.advance(&world,elapsed:delta,pace:.normal)
            if world.listening?.phase != before.phase {
                display.focus = nil
                if world.listening?.phase == .escort && prefs.sound && !prefs.quiet {
                    audio.play(Score.radio(reply:true))
                }
                persist()
            }
        }
        guard let current = world.listening else { return }
        var scene = SceneInput(time:display.time,light:sky)
        scene.showSun = false
        scene.showMoon = false
        scene.groundOnly = true
        scene.reduced = reduced
        scene.radioFraction = display.fraction
        input = scene
        if presenting {
            let bitmap = strip.paint(world,in:layout.viewport,input:scene)
            ground.draw(bitmap,view:layout.viewport,input:scene,weather:.rain,emphasizeEdges:emphasizeEdges)
        }
        if panelVisible {
            if display.picture == nil || display.lastShot != display.shot(current,reduced:scene.reduced) {
                refreshRadio()
            }
            let stepping = current.walking || current.phase == .incoming || current.phase == .searching
            if (stepping && current.elapsed != before.elapsed) || current.phase != before.phase ||
               current.waitTicks.map({ ($0+4)/5 }) != before.waitTicks.map({ ($0+4)/5 }) || time-lastPanelRefresh >= 1 {
                objectWillChange.send()
                lastPanelRefresh = time
            }
        } else if display.picture != nil && !options.has("render-ui") {
            display.picture = nil
            display.cinema = LastLightCinema()
        }
        if options.has("probe") || options.has("smoke") { stat.update(time:time,frameTime:now-time,host:self) }
    }

    /// The menu keeps all the usual escape routes while the compact strip
    /// follows the search party. Opening another page hangs up gracefully.
    func radioMenu(_ story: LastLight) {
        let title = NSMenuItem()
        title.title = "余灯  ·  "+story.title
        title.isEnabled = false
        menu.addItem(title)
        menu.addItem(ActionItem("观察末日…","antenna.radiowaves.left.and.right",key:"o") { [weak self] in self?.listenToRadio() })
        menu.addItem(ActionItem(story.paused ? "继续搜救" : "暂停搜救",story.paused ? "play" : "pause",key:"p") {
            [weak self] in self?.sendRadio(.pause)
        })
        menu.addItem(ActionItem("返回河湾","arrow.uturn.left") { [weak self] in self?.sendRadio(.disconnect) })
        menu.addItem(.separator())
    }
}
