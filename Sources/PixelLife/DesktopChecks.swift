import AppKit
import IOSurface
import PixelArt
import WorldCore

private struct DesktopFailure: LocalizedError {
    let detail: String
    var errorDescription: String? { detail }
}

extension DesktopChecks {
    func report(_ line: String) {
        FileHandle.standardOutput.write(Data((line+"\n").utf8))
    }
    private func assertOK(_ test: Bool, _ text: String, line: Int = #line) throws {
        if !test { throw DesktopFailure(detail:"line \(line): \(text)") }
    }

    private func mouse(_ type: NSEvent.EventType, panel: NSPanel, tile: Int, y: CGFloat = 7) throws -> NSEvent {
        let point = NSPoint(x:panel.frame.width*World.center(tile),y:y)
        guard let event = NSEvent.mouseEvent(with:type,location:point,modifierFlags:[],
            timestamp:ProcessInfo.processInfo.systemUptime,windowNumber:panel.windowNumber,context:nil,
            eventNumber:1,clickCount:1,pressure:1) else { throw SaveFailure.invalid }
        return event
    }

    private func frameTests() throws {
        let surfaces = FrameSurfaces()
        let layer = CALayer()
        var sequence: [IOSurfaceID] = []
        for n in 0..<8 {
            // Odd widths force row padding. Transparent upper pixels, a left red
            // pixel and a blue baseline catch channel swaps, stale rows and flips.
            let width = n < 6 ? 719 : 1441
            var pattern = Raster(width:width,height:40)
            pattern.rect(0,0,width,1,0x137cb3)
            pattern.dot(n,38,0xfe3c07)
            guard let buffer = surfaces.prepare(pattern) else { throw DesktopFailure(detail:"missing IOSurface") }
            let id = IOSurfaceGetID(buffer)
            try assertOK(sequence.last != id, "writing into the displayed frame")
            sequence.append(id)
            try assertOK(IOSurfaceGetWidth(buffer) == width && IOSurfaceGetHeight(buffer) == 40, "surface geometry")
            try assertOK(IOSurfaceLock(buffer,.readOnly,nil) == 0, "surface not readable")
            let stride = IOSurfaceGetBytesPerRow(buffer)
            let ptr = IOSurfaceGetBaseAddress(buffer)
            let result = (0..<40).allSatisfy { y in
                let pixels = ptr.advanced(by:y*stride).assumingMemoryBound(to:Ink.self)
                return (0..<width).allSatisfy { pixels[$0] == pattern.read($0,39-y) }
            }
            IOSurfaceUnlock(buffer,.readOnly,nil)
            try assertOK(result,"surface alpha, BGRA or row order")
            layer.contents = buffer
        }
        try assertOK(Set(sequence.prefix(6)).count <= 3,"bounded frame buffers")
        for w in [719,1441,2560] {
            let source = Viewport(width:Double(w),band:36)
            var input = SceneInput(time:4,light:Light(hour:18.5))
            input.groundOnly = true
            input.weather = .rain
            var paint = Strip()
            let original = paint.paint(.showcase(.electric,population:48),in:source,input:input)
            for scale in [1,2] {
                let width = w*scale, height = 36*scale
                let map = EdgeMap(original,width:width,height:height)
                guard let actual = surfaces.prepare(original,enhance:map) else { throw SaveFailure.invalid }
                try assertOK(IOSurfaceLock(actual,.readOnly,nil) == 0,"cannot read outlined panel")
                let stride = IOSurfaceGetBytesPerRow(actual)
                let ptr = IOSurfaceGetBaseAddress(actual)
                let expected = original.emphasized(width:width,height:height)
                let same = (0..<height).allSatisfy { row in
                    let data = ptr.advanced(by:row*stride).assumingMemoryBound(to:Ink.self)
                    return (0..<width).allSatisfy { data[$0] == expected.pixels[row*width+$0] }
                }
                IOSurfaceUnlock(actual,.readOnly,nil)
                try assertOK(same,"outline must skip row padding and keep the exact colours")
            }
        }
        report("PASS IOSurface pixels, alpha, row stride, buffer reuse, resize and six high-contrast layouts")
    }

    private func metalTests() async throws {
        let kernel = MetalContours.Kernel.shared
        guard kernel.device != nil else {
            report("SKIP optional Metal contours on this device. CPU coverage passed.")
            return
        }
        let limit = ProcessInfo.processInfo.systemUptime+15
        while kernel.loading && ProcessInfo.processInfo.systemUptime < limit {
            try await Task.sleep(for:.milliseconds(10))
        }
        guard let metal = MetalContours() else {
            throw DesktopFailure(detail:kernel.failure ?? "Metal kernel took too long to compile")
        }
        let layer = CALayer()
        var count = 0, samples = 0
        for width in [719,1441,2560] {
            for band in [20,28,36] {
                let viewport = Viewport(width:Double(width),band:band)
                for scale in [1,2] {
                    let w = width*scale, h = band*scale
                    var last: IOSurfaceID?
                    for (clock,sky) in [(14.0,Weather.clear),(18.5,.rain),(22.7,.storm)] {
                        var input = SceneInput(time:clock,light:Light(hour:clock))
                        input.groundOnly = true
                        input.weather = sky
                        var paint = Strip()
                        let bitmap = paint.paint(.showcase(.electric,population:48),in:viewport,input:input)
                        try assertOK(metal.submit(bitmap,width:w,height:h,to:layer),"Metal not submitted")
                        let expected = bitmap.emphasized(width:w,height:h)
                        let deadline = ProcessInfo.processInfo.systemUptime+2
                        while metal.busy && ProcessInfo.processInfo.systemUptime < deadline {
                            try await Task.sleep(for:.milliseconds(1))
                        }
                        guard !metal.busy && !metal.failed, let frame = metal.displayed else {
                            throw DesktopFailure(detail:"no Metal display")
                        }
                        try assertOK(IOSurfaceGetID(frame) != last && IOSurfaceGetWidth(frame) == w &&
                                     IOSurfaceGetHeight(frame) == h,"Metal buffer order or geometry")
                        last = IOSurfaceGetID(frame)
                        try assertOK(IOSurfaceLock(frame,.readOnly,nil) == 0,"cannot inspect Metal frame")
                        let stride = IOSurfaceGetBytesPerRow(frame)
                        let ptr = IOSurfaceGetBaseAddress(frame)
                        let same = expected.pixels.withUnsafeBytes { original in
                            (0..<h).allSatisfy { row in
                                memcmp(ptr.advanced(by:row*stride),original.baseAddress!.advanced(by:row*w*4),w*4) == 0
                            }
                        }
                        IOSurfaceUnlock(frame,.readOnly,nil)
                        try assertOK(same,"Metal differs from CPU at \(w)×\(h), \(sky)")
                        count += 1
                        samples += w*h
                    }
                }
            }
        }
        // In-flight enhancements must never overwrite a plain frame.
        let frames = FrameSurfaces()
        let marker = Raster(width:719,height:40,background:0x91e6c3)
        frames.publishEnhanced(marker,width:1441,height:72,to:layer)
        frames.publish(marker,to:layer)
        let plain = layer.contents as AnyObject?
        try await Task.sleep(for:.milliseconds(50))
        try assertOK(plain != nil && plain === layer.contents as AnyObject?,"late enhanced frame")
        report("PASS Metal and CPU match pixel for pixel across \(count) frames, \(samples) pixels; no stale frame after toggling")
    }

