import AppKit
import PixelArt
import WorldCore

@MainActor
extension Host {
    func registerNotifications() {
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification,
                     NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification,
                     NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didActivateApplicationNotification] {
            workspace.addObserver(self,selector:#selector(desktopEvent(_:)),name:name,object:nil)
        }
        for name in [NSApplication.didChangeScreenParametersNotification,NSApplication.didResignActiveNotification] {
            NotificationCenter.default.addObserver(self,selector:#selector(desktopEvent(_:)),name:name,object:nil)
        }
        for name in ["com.apple.screenIsLocked", "com.apple.screenIsUnlocked"] {
            DistributedNotificationCenter.default().addObserver(self,selector:#selector(desktopEvent(_:)),
                                                               name:Notification.Name(name),object:nil)
        }
    }

    @objc func desktopEvent(_ notification: Notification) {
        // The isolated longevity fixture is invisible and has no user input.
        // Continue its timed data run through display notifications only.
        if diagnosticsOnly && notification.name != NSWorkspace.willSleepNotification &&
           notification.name != NSWorkspace.didWakeNotification &&
           notification.name != NSApplication.didChangeScreenParametersNotification { return }
        let wasInactive = inactive
        switch notification.name {
        case NSWorkspace.willSleepNotification: asleep = true
        case NSWorkspace.didWakeNotification: asleep = false
        case NSWorkspace.screensDidSleepNotification: displaySleeping = true
        case NSWorkspace.screensDidWakeNotification: displaySleeping = false
        // Login sessions and screen locks can overlap. Keep these distinct:
        // a foreground session can still be waiting at its lock screen.
        case NSWorkspace.sessionDidResignActiveNotification: sessionAway = true
        case NSWorkspace.sessionDidBecomeActiveNotification: sessionAway = false
        case Notification.Name("com.apple.screenIsLocked"): locked = true
        case Notification.Name("com.apple.screenIsUnlocked"): locked = false
        case NSWorkspace.activeSpaceDidChangeNotification, NSApplication.didChangeScreenParametersNotification:
            disarm()
            clearFlight(settle:true)
            configureDesktop()
            lastDisplayCheck = 0
            return
        case NSWorkspace.didActivateApplicationNotification, NSApplication.didResignActiveNotification:
            if targeting != nil || lensAim != nil || momentary != nil || duet != nil { disarm() }
            lastDisplayCheck = 0
            return
        default: return
        }
        guard wasInactive != inactive else { return }
        if inactive {
            updates.suspend()
            disarm()
            clearFlight(settle:true)
            panel.orderOut(nil)
            timer?.invalidate()
            timer = nil
            frameRate = 0
            suspendedAt = max(savedThrough,Date())
            environment?.stop()
            streetMusic = StreetMusic()
            input.music = nil
            audio.stop()
            persist(sync:true)
        } else {
            let timestamp = Date()
            var settled = false
            if let since = suspendedAt, prefs.offline && !prefs.pause {
                var file = archive()
                file.savedAt = max(since,savedThrough)
                let count = settleAbsence(&file,at:timestamp)
                if count > 0 {
                    settled = true
                    if file.world.epoch != world.epoch {
                        subject = nil
                        followTrain = false
                        frameTile(file.world.economy.campTile)
                    }
                    world = file.world
                    timetable = file.timetable
                    renewal = nil
                    retryRebirthAt = 0
                    resetCues()
                    presentation = PresentationPositions()
                    lastToast = "离开期间，河湾走过了 \(count/World.ticksPerDay) 日。"
                }
            }
            savedThrough = max(timestamp,savedThrough)
            suspendedAt = nil
            if !settled && saveProblem.isEmpty { persist() }
            lastFrame = now
            lastDisplayCheck = 0
            refreshEnvironment()
            updates.schedule(for:self)
            configureDesktop()
            if world.listening == nil && prefs.firstRun { showTrial() }
            clockTick()
        }
    }

    func rate(_ fps: Int) {
        guard frameRate != fps || timer == nil else { return }
        timer?.invalidate()
        frameRate = fps
        let t = Timer(timeInterval:1.0/Double(fps),target:self,selector:#selector(clockTick),userInfo:nil,repeats:true)
        t.tolerance = fps < 20 ? 0.008 : 0.002
        RunLoop.main.add(t,forMode:.common)
        timer = t
    }

    var weatherOverride: Weather? {
        switch prefs.weatherMode {
        case .simulation: nil
        case .fixed: prefs.forcedWeather
        case .city: sensorWeather
        }
    }

    @objc func clockTick() {
        guard !quitting && !inactive else { return }
        let time = now
        let delta = max(0,min(time-lastFrame,0.5))
        lastFrame = time
        if time-lastDisplayCheck >= 1.2 {
            lastDisplayCheck = time
            configureDesktop()
            let previous = sample
            sample = diagnosticsOnly ? WindowSample() : WindowSample.read(layout,roofs:prefs.senseWindows)
            if !presenting {
                if panel.isVisible { panel.orderOut(nil) }
                if currentFlight?.action == .launch { savedLaunch = true }
                // A hidden strip can still be played entirely inside the lens.
                if sample.fullScreen || targeting != nil || trialEnds > 0 { disarm() }
                clearFlight(settle:true)
            } else {
                if !panel.isVisible { panel.orderFrontRegardless() }
                if prefs.firstRun && world.listening == nil && !options.has("probe") && test == nil { showTrial() }
            }
            input.wind = prefs.senseWindows ? sample.gust(after:previous) : 0
            let state = ProcessInfo.processInfo
            slowMode = (prefs.energyAware && state.isLowPowerModeEnabled) || state.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue
            environment?.refreshIfNeeded()
            sensorWeather = environment?.latest?.weather
            sensorSolar = environment?.latest?.solarHour(at: Date())
        }
        if time-lastLoadCheck >= 3 && prefs.senseLoad { load.sample(); lastLoadCheck = time }
        if time-lastSave >= 60 { persist() }
        if trialEnds > 0 && time >= trialEnds { dismissHelp() }

        let isShowing = presenting
        if duet != nil && test == nil && (!panelVisible || inspector?.isKeyWindow != true) { endDuet() }
        let interactive = duet?.finished == false || targeting != nil || currentFlight != nil || lensAim != nil
        let movingLens = panelVisible && (section == .watch || section == .lab ||
                                           section == .journal || (section == .legends && cabinetItem == nil))
        let fps: Int
        if interactive { fps = slowMode ? 20 : 30 }
        else if movingLens && (reel.cut == nil || comparing) { fps = slowMode || reduced ? 12 : 24 }
        else if !isShowing { fps = panelVisible ? 4 : 2 }
        else { fps = slowMode || prefs.quiet || reduced ? 6 : 15 }
        rate(fps)
        if pendingImpact != nil && time >= impactAt { applyImpact() }
        if let flight = currentFlight {
            if time-flight.began >= flight.action.duration { clearFlight(settle:true,completed:true) }
            else { flight.update(at:time) }
        }
        if momentary != nil && (!panelVisible || section != .watch || !NSApp.isActive ||
                                 NSEvent.pressedMouseButtons & 1 == 0) { momentary = nil }
        if world.listening != nil {
            radioTick(delta,at:time)
            return
        }
        if momentary.map({ $0 != .hold }) ?? !prefs.pause {
            let before = world.nextID
            let era = world.era
            let wasLaunched = world.hasLaunched
            let epoch = world.epoch
            let late = timetable.trainSeconds
            let weather = world.weather
            let oldTrace = world.crisisTrace?.tick
            let warning = world.threat
            let steps = advanceCivilization(delta)
            if steps > 0 {
                if world.threat != warning { updateStatusIcon(); objectWillChange.send() }
                if let trace = world.crisisTrace, trace.tick != oldTrace {
                    lastToast = trace.kind.rawValue+" · "+trace.consequence.rawValue
                    if trace.consequence != .saved {
                        disarm()
                        clearFlight(settle:false)
                        resetCues()
                        followTrain = false
                        if world.disaster != nil { subject = nil; renewal = nil }
                    }
                    crisisBegan = (trace.tick,timetable.seconds)
                    if options.longRun && options.has("storms") {
                        reportCalamity(trace)
                    }
                    objectWillChange.send()
                }
                if world.listening != nil {
                    if world.era != era { timetable.trainSeconds = 0 }
                    nightBegan()
                    radioTick(0,at:time)
                    return
                }
                if world.era != era || epoch != world.epoch {
                    renewal = reduced ? nil : driver.outgoing.map { Renewal(from:$0,departure:late) }
                    timetable.trainSeconds = 0
                    if epoch != world.epoch {
                        selectedResident = nil
                        followTrain = false
                        if !guiding {
                            frameTile(world.economy.campTile)
                            if !world.satellites.isEmpty {
                                camera = World.center(world.economy.campTile)+0.032+7/Double(layout.viewport.width)
                            }
                        }
                    }
                    audio.stopEffects()
                    if epoch != world.epoch {
                        resetCues()
                        scheduleBell(delay:0.7,contact:!world.satellites.isEmpty)
                    } else {
                        // The bird should land on the finished roof, after the scaffolding comes down.
                        let villageOrClock = world.era == .village || world.era == .kingdom
                        scheduleBell(delay:renewal == nil ? 1.02 : (villageOrClock ? Renewal.duration+1.04 : 3.45))
                    }
                }
                if world.hasLaunched && !wasLaunched {
                    let played = play(.launch,manual:false)
                    savedLaunch = savedLaunch || !played
                    scheduleBell(delay:played ? 4.82 : 0.2,contact:true)
                }
                if weather != .storm && world.weather == .storm && world.disaster == nil && time-lastAutoEvent > 300 && (prefs.pace != .tour || world.era < .steam) {
                    _ = play(.lightning(world.conductorTile), manual:false)
                }
                if world.nextID != before {
                    recentCustom(since:before)
                    if world.epoch == epoch { persist() }
                }
            }
            if var change = renewal, !reduced && change.valid(for:world) {
                change.elapsed += delta
                renewal = change.valid(for:world) ? change : nil
            } else { renewal = nil }
            if renewal?.oldNetwork != true { timetable.trainSeconds += delta }
            if let rail = Rail(era:world.era), world.disaster == nil, renewal?.oldNetwork != true,
               !rail.journey(at:late).stopped && rail.journey(at:timetable.trainSeconds).stopped {
                if bell == nil { scheduleBell(delay:0) }
            }
        }
        // Light and idle motion do not award labour or production.
        timetable.advance(delta,clock:prefs.clock,moveTrain:false)
        if time-lightSample > 0.5 || prefs.clock == .still || prefs.clock == .demo || prefs.clock == .accelerated {
            lightSample = time
            let clock = Calendar.current.dateComponents([.hour,.minute,.second], from:Date())
            let hour = Double(clock.hour ?? 0) + Double(clock.minute ?? 0)/60 + Double(clock.second ?? 0)/3600
            sky = timetable.light(prefs,desktopHour:hour,solarHour:sensorSolar)
        }
        let pointer = diagnosticsOnly ? NSPoint(x:layout.world.minX-10,y:layout.world.minY-10) : NSEvent.mouseLocation
        targeting?.check(now:time,pointer:pointer)
        if let aim = lensAim, time >= aim.expires { lensAim = nil }
        if !layout.baseline.contains(pointer) || hypot(pointer.x-hoverOrigin.x,pointer.y-hoverOrigin.y) > 8 {
            hoverStart = time
            hoverOrigin = pointer
        }
        presentation.advance(world,elapsed:delta)
        var scene = SceneInput(time:timetable.seconds,light:sky)
        scene.trainTime = timetable.trainSeconds
        scene.renewal = renewal
        spellEchoes.removeAll { !$0.isVisible(at:scene.time) }
        scene.spells = spellEchoes
        scene.bell = nextBell(time:scene.time)
        scene.showSun = prefs.sun
        scene.showMoon = prefs.moon
        scene.reduced = reduced
        scene.launch = currentFlight?.action == .launch
        scene.weather = weatherOverride
        // Keep the aftermath readable for the duration of one real-time
        // rebuilding animation, including at 16× or during a fast drag.
        if let began = crisisBegan, let trace = world.crisisTrace, trace.tick == began.tick,
           world.threat == nil {
            let age = max(0,scene.time-began.seconds)
            if age < (trace.consequence == .saved ? 3.6 : Renewal.duration) {
                scene.calamity = CalamityFrame(trace.kind,tile:trace.tile,
                    state:trace.consequence == .saved ? .sheltered : .strike,age:age)
            } else { crisisBegan = nil }
        } else { crisisBegan = nil }
        if let cue = occasion {
            let key = CeremonyFrame(cue.ceremony,age:scene.time-cue.began,tile:cue.tile)
            if key.active && !scene.launch && (!prefs.quiet || key.event == .homecoming && panelVisible) { scene.ceremony = key }
            if key.age >= 7.8 { occasion = nil }
        }
        if let story = passingMeeting {
            let sceneAge = scene.time-story.began
            if sceneAge >= MeetingFrame.duration || world.disaster != nil { passingMeeting = nil }
            else if sceneAge >= 0 && !scene.launch && !prefs.quiet && scene.ceremony == nil && renewal == nil {
                scene.meeting = MeetingFrame(story.key,age:sceneAge,wind:story.wind)
            }
        }
        if !scene.launch && scene.ceremony == nil && scene.meeting == nil && spellEchoes.isEmpty && !prefs.quiet {
            if let chime = bell, !chime.contact && world.era <= .kingdom &&
               scene.time >= chime.when-1.02 && chime.epoch == world.epoch {
                scene.vignette = Vignette(0,world:world,time:scene.time-chime.when+1.02)
            } else if scene.bell == nil {
                scene.vignette = Vignette.local(world,time:scene.time,light:sky,weather:scene.weather ?? world.weather)
            }
        }
        scene.load = labLoad ? 0.96 : load.level
        scene.beat = labMusic ? pow(max(0,cos(scene.time*4*Double.pi)),4) : audio.beat()
        let canPlay = (duet?.finished ?? true) && !scene.reduced && !prefs.quiet && !scene.launch && scene.ceremony == nil && scene.meeting == nil &&
                      renewal == nil && pendingImpact == nil && (scene.weather ?? world.weather) != .storm
        scene.music = streetMusic.advance(world,seconds:delta,energy:scene.beat,allowed:canPlay)
        if scene.music != nil { scene.vignette = nil }
        updateDuet(&scene,at:time)
        scene.wind = labRoof ? (Int(scene.time)%6 < 2 ? 1 : 0) : input.wind
        scene.rainShadows = labRoof ? [0.49...0.64] : sample.roofs
        if isShowing && !interactive && !prefs.quiet && !reduced {
            let x = layout.baseline.contains(pointer) ? layout.fraction(pointer) : nil
            scene.wake = passingPointer.update(x:x,span:layout.baseline.width,at:time)
            if time-hoverStart >= 0.4 { scene.hover = x }
        } else { passingPointer = PassingPointer() }
        targeting?.aim.decorate(&scene,now:time,drawTrail:prefs.continuous)
        if let dust = stardust {
            if scene.time-dust.start < 0.75 { scene.stardust = (dust.x,scene.time-dust.start) }
            else { stardust = nil }
        }
        if let flight = currentFlight, case .lightning(let tile) = flight.action, time-flight.began < 0.45 {
            scene.flash = LightningAnchor(world,width:layout.viewport.width,tile:tile).fraction
        }
        if scene.music?.player != input.music?.player || scene.ceremony?.event != input.ceremony?.event ||
            scene.meeting?.scene != input.meeting?.scene {
            lastPanelRefresh = 0
        }
        input = scene
        if isShowing || movingLens {
            let shown = world.projected(people:presentation.people,sheep:presentation.flock,dog:presentation.dog)
            if isShowing {
                var groundScene = scene
                groundScene.groundOnly = true
                let bitmap = strip.paint(shown,in:layout.viewport,input:groundScene)
                ground.draw(bitmap,view:layout.viewport,input:scene,weather:scene.weather ?? shown.weather,emphasizeEdges:emphasizeEdges)
            }
            if movingLens {
                if screening != nil { tickScreening() }
                detailFrame(shown,scene)
            }
        }
        let refresh: Double = section == .watch || section == .lab || section == .workshop ? 0.32 : 0.9
        if panelVisible && time-lastPanelRefresh > refresh { objectWillChange.send(); lastPanelRefresh = time }
        journey?.observe()
        if options.has("probe") || options.has("smoke") { stat.update(time:time,frameTime:now-time,host:self) }
    }

    func disarm(keepTrial: Bool = false) {
        endDuet()
        if momentary != nil { momentary = nil }
        if lensAim != nil { lensAim = nil }
        if let target = targeting {
            target.dismiss()
            targeting = nil
            shortcut.cancelKey(false)
            updateStatusIcon()
            lastDisplayCheck = 0
        }
        if !keepTrial || trialEnds == 0 { dismissHelp() }
    }

    func toggleCast() {
        if targeting != nil { disarm() }
        else { beginCast(.bolt) }
    }

    func arm(_ spell: Spell) {
        disarm()
        guard world.listening == nil, !inactive, !sample.fullScreen, pendingImpact == nil else { return }
        if !panel.isVisible { panel.orderFrontRegardless() }
        let target = Targeting(spell:spell,layout:layout,now:now)
        target.onCancel = { [weak self] in self?.disarm() }
        target.onMiss = { [weak self] tile in self?.miss(at:tile) }
        target.onComplete = { [weak self] cast in
            guard let self else { return }
            self.disarm()
            self.cast(cast)
            if self.prefs.continuous && cast.spell != .meteor { self.arm(spell) }
        }
        targeting = target
        updateGroundOrder()
        shortcut.cancelKey(true)
        showCastHelp(spell)
        updateStatusIcon()
        rate(30)
    }

    func cast(_ cast: Cast) {
        guard world.listening == nil, pendingImpact == nil else { return }
        if cast.spell == .meteor {
            guard world.disaster == nil else { return }
            if cast.fatal && !persist(sync:true,slot:.beforeImpact) {
                caution = "灾前存档无法写入，已取消陨星。"
                return
            }
            pendingImpact = cast
            impactAt = now + 1.2
            if !play(.meteor(cast),manual:true) { applyImpact() }
            else { persist() }
        } else {
            if world.disaster != nil && ![.rain,.grow,.wind].contains(cast.spell) {
                lastToast = "焦土正在复绿，可以用聚雨或生长帮助它。"
                return
            }
            let before = world.nextID
            let protected = world.threat?.sheltered
            world.perform(cast)
            if protected != world.threat?.sheltered { updateStatusIcon(); objectWillChange.send() }
            recentCustom(since:before)
            let strike = world.economy.protected ? world.conductorTile : cast.end
            let bolt = cast.spell == .bolt && play(.lightning(strike),manual:true)
            leaveEcho(cast,contained:!bolt)
            if prefs.sound && !prefs.quiet { audio.spell(cast.spell) }
            persist()
        }
        lastToast = world.journal.last?.text ?? ""
        objectWillChange.send()
    }

    private func applyImpact() {
        guard let cast = pendingImpact else { return }
        pendingImpact = nil
        impactAt = .infinity
        world.perform(cast)
        if cast.fatal {
            renewal = nil
            resetCues()
            audio.stopEffects()
        }
        leaveEcho(cast,contained:currentFlight == nil)
        if prefs.sound && !prefs.quiet { audio.spell(.meteor) }
        lastToast = world.journal.last?.text ?? ""
        persist(sync:cast.fatal)
    }

    @discardableResult func play(_ action: Spectacle, manual: Bool) -> Bool {
        guard presenting, !reduced, !prefs.quiet, prefs.effects != .contained,
              (manual || (prefs.effects == .allow && now-lastAutoEvent > 300 &&
                          !(prefs.desktopOnly && sample.obscured))) else { return false }
        if let current = currentFlight {
            guard action.priority >= current.action.priority else { return false }
            clearFlight(settle:false)
        }
        let strike = LightningAnchor(world,width:layout.viewport.width,tile:action.tile)
        currentFlight = Flight(action,start:now,layout:layout,invisible:diagnosticsOnly || suppressTestEffects,strike:strike)
        rate(30)
        if !manual { lastAutoEvent = now }
        return true
    }

    func clearFlight(settle: Bool, completed: Bool = false) {
        if !completed && currentFlight?.action == .launch && world.hasLaunched { savedLaunch = true }
        if settle { applyImpact() }
        currentFlight?.dismiss()
        currentFlight = nil
    }
}
