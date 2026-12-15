import AppKit
import SwiftUI
import WorldCore
import PixelArt
import Darwin

struct RuntimeStats {
    var next: Double = 0
    var last = 0.0
    var lastCPU = 0.0
    var samples = 0
    var total = 0.0
    var longest = 0.0
    var frames = 0
    var peakRSS = 0.0
    var initialCPU = 0.0
    var maxFrame = 0.0
    static func cpuSeconds() -> Double {
        var data = rusage()
        getrusage(RUSAGE_SELF,&data)
        return Double(data.ru_utime.tv_sec+data.ru_stime.tv_sec) + Double(data.ru_utime.tv_usec+data.ru_stime.tv_usec)/1_000_000
    }
    static func memoryMB() -> Double {
        var stats = mach_task_basic_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info_data_t>.size / MemoryLayout<integer_t>.size)
        let size = Int(count)
        let result = withUnsafeMutablePointer(to:&stats) { ptr in
            ptr.withMemoryRebound(to:integer_t.self,capacity:size) {
                task_info(mach_task_self_,task_flavor_t(MACH_TASK_BASIC_INFO),$0,&count)
            }
        }
        return result == KERN_SUCCESS ? Double(stats.resident_size)/1_048_576 : 0
    }
    @MainActor mutating func update(time: Double, frameTime: Double, host: Host) {
        total += frameTime
        longest = max(longest,frameTime)
        samples += 1
        frames += 1
        maxFrame = max(maxFrame,frameTime)
        guard time >= next else { return }
        let used = Self.cpuSeconds()
        if last == 0 { initialCPU = used }
        peakRSS = max(peakRSS,Self.memoryMB())
        if last != 0 {
            let cpu = 100*(used-lastCPU)/(time-last)
            let text = String(format:"cpu=%.2f%% rss=%.1fMiB fps=%.1f render=%.2fms max=%.2fms",cpu,
                              Self.memoryMB(),Double(samples)/(time-last),1000*total/Double(samples),longest*1000)
            let extra = "epoch=\(host.world.epoch) day=\(host.world.day) era=\(host.world.era.rawValue+1) count=\(host.world.people.count) active=\(NSApp.isActive) overlay=\(host.currentFlight != nil) tick=\(host.world.tick)"
            let line = "\(ISO8601DateFormatter().string(from:Date())) \(text) \(extra)\n"
            FileHandle.standardOutput.write(Data(line.utf8))
        }
        lastCPU = used
        next = time + (host.options.value("interval").flatMap(Double.init) ?? 15)
        last = time
        samples = 0
        total = 0
        longest = 0
    }
}

@MainActor
final class DesktopChecks {
    unowned let host: Host
    init(_ host: Host) { self.host = host }
    func run() {
        Task {
            try? await Task.sleep(for:.milliseconds(500))
            if host.options.has("render-ui") {
                do {
                    if host.options.has("effects") || host.options.has("fx-only") { try await renderEffects() }
                    if !host.options.has("fx-only") { try await renderUI() }
                }
                catch { print("UI snapshot failed",error); exit(1) }
                NSApp.terminate(nil)
            } else {
                do {
                    try await desktopSuite()
                    report("PASS desktop integration")
                    NSApp.terminate(nil)
                } catch {
                    report("FAIL " + error.localizedDescription)
                    exit(1)
                }
            }
        }
    }
}

