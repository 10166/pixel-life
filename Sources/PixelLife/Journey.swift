import AppKit
import PixelArt
import WorldCore

/// End-to-end diagnostic. Drives the production clock and simulated desktop
/// untouched up to launch. Destruction is injected only into a separate test save.
@MainActor
final class Journey {
    unowned let host: Host
    private let start: Double
    private var previous: Era?
    private var launchAt: Double?
    private var impactAt: Double?
    private var finished = false
    private var stages: [Era] = []
    private var shots = 0
    private var stations = Set<Era>()
    private var sawOrbit = false
    private var sawAshes = false
    private var sawNewcomers = false
    private var pictureDue: Double?
    private var shotFolder: URL { host.store.folder.appendingPathComponent("巡游",isDirectory:true) }
    init(_ host: Host) { self.host = host; start = host.now }

    private func log(_ text: String) {
        let t = String(format:"%.2f",host.now-start)
        FileHandle.standardOutput.write(Data("[journey \(t)s] \(text)\n".utf8))
    }

    /// Record only our own offscreen view. No other windows or desktop
    /// surfaces are read, and the process never orders an inspector on screen.
    private func guide() {
        guard let shot = host.tour.shot, let view = host.inspector?.contentView else { return }
        if shots != host.tour.changes {
            shots = host.tour.changes
            if shot.subject == .station { stations.insert(host.world.era) }
            sawOrbit = sawOrbit || shot.subject == .launch
            sawAshes = sawAshes || shot.subject == .impact
            sawNewcomers = sawNewcomers || (host.world.epoch > 1 && shot.subject == .firstStar)
            let wanted = shots <= 3 || [.launch,.newAge,.impact,.heritage].contains(shot.subject) ||
                shot.title.contains("不落星") || shot.subject == .station
            let pause: Double
            if shot.subject == .station, let rail = Rail(era:host.world.era) {
                pause = max(0.1,rail.stationArrival + rail.dwell/2 - host.timetable.trainSeconds.truncatingRemainder(dividingBy:rail.period))
            } else {
                pause = shot.subject == .launch ? 3.2 : shot.subject == .newAge ? 5.45 : shot.subject == .firstStar ? 3.23 : 0.6
            }
            pictureDue = wanted ? host.now + pause : nil
            log("guide \(shots) · \(shot.title) at \(host.selection) · \(shot.subject)")
        }
        guard let due = pictureDue, host.now >= due else { return }
        pictureDue = nil
        if shot.subject == .firstStar {
            guard host.input.ceremony?.event == .firstStar, let lens = host.cameraView,
                  abs(lens.offset+lens.visible/2-(World.center(shot.tile)+0.032+7/Double(host.layout.viewport.width))) < 0.003 else {
                log("FAIL first star framing"); exit(1)
            }
            log("PASS first star and observer framed at second glint")
        }
        do {
            view.layoutSubtreeIfNeeded()
            view.displayIfNeeded()
            let rect = view.bounds
            guard let rep = view.bitmapImageRepForCachingDisplay(in:rect) else { throw SaveFailure.invalid }
            view.cacheDisplay(in:rect,to:rep)
            guard let data = rep.representation(using:.png,properties:[:]) else { throw SaveFailure.invalid }
            try FileManager.default.createDirectory(at:shotFolder,withIntermediateDirectories:true)
            try data.write(to:shotFolder.appendingPathComponent(String(format:"%03d.png",shots)))
        } catch {
            log("FAIL could not inspect scenic camera")
            exit(1)
        }
    }

    func observe() {
        if host.guideProbe { guide() }
        guard !finished else { return }
        let w = host.world
        if previous != w.era {
            if w.epoch == 1 { stages.append(w.era) }
            previous = w.era
            log("era=\(w.era.title) day=\(w.day) epoch=\(w.epoch) route=\(w.route.rawValue) people=\(w.people.count) food=\(w.food)")
        }
        if w.hasLaunched && launchAt == nil {
            launchAt = host.now
            let chapters = w.journal.filter { $0.story == 0 }.map(\.era)
            log("orbit \(w.satellites) effect=\(host.currentFlight != nil) chapters=\(chapters.count)")
            if stages != Era.allCases || chapters != Era.allCases { log("FAIL invalid sequence"); exit(1) }
        }
        if let launchAt, host.now-launchAt > 9 && impactAt == nil {
            impactAt = host.now
            host.cast(Cast(.meteor,tile:14,held:1.6))
            log("cast meteor, snapshot=\(host.store.exists(.beforeImpact))")
        }
        let normal = host.prefs.pace == .normal
        if let impactAt, w.epoch == 2 {
            let elapsed = host.now-impactAt
            let old = try? host.store.read(.beforeImpact)
            let found = w.journal.contains { $0.title.contains("不落星") }
            guard old?.world.satellites == [1], w.satellites == [1], found,
                  w.disaster == nil, elapsed < (normal ? 130 : 15),
                  (4...8).contains(w.people.count), w.people.contains(where:{ $0.child && $0.job == .observe }),
                  host.currentFlight == nil else {
                log("FAIL invalid recovery"); exit(1)
            }
            if host.guideProbe {
                guard host.guiding, sawOrbit, sawAshes, sawNewcomers, shots > 20, stations.count == 3,
                      !host.panel.isKeyWindow, !NSApp.isActive, host.inspector?.isVisible == false else {
                    log("FAIL guide state"); exit(1)
                }
                log("PASS guide \(shots) shots, 3 stations, flight, ruins and returned satellite without foreground activation")
            }
            log("PASS 6 eras, satellite, snapshot, 不落星, \(w.people.count) new residents in \(String(format:"%.2f",elapsed))s")
            finished = true
            if !host.options.has("soak") { NSApp.terminate(nil) }
            else { host.prefs.pace = .normal }
        }
        if host.now-start > (normal ? 37_800 : 690) { log("FAIL journey timeout"); exit(1) }
    }
}