    private func dockTests() throws {
        var checks = 0
        for scale in [1.0,2.0] {
            for origin in [CGPoint.zero, CGPoint(x:-2560,y:-441)] {
                let screen = CGRect(origin:origin,size:CGSize(width:2560,height:1440))
                let visible = CGRect(x:origin.x,y:origin.y+90,width:2560,height:1320)
                let falseDock = DockShelf.measure(screen:screen,visible:visible,scale:scale) { _ in true }
                try assertOK(falseDock == nil, "a full-screen Dock window must not become a shelf")
                for (x,w) in [(595.0,1370.0),(1030,500),(1190,180),(18,782),(1820,722)] {
                    let glass = CGRect(x:origin.x+x,y:origin.y+5,width:w,height:82)
                    let shape = CGPath(roundedRect:glass,cornerWidth:26,cornerHeight:26,transform:nil)
                    var queries = 0
                    let shelf = DockShelf.measure(screen:screen,visible:visible,scale:scale) { point in
                        queries += 1
                        return shape.contains(point)
                    }
                    guard let shelf else { throw DesktopFailure(detail:"missed Dock \(glass)") }
                    try assertOK(queries<80 && abs(shelf.center-glass.midX)<=1,"off-centre or unbounded Dock sampling")
                    for band in [20,28,36] {
                        for ratio in [1.0,0.75,0.25] {
                            var prefs = Preferences()
                            prefs.band = band
                            prefs.width = ratio
                            let layout = DisplayLayout(screen:screen,visible:visible,scale:scale,id:901,settings:prefs,dock:shelf)
                            let ground = layout.baseline
                            try assertOK(ground.width<=w && abs(ground.midX-glass.midX)<=1 &&
                                         abs(ground.width-shelf.width*ratio) <= 1/scale,"ground extends beyond Dock")
                            try assertOK(glass.maxY-ground.minY >= 0 && glass.maxY-ground.minY <= 1/scale &&
                                         shape.contains(CGPoint(x:ground.minX,y:ground.minY)) &&
                                         shape.contains(CGPoint(x:ground.maxX,y:ground.minY)),"gap at glass or rounded corner")
                            try assertOK(ground.minY*scale == (ground.minY*scale).rounded() &&
                                         layout.world.minY == ground.minY && layout.world.width == ground.width,
                                         "fractional pixel at the foundation")
                            try assertOK(layout.pad(width:512,height:86).minY>layout.world.maxY,"trial obscures a short Dock")
                            checks += 1
                        }
                    }
                }
            }
        }
        // Real panels must accept a position below NSScreen.visibleFrame.
        let old = host.prefs
        host.prefs.screenWidth = true
        host.prefs.width = 0.75
        let display = host.layout.usable
        try assertOK(abs(host.panel.frame.width-display.width*0.75) <= 1,"manual width")
        host.prefs.baseline = 4
        host.fitDock()
        let baseline = host.layout.baseline
        try assertOK(host.prefs.width == 1 && host.prefs.baseline == 0 && host.panel.frame == host.layout.world,
                     "Dock fit did not reset the panel")
        if display.minY-host.layout.screen.minY >= 16 {
            try assertOK(host.layout.restingOnDock && baseline.width < display.width && baseline.minY < display.minY,
                         "gap or spill on bottom Dock")
            host.prefs.baseline = -2
            try assertOK(host.panel.frame.minY == baseline.minY-2,"negative baseline is ignored")
        }
        host.prefs = old
        report("PASS Dock bending edges, narrow/pinned/negative displays, \(checks) fits, live panel \(baseline), screen \(display)")
    }

    private func hitTests() throws {
        let disabled = (CGSessionCopyCurrentDictionary() as? [String:Any])?["CGSSessionScreenIsLocked"] as? Bool ?? false
        guard !disabled else {
            report("SKIP physical input: desktop locked. Using only in-process events.")
            return
        }
        let p = host.layout.target(12)
        let cover = GlassPanel(frame:NSRect(x:p.x-28,y:p.y,width:56,height:20))
        cover.ignoresMouseEvents = false
        cover.level = NSWindow.Level(rawValue:NSWindow.Level.floating.rawValue-1)
        cover.backgroundColor = .windowBackgroundColor
        cover.orderFrontRegardless()
        defer { cover.orderOut(nil); cover.close() }
        let tap = NSPoint(x:p.x,y:p.y+6)
        let underlying = NSWindow.windowNumber(at:tap,belowWindowWithWindowNumber:0)
        try assertOK(underlying == cover.windowNumber,"click-through to the backing control")
        host.arm(.bolt)
        let top = NSWindow.windowNumber(at:tap,belowWindowWithWindowNumber:0)
        try assertOK(top == host.targeting?.panel.windowNumber,"targeting strip receives inside clicks")
        host.disarm()
        try assertOK(NSWindow.windowNumber(at:tap,belowWindowWithWindowNumber:0) == underlying, "restore hit testing")
        report("PASS real WindowServer hit tests")
    }

    private func lensTests() throws {
        let lens = LensView(frame:NSRect(x:0,y:0,width:840,height:160))
        lens.host = host
        let panel = GlassPanel(frame:NSRect(x:80,y:160,width:840,height:160))
        panel.contentView = lens
        defer { panel.contentView = nil; panel.close() }
        let near = Raster(width:2400,height:54)
        lens.display(near,camera:LensProjection(width:near.width,points:840,center:World.center(8),zoom:3))
        host.toggleLensSpell(.rain)
        try assertOK(host.lensAim?.spell == .rain && host.targeting == nil &&
                     host.panel.ignoresMouseEvents, "lens does not enable global input")
        let n = host.world.nextID
        let down = try mouse(.leftMouseDown,panel:panel,tile:12,y:91)
        let up = try mouse(.leftMouseUp,panel:panel,tile:12,y:91)
        lens.mouseDown(with:down)
        lens.mouseUp(with:up)
        try assertOK(host.lensAim == nil && host.selection == 8 && host.world.tiles[8].rain > 0 &&
                     host.world.nextID > n, "magnified targeting must map to the actual plot")
        host.toggleLensSpell(.meteor)
        lens.mouseDown(with:down)
        lens.mouseDragged(with:try mouse(.leftMouseDragged,panel:panel,tile:13,y:91))
        lens.mouseUp(with:up)
        try assertOK(host.lensAim == nil && host.pendingImpact == nil && host.world.disaster == nil,"moved meteor in lens")
        let bounds = NSRect(x:0,y:0,width:900,height:150)
        let aim = Aim(.bolt,x:0.5,now:0)
        let first = NSPoint(x:550,y:75)
        aim.begin(first,x:550/900,option:true,time:0)
        for i in 0...48 {
            let angle = Double(i)*Double.pi/24
            let p = NSPoint(x:450+100*cos(angle),y:75+70*sin(angle))
            _ = aim.move(p,in:bounds,x:p.x/900,span:900)
        }
        let circle = aim.resolve(at:0.9)
        try assertOK(circle?.spell == .rain && circle?.range == 9...14,"a circle waters its full width")
        let held = Aim(.meteor,x:0.5,now:4)
        held.begin(first,x:550/900,option:true,time:4)
        try assertOK(held.resolve(at:5.499)?.fatal == false && held.resolve(at:5.5)?.fatal == true &&
                     held.resolve(at:20) == nil && !held.gesture,"hold threshold, deadline and explicit selection")
        let herd = StreetLayout(host.world,width:near.width)
        lens.street = herd
        for animal in [PastureAnimal.dog, .sheep(0)] {
            guard let x = herd.position(of:animal) else { throw SaveFailure.invalid }
            lens.display(near,camera:LensProjection(width:near.width,points:840,center:Double(x)/Double(near.width),zoom:3))
            lens.tap(NSPoint(x:lens.bounds.midX,y:30))
            try assertOK(host.selectedAnimal == animal && host.selectedResident == nil,
                         "clicking a visible animal follows it")
        }
        // The bird moves off the pointer between press and release. A slow
        // click still follows the original bird, while dragging releases it.
        host.frameTile(8)
        let pointX = Int(((lens.offset + World.center(12)*lens.visible)*Double(near.width)).rounded())
        lens.birds = [BirdFlight(kind:.swallow,x:pointX,y:30,stroke:0,east:true)]
        lens.mouseDown(with:down)
        lens.birds = [BirdFlight(kind:.swallow,x:pointX+29,y:30,stroke:5,east:true)]
        lens.mouseUp(with:up)
        try assertOK(host.selectedBird == 0,"select the moving subject under mouse-down")
        lens.mouseDown(with:down)
        lens.mouseDragged(with:try mouse(.leftMouseDragged,panel:panel,tile:17,y:91))
        lens.mouseUp(with:up)
        try assertOK(host.subject == nil,"manual navigation releases the animal camera")
        report("PASS close-up pointing, animals, moving birds, shared tile mapping, gesture extent, hold and drag cancellation")
    }