extension DesktopChecks {
    private func capture(_ view: NSView, named name: String, in folder: URL) async throws {
        for _ in 0..<3 {
            view.layoutSubtreeIfNeeded()
            view.displayIfNeeded()
            host.detailFrame(host.world,host.input)
            try await Task.sleep(for:.milliseconds(72))
        }
        if let selected = host.readingMeeting, host.section == .legends {
            let aim = World.center(selected.key.tile)
            guard let surface = host.cameraView, surface.window === view.window else {
                report("FAIL detached scene \(name)")
                throw SaveFailure.invalid
            }
            guard host.previewCamera == aim, abs(surface.offset + surface.visible/2-aim) < 0.0004,
                  host.memoryFrame()?.1.meeting?.scene == selected.key else {
                report("FAIL framing \(name) aim \(aim) camera \(host.previewCamera) offset \(surface.offset) visible \(surface.visible) journal \(host.journalID ?? -1)")
                throw SaveFailure.invalid
            }
        }
        let rect = view.bounds
        guard let rep = view.bitmapImageRepForCachingDisplay(in:rect) else { throw SaveFailure.invalid }
        view.cacheDisplay(in:rect,to:rep)
        guard let data = rep.representation(using:.png,properties:[:]), data.count > 1200 else { throw SaveFailure.invalid }
        try data.write(to:folder.appendingPathComponent(name+".png"))
        report("PAGE \(name) \(Int(rect.width))×\(Int(rect.height)) pt  \(data.count) bytes")
    }

    private func signalScenes(_ folder: URL) async throws {
        let original = host.world, scene = host.input, selected = host.selection
        defer {
            host.world = original
            host.input = scene
            host.relayScreen.reset()
            host.clearHistorySelection()
            host.choosePage(.watch)
            host.frameTile(selected)
        }
        // One normal, playable settlement for the whole sequence. Use the
        // public forecast, a natural AI crisis and both endings of this night.
        var town = World.showcase(.orbital,seed:79)
        for _ in 0..<1_485 { town.step(crises:.frequent) }
        guard town.nightWarning, town.listening == nil else { throw SaveFailure.invalid }
        host.world = town
        host.input = SceneInput(time:0,light:host.sky)
        host.clearHistorySelection()
        host.open(.watch)
        host.frameTile(World.stationTile)
        guard let view = host.inspector?.contentView else { throw SaveFailure.invalid }
        try await capture(view,named:"余灯-前夜",in:folder)
        for _ in 0..<45 { host.world.step(crises:.frequent) }
        guard host.world.listening?.cause == .runawayAI, host.world.era == .electric else { throw SaveFailure.invalid }
        host.nightBegan()
        func photo(_ name: String) async throws {
            guard host.world.isConsistent, host.world.listening != nil else { throw SaveFailure.invalid }
            host.relayScreen.time = Double(host.world.listening?.elapsed ?? 0)/5
            host.refreshRadio()
            host.objectWillChange.send()
            try await capture(view,named:name,in:folder)
        }
        for _ in 0..<21 { host.world.stepRadio() }
        try await photo("余灯-来电")
        guard host.sendRadio(.answer) else { throw SaveFailure.invalid }
        try await photo("余灯-北门")
        for site in Refuge.allCases {
            guard host.sendRadio(.depart(site)) else { throw SaveFailure.invalid }
            for _ in 0..<300 where host.world.listening?.phase == .outbound { host.world.stepRadio() }
            guard let s = host.world.listening, s.phase == .searching else { throw SaveFailure.invalid }
            if site == .tram { try await photo("余灯-调频") }
            guard host.sendRadio(.tune(s.frequency)) else { throw SaveFailure.invalid }
            for _ in 0..<25 { host.world.stepRadio() }
            if site == .tram { try await photo("余灯-返程") }
            for _ in 0..<300 where host.world.listening?.phase == .escort { host.world.stepRadio() }
        }
        try await photo("余灯-选择")
        let choice = host.world
        for end in SafeHaven.allCases {
            host.world = choice
            guard host.sendRadio(.finish(end)) else { throw SaveFailure.invalid }
            for _ in 0..<185 { host.world.stepRadio() }
            try await photo("余灯-"+end.rawValue)
        }
        guard let data = Postcard.png(world:host.world,scene:host.input,center:0.5,quote:"") else { throw SaveFailure.invalid }
        try data.write(to:folder.appendingPathComponent("余灯明信片.png"))
        guard host.sendRadio(.rebuild) else { throw SaveFailure.invalid }
        for _ in 0..<LastLight.restoreTicks { host.world.stepRadio() }
        guard host.world.listening == nil, let dawn = host.world.journal.last(where:{ $0.radio?.ending == .passage }),
              host.world.journal.last?.cause == dawn.id else { throw SaveFailure.invalid }
        host.relayScreen.reset()
        host.frameTile(World.stationTile)
        host.objectWillChange.send()
        try await capture(view,named:"余灯-复明",in:folder)
        host.choosePage(.journal)
        host.showEntry(dawn)
        try await capture(view,named:"余灯-年表",in:folder)
    }