    /// This runs the same commands as the player. Two editions of the bell
    /// have opposite endings, so selecting the wrong epoch is observable.
    func archiveFixture() throws -> World {
        var living = World(seed:1206)
        living.perform(Cast(.rain,tile:2))
        living.perform(Cast(.wind,tile:3))
        for _ in 0..<3 { living.perform(Cast(.bolt,tile:14)) }
        try assertOK(living.localLegend == 9 && !living.alternateLegend,"lightning cannot answer the song")
        var echo = ValleySong()
        echo.tap(at:ValleySong.fourth(1))
        try assertOK(living.answer(echo) && living.alternateLegend,"earn the watchman's heirloom")
        while living.day < 435 && !living.hasLaunched { living.step() }
        try assertOK(living.hasLaunched && living.firstSignalWind == true,"first civilization lost the wind")
        living.perform(Cast(.meteor,tile:12,held:1.5))
        for _ in 0..<600 { living.step() }
        living.perform(Cast(.rain,tile:8))
        while living.day < 310 && living.era < .electric { living.step() }
        try assertOK(living.epoch == 2 && living.era == .electric && !living.alternateBell && living.isConsistent,
                     "two different editions in a valid world")
        return living
    }

    private func checkpointTests() throws {
        guard host.options.has("data") else { return }
        let root = host.store.folder.appendingPathComponent("Write-" + UUID().uuidString)
        let fixture = Host(diagnosticsAt:root)
        let store = fixture.store
        let files = FileManager.default
        try files.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? files.removeItem(at:root) }
        let start = World(seed:7836)
        fixture.world = start
        fixture.prefs.pace = .normal
        fixture.prefs.band = 28
        try assertOK(fixture.persist(sync:true,slot:.beforeImpact),"write disaster checkpoint")
        fixture.world.perform(Cast(.meteor,tile:15,held:1.5))
        for _ in 1..<Disaster.recovery { fixture.world.step() }
        let before = fixture.world
        try assertOK(before.disaster?.age == Disaster.recovery-1 && fixture.persist(sync:true),"last step before rebirth")
        let original = try Data(contentsOf:store.url(.current))