    func renderUI() async throws {
        let folder = host.store.folder.appendingPathComponent("UI")
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        host.prefs.pause = true
        let expanded = host.options.has("all-pages")
        if host.options.has("radio-only") { try await signalScenes(folder); return }
        if expanded {
            let trial = NSHostingView(rootView:TrialView(host:host,introduction:true).frame(width:512,height:86))
            let panel = GlassPanel(frame:host.layout.pad(width:512,height:86))
            panel.contentView = trial
            try await capture(trial,named:"试放",in:folder)
            panel.close()
        }
        for page in SectionID.allCases where page != .lab || host.showTestMenu {
            host.open(page)
            host.timetable.trainSeconds = (Rail(era:host.world.era)?.drivingTime ?? 0)*0.59
            guard let target = host.inspector, let view = target.contentView else { throw SaveFailure.invalid }
            if page == .legends { host.showStory(0,era:.electric) }
            if page == .watch && host.world.era >= .kingdom { host.frameTile(14) }
            if page == .settings { host.preferencesPage = 0 }
            if page == .journal, let entry = host.world.journal.last(where:{ $0.story == 0 }) {
                host.showEntry(entry)
            }
            try await capture(view,named:page.rawValue,in:folder)
            guard expanded else { continue }
            switch page {
            case .watch:
                if host.canSing {
                    let original = host.input
                    let start = host.now-ValleySong.fourth(1)+0.19
                    host.startDuet(at:start)
                    host.respond(at:start+ValleySong.fourth(0))
                    host.updateDuet(&host.input,at:host.now)
                    try await capture(view,named:"少一拍的歌",in:folder)
                    host.endDuet()
                    host.input = original
                }
                // Use the same onset tracker as live music with deterministic
                // synthetic input. Never request a system tap for a preview.
                var simulated = StreetMusic()
                var band: Concert?
                for i in 0...40 {
                    band = simulated.advance(host.world,seconds:1.0/15,energy:i%8 == 0 ? 1 : 0,allowed:true)
                }
                if let concert = band, (host.weatherOverride ?? host.world.weather) != .storm && !host.reduced {
                    host.streetMusic = simulated
                    host.input.music = concert
                    host.frameTile(concert.tile)
                    host.selectedResident = concert.player
                    try await capture(view,named:"街头乐队",in:folder)
                    host.streetMusic = StreetMusic()
                    host.input.music = nil
                    host.selectedResident = nil
                }
                host.startTour()
                try await capture(view,named:"自动取景",in:folder)
                host.toggleLensSpell(.meteor)
                try await capture(view,named:"陨星提示",in:folder)
                host.disarm()
                host.selectedResident = min(5,max(0,host.world.people.count-1))
                try await capture(view,named:"居民",in:folder)
                host.readFamily(host.selectedResident ?? 0)
                try await capture(view,named:"手艺簿",in:folder)
                host.showFamilyPhoto(0)
                try await capture(view,named:"儿时",in:folder)
                if let current = host.albumPhoto, let scene = host.memoryFrame(at:1.35) {
                    let portrait = Postcard.png(world:scene.0,scene:scene.1,center:host.previewCamera,quote:current.note)
                    try portrait?.write(to:folder.appendingPathComponent("人物明信片.png"))
                }
                host.visitFamily()
                host.follow(.dog)
                try await capture(view,named:"牧羊犬",in:folder)
                var pet = host.input
                pet.animal = .dog
                let dog = Postcard.png(world:host.world,scene:pet,center:host.camera,
                                       quote:host.world.flockDescription(.dog))
                try dog?.write(to:folder.appendingPathComponent("牧羊犬明信片.png"))
                host.follow(.sheep(0))
                try await capture(view,named:"领头羊",in:folder)
                host.followBird(0)
                try await capture(view,named:"观鸟",in:folder)
                if let lead = host.bird(at:0) {
                    let note = Postcard.png(world:host.world,scene:host.input,center:host.camera,quote:lead.kind.mark,bird:0)
                    try note?.write(to:folder.appendingPathComponent("飞鸟明信片.png"))
                }
                host.selectedResident = nil
                if let rail = Rail(era:host.world.era) {
                    host.followTrain = true
                    host.timetable.trainSeconds = rail.stationArrival + rail.dwell*0.52
                    try await capture(view,named:"随车",in:folder)
                    host.followTrain = false
                }
            case .workshop:
                host.studySelection = .conductors
                try await capture(view,named:"防雷",in:folder)
                host.studySelection = .roads
                try await capture(view,named:"驿路",in:folder)
                host.studySelection = nil
            case .legends:
                host.previewStoryBranch = true
                host.showStory(1,era:.village)
                try await capture(view,named:"分支",in:folder)
                host.previewStoryBranch = false
                for pair in Meeting.allCases {
                    host.openMeetings(pair)
                    host.previewStart -= 5.46
                    try await capture(view,named:pair.title,in:folder)
                }
            case .settings:
                for i in [1,2,3,4,5,7] {
                    host.preferencesPage = i
                    try await capture(view,named:"设置-\(i)",in:folder)
                }
                host.readHandbook()
                for chapter in HandbookChapter.allCases {
                    host.handbookChapter = chapter
                    try await capture(view,named:"手册-" + chapter.label,in:folder)
                }
            default: break
            }
        }
        if expanded,let view = host.inspector?.contentView {
            let original = host.world
            defer {
                host.world = original
                host.clearHistorySelection()
                host.choosePage(.watch)
            }
            host.choosePage(.watch)
            for region in Homeland.allCases {
                host.world = World.showcase(.kingdom,seed:1206,homeland:region)
                host.inviteNeighbours()
                host.occasion = (.homecoming,host.timetable.seconds-3.8,region.gatheringPlace)
                try await capture(view,named:region.gathering,in:folder)
                host.resetCues()
            }
            var danger = World.showcase(.orbital,seed:1206,homeland:.jiangnan)
            for _ in 0..<(World.ticksPerDay*10) {
                if danger.threat != nil { break }
                danger.step(crises:.frequent)
            }
            guard let omen = danger.threat else { throw SaveFailure.invalid }
            host.world = danger
            host.frameTile(omen.tile)
            try await capture(view,named:"灾变预警",in:folder)
            host.protectValley()
            guard host.world.threat?.sheltered == true else { throw SaveFailure.invalid }
            try await capture(view,named:"守住河岸",in:folder)
            host.resetCues()
            host.world = original
            if let site = host.world.marketSite, host.world.era >= .village {
                host.choosePage(.watch)
                host.visitMarket(site)
                try await capture(view,named:"互市邀约",in:folder)
                host.disarm()
                host.world.perform(Cast(.rain,tile:site))
                for _ in 0..<(World.ticksPerDay*2) { host.world.step(override:.clear) }
                try await capture(view,named:"农牧互市",in:folder)
                host.world = original
            }
            for _ in 0..<3 { host.world.perform(Cast(.wind,tile:3)) }
            guard let fair = host.world.naming(of:3) else { throw SaveFailure.invalid }
            host.choosePage(.watch)
            host.frameTile(3)
            try await capture(view,named:"风口",in:folder)
            host.reveal(fair,hereOnly:true)
            host.previewStart -= 3.1
            try await capture(view,named:"纸鸢节",in:folder)
            host.world = try archiveFixture()
            let second = host.world
            host.openScreening(.rain,epoch:1)
            host.showPart(1)
            host.previewStart -= 4.75
            try await capture(view,named:"第一场雨",in:folder)
            host.openScreening(.lightning)
            if let j = host.screening?.story.pages.firstIndex(where:{ $0.entry.ceremony == .grid }) {
                host.showPart(j)
                host.previewStart -= 1.26
            }
            try await capture(view,named:"第一束电",in:folder)
            host.openScreening(.stars)
            if let j = host.screening?.story.pages.firstIndex(where:{ $0.entry.ceremony == .firstStar }) {
                host.showPart(j)
                host.previewStart -= 2.82
            }
            try await capture(view,named:"第二次仰望",in:folder)
            host.leaveScreening()
            host.world.perform(Cast(.rain,tile:World.fordTile))
            host.openMeetings(.ferry)
            host.previewStart -= 6.72
            try await capture(view,named:"真实相逢",in:folder)
            host.pauseMemory(at:5.625)
            try await capture(view,named:"船灯定格",in:folder)
            guard let film = host.memoryPostcard() else { throw SaveFailure.invalid }
            try film.write(to:folder.appendingPathComponent("船灯明信片.png"))
            host.resumeMemory()
            host.world = second
            if let farm = host.world.marketSite {
                host.choosePage(.watch)
                host.frameTile(farm)
                host.world.perform(Cast(.rain,tile:farm))
                for _ in 0..<(World.ticksPerDay*2) { host.world.step(override:.clear) }
                try await capture(view,named:"羊毛棚",in:folder)
                host.world = second
            }
            guard let old = host.world.journal.first(where: { $0.story == 0 && $0.era == .electric }),
                  let signal = host.world.journal.last(where: { $0.kind == .signal }),
                  let launch = host.world.journal.first(where: { $0.kind == .launch }) else { throw SaveFailure.invalid }
            if let gate = host.world.journal.last(where:{ $0.kind == .era && $0.era == .kingdom }) {
                host.reveal(gate)
                host.timetable.trainSeconds = Rail.bullet.stationArrival + 0.95
                host.comparing = true
                host.timeDivider.move(to:0.48)
                try await capture(view,named:"北门今昔",in:folder)
                guard let pair = host.comparisonPostcard() else { throw SaveFailure.invalid }
                try pair.write(to:folder.appendingPathComponent("今昔明信片.png"))
                host.timeDivider.move(to:0.2)
                try await capture(view,named:"推开旧城",in:folder)
            }
            host.reveal(old,hereOnly:true)
            try await capture(view,named:"一地往事",in:folder)
            host.readChapter(old)
            try await capture(view,named:"两纪铜铃",in:folder)
            host.reveal(signal)
            host.previewStart -= 3.03
            try await capture(view,named:"旧信号",in:folder)
            host.reveal(launch)
            try await capture(view,named:"升空",in:folder)
            host.pauseMemory(at:1.80)
            try await capture(view,named:"火箭定格",in:folder)
            guard let rising = host.memoryPostcard() else { throw SaveFailure.invalid }
            try rising.write(to:folder.appendingPathComponent("升空明信片.png"))
            host.reel.seek(4.2)
            try await capture(view,named:"星翼定格",in:folder)
            guard let unfolded = host.memoryPostcard() else { throw SaveFailure.invalid }
            try unfolded.write(to:folder.appendingPathComponent("星翼明信片.png"))
            host.browseKeepsakes()
            try await capture(view,named:"旧物图录",in:folder)
            guard let selected = host.cabinetItem, let first = host.keepsakePostcard(selected),
                  let note = host.keepsakePostcard(.lantern) else { throw SaveFailure.invalid }
            try first.write(to:folder.appendingPathComponent("旧物明信片.png"))
            try note.write(to:folder.appendingPathComponent("预览明信片.png"))
            host.browseKeepsakes(.blueThread)
            try await capture(view,named:"未寻集",in:folder)
        }
        if expanded { try await signalScenes(folder) }
        let quote = Legend.book[0].chapters[host.world.era.rawValue]
        let art = Postcard.png(world:host.world,scene:host.input,center:host.camera,quote:quote)
        try art?.write(to:folder.appendingPathComponent("Postcard.png"))
    }
}