        // Force a real I/O error while rotating the backup. No test toggles
        // permissions or modifies any file belonging to the player's library.
        try files.createDirectory(at:store.url(.backup),withIntermediateDirectories:false)
        try assertOK(!fixture.rollback() && fixture.world == before &&
                     fixture.lastToast.hasPrefix("未恢复"),"failed rollback leaked into live view")
        try assertOK(fixture.advanceCivilization(0.2) == 0 && fixture.world == before &&
                     fixture.driver.pending == 0 && !fixture.saveProblem.isEmpty,"failed rebirth advanced live view")
        try assertOK(fixture.advanceCivilization(0.2) == 0 && fixture.world == before,"failed commit retried every frame")
        var absence = fixture.archive()
        absence.preferences.offline = true
        let later = absence.savedAt.addingTimeInterval(100)
        try assertOK(fixture.settleAbsence(&absence,at:later) == 0 && absence.world == before,"uncommitted offline day")
        let untouched = try Data(contentsOf:store.url(.current))
        try assertOK(untouched == original,"failed transaction modified current")
        try files.moveItem(at:store.url(.backup),to:root.appendingPathComponent("simulated-unavailable-slot"))
        fixture.retryRebirthAt = 0
        var next = before
        next.step()
        try assertOK(fixture.advanceCivilization(0.2) == 1 && fixture.world == next &&
                     next.epoch == 2 && fixture.saveProblem.isEmpty,"deterministic rebirth on retry")
        let committed = try store.read(.current)
        try assertOK(committed.world == next,"epoch shown before save")
        fixture.prefs.band = 36
        try assertOK(fixture.rollback() && fixture.world == start && fixture.prefs.band == 36,"rollback kept old UI preferences")
        let restored = try store.read(.current), backup = try store.read(.backup)
        try assertOK(restored.world == start && backup == committed &&
                     restored.preferences == fixture.prefs && restored.savedAt >= committed.savedAt,"atomic recovery")
        let elapsed = fixture.settleAbsence(&absence,at:later)
        let resumed = try store.read(.current)
        try assertOK(elapsed == 500 && resumed == absence && absence.world.epoch == 2,"offline save on retry")
        try assertOK(fixture.settleAbsence(&absence,at:later) == 0 && resumed == absence,"offline grant repeated")
        report("PASS interrupted disk write, atomic rollback, epoch barrier, offline retry and single settlement")
        // The fast drag and the idle desktop use this same transaction. Force
        // both I/O failure points, then prove a retry agrees with one pure step.
        var threatened = World.showcase(.orbital,seed:1206,homeland:.setouchi)
        for _ in 0..<(10*World.ticksPerDay) {
            if threatened.expectsCrisis { break }
            threatened.step(crises:.frequent)
        }
        try assertOK(threatened.expectsCrisis,"seed produced no natural warning")
        fixture.world = threatened
        fixture.prefs.crisisRate = .frequent
        fixture.momentary = .ninetySix
        fixture.driver = Driver()
        try assertOK(fixture.persist(sync:true),"cannot save a live warning")
        try files.createDirectory(at:store.url(.beforeCrisis),withIntermediateDirectories:false)
        try assertOK(fixture.advanceCivilization(0.2) == 0 && fixture.world == threatened &&
                     fixture.driver.pending == 0 && !fixture.saveProblem.isEmpty,"lost random disaster checkpoint")
        try files.removeItem(at:store.url(.beforeCrisis))
        try files.moveItem(at:store.url(.backup),to:root.appendingPathComponent("simulated-lost-backup"))
        try files.createDirectory(at:store.url(.backup),withIntermediateDirectories:false)
        fixture.retryRebirthAt = 0
        try assertOK(fixture.advanceCivilization(0.2) == 0 && fixture.world == threatened,
                     "uncommitted disaster became visible")
        let savedOmen = try store.read(.beforeCrisis)
        let stillHere = try store.read(.current)
        try assertOK(savedOmen.world == threatened && stillHere.world == threatened,"before state not preserved")
        try files.removeItem(at:store.url(.backup))
        fixture.retryRebirthAt = 0
        var outcome = threatened
        outcome.step(crises:.frequent)
        try assertOK(fixture.advanceCivilization(0.2) == 1 && fixture.world == outcome,
                     "retry failed to reproduce the catastrophe")
        let savedOutcome = try store.read(.current)
        let meteor = try store.read(.beforeImpact)
        try assertOK(savedOutcome.world == outcome && meteor.world == start,"checkpoint slots interfered")
        try assertOK(fixture.rollback(.beforeCrisis) && fixture.world.threat?.sheltered == true &&
                     fixture.world.homeland == .setouchi,"restore lost regional style or protection")
        fixture.momentary = nil
        try assertOK(fixture.advanceCivilization(0.2) == 1 && fixture.world.crisisTrace?.consequence == .saved,
                     "the restored disaster repeated on the next frame")
        report("PASS random calamity checkpoint and commit failures, retry, restore and independent meteor slot")
    }

    private func duetTests() throws {
        let original = host.world
        let before = host.prefs
        defer {
            host.disarm()
            host.world = original
            host.choosePage(.watch)
            host.frameTile(original.economy.campTile)
            host.clearHistorySelection()
            host.persist(sync:true)
        }
        host.world = World.showcase(.electric,population:48)
        let live = host.world
        host.choosePage(.legends)
        host.showStory(9,era:.kingdom)
        let panel = GlassPanel(frame:NSRect(x:30,y:80,width:840,height:164))
        let lens = LensView(frame:panel.contentLayoutRect)
        lens.host = host
        panel.contentView = lens
        defer { panel.contentView = nil; panel.close() }
        let press = try mouse(.leftMouseDown,panel:panel,tile:16,y:80)
        let start = press.timestamp-ValleySong.fourth(0)
        host.startDuet(at:start)
        guard let song = host.duet else { throw DesktopFailure(detail:"could not start") }
        try assertOK(host.section == .watch && host.previewWorld == nil && host.selection == ValleySong.tile &&
                     host.lensAim == nil && host.targeting == nil && host.panel.ignoresMouseEvents,"song view or hit test")
        var scene = SceneInput()
        host.updateDuet(&scene,at:start+0.8)
        lens.mouseDown(with:press)
        try assertOK(song.song.answers == 1 && host.world == live,"mouse down at fourth beat")
        host.respond(at:start+3.6)
        host.respond(at:start+ValleySong.fourth(1))
        host.respond(at:start+ValleySong.fourth(2))
        try assertOK(song.song.answers == 5 && song.song.attempts == 7 && host.world == live,"repeat tap")
        host.updateDuet(&scene,at:start+8)
        host.updateDuet(&scene,at:start+12)
        guard let event = host.world.journal.last, event.song == 5 else { throw DesktopFailure(detail:"no response") }
        try assertOK(song.finished && host.world.journal.count == live.journal.count+1 && host.prefs == before,
                     "encore doubled a memory or changed settings")
        host.reveal(event)
        try assertOK(host.duet == nil && host.section == .journal && host.currentEntry == event &&
                     host.memoryFrame(at:2.58,still:true)?.1.music != nil && host.memoryFrame(at:4.97,still:true)?.1.beat == 0,
                     "wrong responses replayed")
        let current = host.world
        host.startDuet(at:start)
        host.respond(at:press.timestamp)
        host.disarm()
        host.updateDuet(&scene,at:start+8)
        try assertOK(host.duet == nil && host.world == current,"cancelled game credited")
        report("PASS three-bar reply, lens hit, first tap only, matching memory and cancellation")
    }

    private func handbookTests() throws {
        let original = host.world, prefs = host.prefs
        defer {
            host.world = original
            host.preferencesPage = 0
            host.clearHistorySelection()
            host.disarm()
            host.frameTile(original.economy.campTile)
            host.choosePage(.watch)
        }
        let modern = World.showcase(.electric,population:48)
        var ruin = modern
        ruin.perform(Cast(.meteor,tile:14,held:1.5))
        for scene in [original,modern,ruin] {
            host.world = scene
            for link in HandbookLink.allCases {
                host.readHandbook()
                try assertOK(host.lensAim == nil && !host.guiding && host.preferencesPage == 6 &&
                             host.section == .settings,"reading should suspend live navigation")
                host.handbookLink(link)
                let ok: Bool = switch link {
                case .tour: host.guiding && host.section == .watch
                case .flock: host.section == .watch && (scene.disaster != nil || host.selectedAnimal == .sheep(0))
                case .workshop: host.section == .workshop
                case .pasture,.riverside: host.lensAim?.spell == .rain && host.selection == (link == .pasture ? 2 : 8)
                case .market: host.section == .watch && host.selection == (scene.marketSite ?? 8)
                case .customs: scene.disaster != nil ? host.lensAim == nil : host.lensAim?.spell == .wind
                case .family: host.section == .journal && (scene.disaster != nil || host.album != nil)
                case .bell: host.section == .legends && host.legendID == 0
                case .relic: host.cabinetItem != nil && host.section == .legends
                case .search,.radioHistory: host.section == .journal && host.screening == nil
                case .plays: host.screening?.story.act == .rain && host.section == .journal
                case .encounter: host.section == .legends && host.readingMeeting?.key == .ferry
                case .duet: host.section == .watch && (scene.disaster != nil) == (host.duet == nil)
                case .region: host.section == .settings && host.preferencesPage == 7
                case .gathering: host.section == .watch && host.selection == (scene.threat?.tile ?? scene.disaster?.origin ?? scene.homeland.gatheringPlace)
                case .screen,.clocks,.magic,.sound: host.section == .settings && (0...3).contains(host.preferencesPage)
                }
                try assertOK(ok && host.world == scene && host.prefs == prefs &&
                             host.targeting == nil && host.pendingImpact == nil &&
                             host.panel.ignoresMouseEvents && !host.audio.rhythm.engaged,"handbook destination \(link)")
            }
        }
        report("PASS \(HandbookLink.allCases.count*3) safe handbook links in a camp, modern town and ruins")
    }

    private func historyTests() throws {
        let live = host.world
        defer {
            host.world = live
            host.clearHistorySelection()
            host.choosePage(.watch)
        }
        let second = try archiveFixture()
        host.world = second
        host.choosePage(.watch)
        guard let site = second.marketSite else { throw SaveFailure.invalid }
        host.visitMarket((site+1)%24)
        try assertOK(host.lensAim == nil && host.world == second,"invitation on a different plot")
        host.visitMarket(site)
        try assertOK(host.selection == site && host.camera == World.center(site) && host.lensAim?.spell == .rain
                     && host.targeting == nil && host.world == second,"market invitation must not cast")
        host.disarm()
        try assertOK(host.world == second && host.lensAim == nil,"cancel market invitation")
        host.visitMarket(site)
        guard let invitation = host.lensAim else { throw SaveFailure.invalid }
        invitation.begin(NSPoint(x:414,y:73),x:World.center(site),option:false,time:host.now)
        host.finishInLens(invitation)
        try assertOK(host.world.economy.market?.tile == site && host.world.economy.market?.work == 0 &&
                     host.lensAim == nil && host.panel.ignoresMouseEvents,"only a deliberate click invites the trader")
        for _ in 0..<(2*World.ticksPerDay) { host.world.step(override:.clear) }
        let traded = host.world
        host.frameTile(15)
        host.visitMarket(site)
        try assertOK(traded.economy.market?.open == true && host.world == traded && host.lensAim == nil &&
                     host.selection == site,"revisit a working market without recasting")
        host.world = second
        for pair in Meeting.allCases {
            host.openMeetings(pair)
            let sample = host.memoryFrame(at:5.5)
            try assertOK(host.readingMeeting?.key == pair && sample?.1.meeting?.scene == pair &&
                         sample?.1.vignette == nil && host.world == second,"two stories must open in isolation")
            host.readTale(pair.stories.1)
            try assertOK(host.readingMeeting == nil && host.legendID == pair.stories.1,"visit a contributing tale")
        }
        host.world.perform(Cast(.rain,tile:World.fordTile))
        guard let encounter = host.world.encounter(.ferry) else { throw SaveFailure.invalid }
        let alive = host.world
        host.reveal(encounter)
        let day = host.memoryFrame(at:5.5)
        let aim = World.center(World.fordTile)
        let framing = LensProjection(width:host.layout.viewport.width,points:574,center:aim,zoom:3)
        let size = Viewport(artWidth:framing.width,sky:19)
        func image(_ snapshot: (World,SceneInput)?) throws -> Raster {
            guard let snapshot, host.previewCamera == aim else { throw SaveFailure.invalid }
            var art = Strip()
            return art.paintLens(snapshot.0,in:size,input:snapshot.1,camera:framing)
        }
        let fromJournal = try image(day)
        host.openMeetings(.ferry,from:encounter)
        let remembered = host.memoryFrame(at:5.5)
        let fromBook = try image(remembered)
        try assertOK(day?.1.meeting?.scene == .ferry && remembered?.0 == day?.0 &&
                     fromBook.pixels == fromJournal.pixels &&
                     host.readingMeeting?.entry == encounter && remembered?.1.weather == .rain &&
                     host.world == alive,"dated scene and illustrated meeting disagree")
        host.pauseMemory(at:25.5)
        try assertOK(host.memoryTime == 25.5 && host.memoryFrame()?.1.meeting?.age == 5.5,
                     "freeze the exact local time of a late loop")
        host.reel.seek(-1)
        try assertOK(host.memoryTime == 20,"bound dragging in the third loop")
        host.reel.advance(12)
        host.reel.seek(.nan)
        try assertOK(host.memoryTime == 20.5,"twelve frames advance half a second")
        host.reel.seek(80)
        try assertOK(host.memoryTime < 30 && host.memoryTime > 29.95,"seek to the last frame")
        host.resumeMemory()
        try assertOK(host.reel.cut == nil && host.memoryTime >= 29.95 && host.memoryTime < 30.4,
                     "continue at the held frame")
        host.pauseMemory(at:5.5)
        let shot = host.memoryPostcard()
        try assertOK(shot != nil && shot == host.memoryPostcard() && host.world == alive,
                     "a paused postcard is stable without touching the world")
        host.meetingDestination(.ferry)
        try assertOK(host.reel.cut == nil && host.lensAim == nil && host.selection == World.fordTile && host.world == alive &&
                     host.readingMeeting == nil,"return to the ford without another shower")
        host.world = second
        report("PASS four crossovers, firsthand records, source tales and return to the river")
        report("PASS market invitation, cancellation, confirmation and non-destructive return")
        guard let old = second.journal.first(where: { $0.story == 0 && $0.era == .electric }),
              let message = second.journal.last(where: { $0.kind == .signal }),
              let launch = second.journal.first(where: { $0.kind == .launch }) else { throw SaveFailure.invalid }
        host.reveal(old,hereOnly:true)
        try assertOK(host.journalTile == old.tile && host.currentEntry == old && host.previewWorld?.epoch == 1,
                     "a place can retain history across a change of inhabitants")
        host.comparing = true
        host.timeDivider.move(to:-100)
        try assertOK(host.timeDivider.fraction == 0.04,"divider left limit")
        host.timeDivider.move(to:1.2)
        host.timeDivider.move(to:.nan)
        try assertOK(host.timeDivider.fraction == 0.96,"divider right limit and invalid coordinates")
        host.timeDivider.move(to:0.644)
        guard let past = host.memoryFrame(at:2.3) else { throw SaveFailure.invalid }
        let matched = host.presentDayScene(host.input,matching:past.1)
        let pair = host.comparisonPostcard().flatMap { NSBitmapImageRep(data:$0) }
        try assertOK(matched.light.hour == past.1.light.hour && matched.highlight == nil &&
                     pair?.pixelsWide == 1600 && pair?.pixelsHigh == 940 && host.world == second,
                     "two periods on the same light clock, intact live simulation")
        host.readChapter(old)
        try assertOK(!host.comparing && host.comparisonPostcard() == nil,"leaving the timeline removes the comparison")
        try assertOK(host.showingBranch && host.selectedChapter == old && host.memoryFrame(at:1.5)?.0.epoch == 1,
                     "opening an older edition must not jump to the newest ending")
        host.storyEpoch = 2
        host.showStory(0,era:.electric)
        try assertOK(!host.showingBranch && host.selectedChapter?.epoch == 2 && host.previewWorld?.epoch == 2,
                     "the latest edition uses the other branch")
        host.reveal(message)
        try assertOK(host.journalTile == nil && message.cause == launch.id &&
                     host.previewWorld?.firstSignalWind == true && host.world == second,
                     "the received signal points back to the original launch without changing the present")
        guard let find = second.collection.last, let origin = second.chapter(of:find.id),
              let record = second.journal.first(where: { $0.id == find.event }) else {
            throw DesktopFailure(detail:"fixture has no heirloom with an origin and a discovery")
        }
        host.browseKeepsakes()
        try assertOK(host.cabinetItem == find.id && host.previewWorld == nil && host.memoryFrame() == nil,
                     "opening the cabinet clears the animated memory")
        let first = host.keepsakePostcard(find.id), card = host.keepsakePostcard(.copper)
        try assertOK(first != nil && card != nil && first != card && host.world == second,
                     "preview and collected postcards are separate and non-destructive")
        host.readOrigin(of:find.id)
        try assertOK(host.selectedChapter == origin && host.storyEpoch == 1 && host.cabinetItem == nil,
                     "the original tale opens at the correct epoch")
        host.browseKeepsakes(.copper)
        host.reveal(record)
        try assertOK(host.cabinetItem == nil && host.currentEntry == record &&
                     host.previewWorld?.relic == find.relic && host.world == second,
                     "the discovery can be recalled without changing the living world")
        host.readFamily(0)
        guard let album = host.album, album.pages.count > 1 else { throw SaveFailure.invalid }
        for index in album.pages.indices {
            host.showFamilyPhoto(index)
            let photo = album.pages[index]
            let reconstruction = host.memoryFrame(at:3.0)
            try assertOK(reconstruction?.0.people[0] == photo.person && reconstruction?.1.resident == 0 &&
                         reconstruction?.0.epoch == second.epoch && host.world == second,
                         "a resident's name and stage stay attached to the saved epoch")
        }
        host.visitFamily()
        try assertOK(host.section == .watch && host.album == nil && host.selectedResident == 0,
                     "return to the current apprentice")
        host.readFamily(0)
        host.world = live
        host.visitFamily()
        try assertOK(host.selectedResident == nil && host.album == nil,"do not follow an unrelated household in a new epoch")
        report("PASS local history, two story editions, first satellite message, cabinet, family album, postcard and isolated playback")
    }

    private func screeningTests() async throws {
        let live = host.world
        let original = try archiveFixture()
        defer {
            host.filmExport.clear()
            host.world = live
            host.clearHistorySelection()
            host.choosePage(.watch)
        }
        host.world = World(seed:1206)
        host.openScreening(.stars)
        try assertOK(host.currentEntry == nil && host.screening?.page == nil &&
                     host.memoryFrame()?.0 == host.world,"unwitnessed history must stay empty")
        host.world = original
        var total = 0
        for act in RiverAct.allCases {
            host.openScreening(act,epoch:act == .rain ? 1 : nil)
            guard let edition = host.screening,!edition.story.pages.isEmpty else { throw SaveFailure.invalid }
            host.showPart(0,play:true)
            for (i,page) in edition.story.pages.enumerated() {
                guard let current = host.memoryFrame(at:2.35,still:true) else { throw SaveFailure.invalid }
                var stage = Retelling(page.entry,in:original,width:host.layout.viewport.width)
                let shot = stage.frame(at:2.35,in:original,width:host.layout.viewport.width)
                try assertOK(current.0 == shot.0 && host.previewCamera == stage.center &&
                             host.currentEntry == page.entry && host.screening?.index == i,"the film changed its witness")
                host.pauseMemory(at:page.duration+1.4)
                host.tickScreening()
                try assertOK(host.screening?.index == i,"automatic cut while the reader held a still")
                host.resumeMemory()
                host.tickScreening()
                total += 1
            }
            try assertOK(host.screening?.rolling == false && host.reel.cut != nil &&
                         host.screening?.index == edition.story.pages.count-1 && host.world == original,"last frame did not hold")
            host.leaveScreening()
            try assertOK(host.screening == nil && host.currentEntry == edition.story.pages.last?.entry &&
                         host.reel.cut == nil && host.world == original,"opening a source should end the reel")
        }
        report("PASS \(total) scenes, three continuous programmes, holds, finish and return to source")
        guard host.options.has("film-check") && host.options.has("data") else { return }
        host.openScreening(.rain,epoch:1)
        guard let edition = host.screening else { throw SaveFailure.invalid }
        let directory = host.store.folder.appendingPathComponent("Film-" + UUID().uuidString)
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        let target = directory.appendingPathComponent("第一场雨.mp4")
        let guardfile = directory.appendingPathComponent("第二次仰望.mp4")
        let old = Data("earlier".utf8)
        try old.write(to:guardfile)
        host.filmExport.start(edition,to:target)
        guard let job = host.filmExport.task else { throw SaveFailure.invalid }
        host.filmExport.start(edition,to:guardfile)
        host.choosePage(.watch)
        host.world.step(override:.snow)
        let running = host.world
        await job.value
        let file = try Data(contentsOf:target)
        let standby = try Data(contentsOf:guardfile)
        try assertOK(host.world == running && file.count>12000 && host.filmExport.saved == target &&
                     host.filmExport.problem == nil && !host.filmExport.running && standby == old,"asynchronous writer lost its snapshot")
        host.filmExport.start(edition,to:guardfile)
        guard let retry = host.filmExport.task else { throw SaveFailure.invalid }
        host.filmExport.cancel()
        await retry.value
        let result = try Data(contentsOf:guardfile)
        try assertOK(result == old && host.filmExport.problem == nil && !host.filmExport.running &&
                     host.filmExport.saved == nil && host.world == running,"cancelling a film touched the destination")
        report("PASS native film job, one writer, independent game clock, cancellation and recovery")
    }

    /// Use an offscreen inspector and a disposable bay. Exercise the actual
    /// window delegate, writer and command guards without activating this app.
    private func radioTests() async throws {
        guard host.options.has("data") else { return }
        let root = host.store.folder.appendingPathComponent("Relay-"+UUID().uuidString)
        let fixture = Host(diagnosticsAt:root)
        let disk = fixture.store, files = FileManager.default
        try files.createDirectory(at:root,withIntermediateDirectories:true)
        fixture.diagnosticsOnly = true
        fixture.guideProbe = true
        fixture.prefs.hidden = true
        fixture.prefs.sound = false
        fixture.prefs.firstRun = false
        fixture.configureDesktop()
        defer {
            fixture.inspector?.close()
            fixture.panel?.close()
            fixture.writer.sync {}
            try? files.removeItem(at:root)
        }
        fixture.prefs.crisisRate = .usual
        fixture.prefs.pace = .normal
        fixture.world = World.showcase(.electric,seed:4930,homeland:.setouchi)
        fixture.menuNeedsUpdate(fixture.menu)
        try assertOK(!fixture.menu.items.contains { $0.title.contains("末日") || $0.title.contains("余灯") } &&
                     !fixture.sendRadio(.answer) && fixture.world.listening == nil,"standalone chapter exposed")
        fixture.open(.watch)
        let window = fixture.inspector
        fixture.world.perform(Cast(.rain,tile:World.stationTile))
        fixture.world.perform(Cast(.bolt,tile:World.stationTile))
        for _ in 0..<124 { fixture.world.step(crises:.usual) }
        let valley = fixture.world
        try assertOK(valley.expectsCrisis && valley.nightWarning && fixture.persist(sync:true),"missing grid warning")
        let backup = disk.url(.backup)
        if files.fileExists(atPath:backup.path) { try files.removeItem(at:backup) }
        try files.createDirectory(at:backup,withIntermediateDirectories:false)
        try assertOK(fixture.advanceCivilization(0.2) == 0 && fixture.world == valley && !fixture.saveProblem.isEmpty,
                     "write failure started a rescue")
        try files.removeItem(at:backup)
        fixture.retryRebirthAt = 0
        try assertOK(fixture.advanceCivilization(0.2) == 1,"failed to commit grid outage")
        fixture.nightBegan()
        let point = try disk.read(.beforeCrisis).world
        try assertOK(fixture.inspector === window && window != nil && point == valley &&
                     fixture.world.listening?.phase == .incoming && fixture.saveProblem.isEmpty,
                     "wrong window or checkpoint")
        fixture.beginCast(.rain)
        fixture.arm(.bolt)
        try assertOK(fixture.targeting == nil && fixture.panel.ignoresMouseEvents,"rescue caught a spell")
        try assertOK(fixture.sendRadio(.answer) && fixture.sendRadio(.depart(.garden)),"first route")
        fixture.inspector?.close()
        fixture.radioTick(0.4,at:fixture.now)
        try assertOK(fixture.inspector == nil && fixture.world.listening?.age == 2 &&
                     fixture.world.tick == valley.tick+3 && fixture.relayScreen.picture == nil,
                     "closing the lens kept a canvas or stopped the party")
        fixture.open(.watch)
        fixture.menuNeedsUpdate(fixture.menu)
        try assertOK(fixture.menu.items.contains { $0.title == "观察苇湾…" } &&
                     !fixture.menu.items.contains { $0.title == "返回河湾" || $0.title == "施法" },"wrong menu")
        let start = fixture.world
        try files.removeItem(at:backup)
        try files.createDirectory(at:backup,withIntermediateDirectories:false)
        try assertOK(!fixture.sendRadio(.pause) && fixture.world == start && !fixture.saveProblem.isEmpty,
                     "failed save committed an order")
        try files.removeItem(at:backup)
        try assertOK(fixture.persist(sync:true),"could not checkpoint")
        fixture.choosePage(.journal)
        let parked = try disk.read(.current)
        try assertOK(fixture.world == start && fixture.section == .journal && parked.world == start,
                     "opening the journal abandoned the rescue")
        fixture.choosePage(.watch)
        fixture.refreshRadio()
        try assertOK(fixture.world == start && fixture.relayScreen.picture != nil,"wrong street on return")
        fixture.relayScreen.focus = Refuge.tram.position
        try assertOK(fixture.enterBay(.fresh(name:"新河岸",seed:708)) &&
                     fixture.world.listening == nil && fixture.world.seed == 708 && fixture.world.tick == 0 &&
                     fixture.relayScreen.picture == nil && fixture.relayScreen.focus == nil,"relay leaked to another bay")
        try assertOK(fixture.enterBay(.resume(0)) && fixture.world == start &&
                     fixture.relayScreen.time == Double(start.listening?.elapsed ?? 0)/5 &&
                     fixture.store.exists(.beforeCrisis),"lost the active search or its checkpoint")
        fixture.refreshRadio()
        try assertOK(fixture.relayScreen.picture != nil,"no frame after restoring the active bay")
        report("PASS switch bays with rescue in progress, restore same crew and checkpoint")
        for _ in 0..<1_990 where fixture.world.listening?.phase != .decision { fixture.world.stepRadio() }
        guard fixture.sendRadio(.finish(.lights)), let record = fixture.world.listening else { throw SaveFailure.invalid }
        try assertOK(record.rescued == [.garden,.tram,.relay] && record.heard.isEmpty,"unexpected alternate route")
        if host.options.has("film-check") {
            let destination = root.appendingPathComponent("LastLight.mp4")
            fixture.filmExport.start(record,to:destination,district:fixture.world)
            guard let task = fixture.filmExport.task else { throw SaveFailure.invalid }
            try assertOK(fixture.sendRadio(.rebuild),"begin recovery while encoding")
            for _ in 0..<LastLight.restoreTicks { fixture.world.stepRadio() }
            try assertOK(fixture.world.listening == nil && fixture.world.nightMemory?.ending == .lights,"failed to restore power")
            let active = fixture.world
            await task.value
            let bytes = try Data(contentsOf:destination)
            try assertOK(bytes.count > 12_000 && fixture.filmExport.saved == destination && active == fixture.world,
                         "lost the first ending during export")
            report("PASS native rescue film, 38s, alternate path, game changed during export")
        }
        report("PASS station, write failures, closed lens, menu, single clock and recovery")
    }

    func desktopSuite() async throws {
        let before = NSScreen.screens.map(\.visibleFrame)
        let oldFront = NSWorkspace.shared.frontmostApplication?.processIdentifier
        host.prefs.pause = true
        try assertOK(!host.panel.isKeyWindow && !host.panel.canBecomeKey && !host.panel.canBecomeMain,
                     "desktop must never become key or main")
        try assertOK(host.panel.ignoresMouseEvents && !host.panel.isOpaque && !host.panel.hasShadow,"transparent noninteractive ground")
        try await sensorTests()
        try frameTests()
        try dockTests()
        try await metalTests()
        try lensTests()
        try handbookTests()
        try duetTests()
        try checkpointTests()
        try historyTests()
        try await screeningTests()
        try await radioTests()
        try hitTests()
        host.prefs.desktopOnly = true
        let original = host.sample
        host.sample.obscured = true
        host.sample.fullyCovered = false
        host.updateGroundOrder()
        try assertOK(host.panel.level.rawValue < NSWindow.Level.normal.rawValue && host.presenting &&
                     host.panel.ignoresMouseEvents, "a partial cover should leave the rest visible")
        host.sample.fullyCovered = true
        host.updateGroundOrder()
        try assertOK(!host.presenting && !host.panel.isVisible,"the entire strip can sleep behind a window")
        host.sample = original
        host.prefs.hidden = true
        host.beginCast(.rain)
        try assertOK(host.targeting != nil && host.presenting && host.panel.level == .floating,"explicit casting temporarily shows the band")
        host.disarm()
        try assertOK(host.prefs.desktopOnly && host.prefs.hidden && !host.presenting && host.panel.level.rawValue < 0,"casting preserves display preferences")
        host.choosePage(.watch)
        host.toggleLensSpell(.grow)
        host.lastDisplayCheck = 0
        host.clockTick()
        try assertOK(host.lensAim?.spell == .grow && !host.panel.isVisible,"a hidden desktop leaves lens play available")
        host.disarm()
        host.prefs.hidden = false
        host.prefs.desktopOnly = false
        try assertOK(host.panel.level == .floating && host.panel.ignoresMouseEvents,"return to companion mode")
        report("PASS partial window cover, automatic occlusion and temporary foreground casting")
        let negative = DisplayLayout(screen:NSRect(x:-1728,y:-300,width:1728,height:1117),
                                     visible:NSRect(x:-1688,y:-300,width:1688,height:1090),
                                     scale:2,id:800,settings:host.prefs)
        try assertOK(negative.baseline.minY == -298 && negative.baseline.minX == -1688, "side Dock on a negative display")
        var edge = host.prefs
        edge.baseline = 240
        edge.band = 36
        for scale in [1.0,2.0] {
            for height in [345.0,600,900,1200] {
                let small = DisplayLayout(screen:NSRect(x:-400,y:440,width:400,height:height),
                                          visible:NSRect(x:-400,y:440,width:400,height:height-26),
                                          scale:scale,id:801,settings:edge)
                try assertOK(small.usable.contains(small.world),"terrain crossed a display edge")
                for shift in [-300.0,0,350] {
                    let pad = small.pad(width:512,height:86,shift:shift)
                    try assertOK(small.usable.contains(pad) && !small.world.intersects(pad),"trial outside available work area")
                }
            }
        }
        let position = host.layout.baseline.minY
        for height in [20,28,36] {
            host.prefs.band = height
            try assertOK(host.layout.baseline.minY == position && host.panel.frame.height == Double(height)+14,"ground baseline drift")
            host.arm(.rain)
            guard let session = host.targeting else { throw DesktopFailure(detail:"could not arm") }
            try assertOK(session.panel.frame == host.layout.baseline && !session.panel.ignoresMouseEvents &&
                         !session.panel.canBecomeKey && host.panel.ignoresMouseEvents,"input area")
            let previous = host.world.tiles[2].rain
            session.panel.sendEvent(try mouse(.leftMouseDown,panel:session.panel,tile:1))
            session.panel.sendEvent(try mouse(.leftMouseDragged,panel:session.panel,tile:4))
            session.panel.sendEvent(try mouse(.leftMouseUp,panel:session.panel,tile:4))
            try assertOK(host.targeting == nil && !session.panel.isVisible && host.world.tiles[2].rain >= max(1,previous),"rain drag and cancellation")
            host.arm(.bolt)
            host.targeting?.check(now:host.now+16,pointer:.zero)
            try assertOK(host.targeting == nil, "timeout")
            host.arm(.bolt)
            host.desktopEvent(Notification(name:NSWorkspace.didActivateApplicationNotification))
            try assertOK(host.targeting == nil,"application switched")
            host.arm(.meteor)
            guard let last = host.targeting else { throw SaveFailure.invalid }
            last.panel.sendEvent(try mouse(.leftMouseDown,panel:last.panel,tile:9))
            last.check(now:host.now,pointer:NSPoint(x:host.layout.world.midX,y:host.layout.world.maxY+100))
            try assertOK(host.targeting == nil && host.pendingImpact == nil && host.world.disaster == nil,"mouse exit")
            host.arm(.bolt)
            host.shortcut.escape?()
            try assertOK(host.targeting == nil && host.panel.ignoresMouseEvents,"cancel hotkey")
            host.arm(.bolt)
            if let panel = host.targeting?.panel { panel.sendEvent(try mouse(.rightMouseDown,panel:panel,tile:4)) }
            try assertOK(host.targeting == nil, "right click cancels")
            if !host.reduced {
                _ = host.play(.lightning(12),manual:true)
                guard let first = host.currentFlight else { throw DesktopFailure(detail:"no lightning") }
                try assertOK(first.panel.ignoresMouseEvents && !first.panel.canBecomeKey &&
                             first.panel.frame.minY == position && host.layout.effectBounds.contains(first.panel.frame),
                             "FX bounds and baseline")
                _ = host.play(.lightning(17),manual:true)
                try assertOK(first.panel.isVisible == false && host.currentFlight?.action == .lightning(17),"replace lightning")
                host.clearFlight(settle:true)
            }
            try assertOK(host.currentFlight == nil, "orphaned effect")
        }
        try assertOK(NSScreen.screens.map(\.visibleFrame) == before,"visible area changed")
        report("PASS strip bounds, negative coordinates, 3 heights, drags, right click, Esc callback, focus, timeout and mouse-exit cancellation")
        host.prefs.band = 20
        host.useFixture(.orbital)
        for _ in 0..<28000 { host.world.step() }
        try assertOK(host.world.hasLaunched,"test launch")
        if !host.reduced {
            _ = host.play(.launch,manual:true)
            guard let flight = host.currentFlight else { throw SaveFailure.invalid }
            flight.update(at:host.now+2.0)
            try assertOK(flight.panel.ignoresMouseEvents && !flight.panel.isKeyWindow,"launch passes input")
            host.desktopEvent(Notification(name:NSWorkspace.activeSpaceDidChangeNotification))
            try assertOK(!flight.panel.isVisible && host.currentFlight == nil && host.savedLaunch,"remember launch after Space change")
        }
        let live = host.world
        guard let launched = live.journal.last(where:{ $0.kind == .launch }) else { throw SaveFailure.invalid }
        host.choosePage(.journal)
        host.showEntry(launched)
        var movie = Strip()
        let camera = Viewport(artWidth:1600,sky:19)
        var frames = Set<[Ink]>()
        for t in [0.0,0.9,1.7,2.6,3.7,4.8,5.7] {
            guard let frame = host.memoryFrame(at:t) else { throw SaveFailure.invalid }
            let art = movie.paint(frame.0,in:camera,input:frame.1)
            frames.insert(art.pixels)
        }
        try assertOK(host.world == live && host.currentFlight == nil && (host.reduced || frames.count == 7),
                     "launch playback must not create another trip or a desktop surface")
        host.choosePage(.watch)
        host.cast(Cast(.meteor,tile:12,held:1.49))
        host.clearFlight(settle:true)
        try assertOK(host.world.tiles[12].crater > 0 && host.world.disaster == nil,"early release")
        let prior = host.world
        host.cast(Cast(.meteor,tile:12,held:1.5))
        guard let saved = try? host.store.read(.beforeImpact) else { throw DesktopFailure(detail:"missing snapshot") }
        try assertOK(saved.world == prior,"snapshot taken before destruction")
        host.desktopEvent(Notification(name:NSWorkspace.screensDidSleepNotification))
        try assertOK(host.world.disaster != nil && host.currentFlight == nil && host.timer == nil && !host.panel.isVisible,"sleep cleanup")
        let version = host.world.nextID
        host.desktopEvent(Notification(name:NSWorkspace.screensDidWakeNotification))
        try assertOK(host.timer != nil && host.world.nextID == version,"wake without double impact")
        let actual = host.world
        let locked = Notification.Name("com.apple.screenIsLocked")
        let unlocked = Notification.Name("com.apple.screenIsUnlocked")
        for pair in [[NSWorkspace.sessionDidBecomeActiveNotification,unlocked],
                     [unlocked,NSWorkspace.sessionDidBecomeActiveNotification]] {
            for event in [locked,NSWorkspace.sessionDidResignActiveNotification,
                          NSWorkspace.screensDidSleepNotification,NSWorkspace.willSleepNotification,
                          NSWorkspace.didWakeNotification,NSWorkspace.screensDidWakeNotification,pair[0]] {
                host.desktopEvent(Notification(name:event))
                try assertOK(host.inactive && host.timer == nil && !host.panel.isVisible &&
                             host.targeting == nil && host.world == actual,"premature wake after \(event.rawValue)")
            }
            host.desktopEvent(Notification(name:pair[1]))
            let running = host.timer
            host.desktopEvent(Notification(name:pair[1]))
            try assertOK(!host.inactive && running != nil && host.timer === running && host.world == actual,
                         "duplicate wake restarted the clock")
        }
        report("PASS overlapping lock, session switch and display sleep in both wake orders")
        guard let last = actual.journal.last(where:{ $0.kind == .extinction }) else { throw SaveFailure.invalid }
        host.choosePage(.journal)
        host.showEntry(last)
        let beforeImpact = host.memoryFrame(at:0.95), afterImpact = host.memoryFrame(at:2.35)
        try assertOK((host.reduced || beforeImpact?.0.people.count == prior.people.count) &&
                     afterImpact?.0.disaster != nil && host.world == actual && host.pendingImpact == nil,
                     "recorded impact is isolated from the live disaster")
        host.pauseMemory(at:2.5)
        let one = host.memoryFrame()
        host.reel.seek(12.5)
        let future = host.memoryFrame()
        host.reel.seek(2.5)
        let two = host.memoryFrame()
        try assertOK(one != nil && one?.0 == two?.0 && (host.reduced || future?.0 != one?.0) &&
                     host.world == actual && host.pendingImpact == nil,"reverse an impact in the private reel")
        host.choosePage(.watch)
        report("PASS paused reels, frame stepping, reverse playback and stable postcards")
        report("PASS in-lens launch and pre/post-impact history, no second settlement")
        host.rollback()
        try assertOK(host.world == prior,"rollback to exact pre-impact state")
        report("PASS launch priority, interrupted impact, pre-impact restore and simulated display sleep/wake")
        if host.options.has("data") && !host.options.has("stress") && !FileManager.default.fileExists(atPath:host.library.manifest.path) {
            let initial = host.world
            host.selectedResident = 3
            host.followTrain = true
            try assertOK(host.enterBay(.fork(name:"另一场雨")) && host.world == initial &&
                         !host.store.exists(.beforeImpact) && !host.followTrain && host.selectedResident == nil,
                         "fork drops temporary selection and parent rollback")
            host.cast(Cast(.rain,tile:3))
            let branched = host.world
            try assertOK(host.enterBay(.fresh(name:"新河湾",seed:55)) && host.world == World(seed:55) &&
                         host.bays.active == 2 && host.spellEchoes.isEmpty,"fresh world drops active effects")
            try assertOK(host.enterBay(.resume(1)) && host.world == branched,"return to changed branch")
            try assertOK(host.enterBay(.resume(0)) && host.world == initial && host.store.exists(.beforeImpact),
                         "unchanged original and independent rollback")
            report("PASS switching worlds, independent backups and reset of transient UI")
        }
        if !host.reduced { try await stress() }
        try assertOK(!host.panel.isKeyWindow && !host.panel.isMainWindow && host.panel.ignoresMouseEvents,
                     "no focus stolen after casting")
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        report("FOCUS front unchanged=\(oldFront == front) app active=\(NSApp.isActive) ground key=\(host.panel.isKeyWindow)")
    }

    private func stress() async throws {
        let count = 100
        var rss: [Double] = []
        let long = host.options.has("stress")
        // A repeated test must never flash the user's display a hundred times.
        host.suppressTestEffects = true
        defer { host.suppressTestEffects = false }
        let before = host.world.nextID
        for i in 0..<count {
            let x = (i*7+3)%24
            let action = Spectacle.lightning(x)
            if long {
                host.cast(Cast(.bolt,tile:x))
            } else {
                _ = host.play(action,manual:true)
            }
            guard host.currentFlight?.action == action else { throw DesktopFailure(detail:"FX \(i) could not start") }
            let released = { [weak flight = host.currentFlight] in flight == nil }
            if long {
                try await Task.sleep(for:.milliseconds(945))
            } else {
                host.currentFlight?.update(at:host.now+0.12)
                try await Task.sleep(for:.milliseconds(36))
                host.clearFlight(settle:true)
            }
            try assertOK(released() && host.currentFlight == nil, "leak for effect \(i)")
            if i%20 == 19 { rss.append(RuntimeStats.memoryMB()) }
        }
        if long {
            let file = try host.writer.sync { try host.store.read(.current) }
            try assertOK(host.world.nextID >= before+count && host.world == file.world,"100 casts stored successfully")
            report("PASS \(count) actual lightning commands, memory ring and serialized disk writes")
        }
        let remaining = NSApp.windows.filter { $0 is GlassPanel && $0.isVisible }
        try assertOK(remaining.count <= 1, "orphaned panels \(remaining.count)")
        report("PASS \(count) effects, visible panels=\(remaining.count), RSS each 20 casts (MiB) \(rss.map { Int($0) })")
        if let end = rss.last, let first = rss.first { try assertOK(end - first < 12, "memory growth across effects") }
    }
}