@MainActor
extension Host {
    func reportCalamity(_ trace: CrisisTrace) {
        let verified: Bool
        if trace.consequence == .saved { verified = true }
        else if let before = try? store.read(.beforeCrisis).world {
            verified = before.expectsCrisis && before.tick+1 == trace.tick &&
                before.era == trace.prior && before.homeland == world.homeland &&
                before.threat?.kind == trace.kind && before.threat?.consequence == trace.consequence
        } else { verified = false }
        let row = "[crisis] tick=\(trace.tick) epoch=\(world.epoch) area=\(world.homeland.rawValue) " +
            "cause=\(trace.kind.rawValue) outcome=\(trace.consequence.rawValue) before=\(trace.prior.rawValue+1) " +
            "after=\(world.era.rawValue+1) checkpoint=\(verified)\n"
        FileHandle.standardOutput.write(Data(row.utf8))
        if !verified || !world.isConsistent {
            FileHandle.standardError.write(Data("FAIL crisis checkpoint or recovering world\n".utf8))
            exit(1)
        }
    }

    /// Complete the timed check only after validating the actual bytes that a
    /// second process would load. The soak target never touches the player slot.
    func finishRun(_ limit: Double) {
        let elapsed = now - diagnosticStart
        let cpu = 100 * (RuntimeStats.cpuSeconds()-stat.initialCPU) / max(0.001,elapsed)
        let readings = String(format:"uptime=%.2fs frames=%d cpu=%.2f%% sampledPeakRSS=%.1fMiB maxFrame=%.2fms",
                              elapsed,stat.frames,cpu,stat.peakRSS,stat.maxFrame*1000)
        let panels = NSApp.windows.filter { $0 is GlassPanel && $0.isVisible }.count
        let journeyOK = !options.has("journey") || (world.epoch >= 2 && world.satellites.contains(1))
        let stored = persist(sync:true)
        let roundTrip = (try? store.restore())?.world == world
        var advanced = world.tick > Int(limit*4)
        if let baseline = radioBaseline, let scene = world.listening {
            let rendered = !guideProbe || (relayScreen.picture != nil && relayScreen.canvas?.hasFrame == true)
            let steps = scene.elapsed-baseline.elapsed
            advanced = world.tick == baseline.tick + steps && steps > Int(limit*4) && rendered
            let line = "[radio] begin=\(baseline.elapsed) end=\(scene.elapsed) phase=\(scene.phase.rawValue) rescued=\(scene.atHome) lens=\(guideProbe) rendered=\(rendered)\n"
            FileHandle.standardOutput.write(Data(line.utf8))
        }
        let ok = elapsed >= limit - 0.1 && world.isConsistent && stored && roundTrip &&
                 journeyOK && panels <= 1 && !panel.isKeyWindow && targeting == nil &&
                 stat.frames > Int(limit*4) && advanced
        let result = "\(ok ? "PASS" : "FAIL") longevity \(readings) epoch=\(world.epoch) day=\(world.day) era=\(world.era.title) residents=\(world.people.count) saves=\(roundTrip) panels=\(panels) tick=\(world.tick)\n"
        FileHandle.standardOutput.write(Data(result.utf8))
        if !ok { exit(1) }
    }
}
