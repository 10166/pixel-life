import AppKit
import SwiftUI
import PixelArt
import WorldCore

struct LaunchOptions {
    let args = CommandLine.arguments
    func has(_ name: String) -> Bool { args.contains("--"+name) }
    func value(_ name: String) -> String? {
        guard let i = args.firstIndex(of:"--"+name), i+1 < args.count else { return nil }
        let value = args[i+1]
        return value.hasPrefix("--") || value.isEmpty ? nil : value
    }
    var lab: Bool {
        #if DEBUG
        return true
        #else
        return ["lab","lab-window","smoke","fixture","render-ui","profile","fresh","probe","journey","soak"].contains(where:has)
        #endif
    }
    var launchCheck: Bool { has("launch-check") && has("probe") }
    var longRun: Bool { has("soak") && has("profile") && value("data") != nil }
    var dataFolder: URL {
        if let path = value("data") { return URL(fileURLWithPath:path,isDirectory:true) }
        let support = FileManager.default.urls(for:.applicationSupportDirectory, in:.userDomainMask)[0]
        return support.appendingPathComponent(lab ? "PixelLife-Lab" : "PixelLife",isDirectory:true)
    }
}

enum SectionID: String, CaseIterable, Identifiable {
    case watch = "河湾近景", workshop = "工坊", journal = "编年史", legends = "故事书", settings = "设置", lab = "试验场"
    var id: Self { self }
    var symbol: String {
        switch self {
        case .watch: "binoculars"
        case .workshop: "wrench.and.screwdriver"
        case .journal: "clock.arrow.circlepath"
        case .legends: "book"
        case .settings: "slider.horizontal.3"
        case .lab: "hammer"
        }
    }
}

enum WatchSubject {
    case resident(Int)
    case animal(PastureAnimal)
    case bird(Int)
}

@MainActor
final class Host: NSObject, NSApplicationDelegate, NSMenuDelegate, ObservableObject {
    let options = LaunchOptions()
    let updates = UpdateCenter()
    let library: BayLibrary
    @Published var bays = BayIndex()
    @Published var createFresh = false
    @Published var bayLabel = ""
    @Published var baySeed = ""
    @Published var bayStyle: Homeland?
    private var activeStore: (id: Int, value: SaveStore)?
    var store: SaveStore {
        if let activeStore, activeStore.id == bays.active { return activeStore.value }
        let value = library.store(bays.active)
        activeStore = (bays.active,value)
        return value
    }
    var lease: WriterLease?
    let writer = DispatchQueue(label:"com.pixel-life.save",qos:.utility)
    var storeHealthy = true
    var writeSequence = 0
    var retryRebirthAt = 0.0
    @Published var saveProblem = ""
    var savedThrough = Date.distantPast
    var world = World()
    let relayScreen = RelayScreen()
    var radioBaseline: (elapsed: Int, tick: Int)?
    var timetable = Timetable()
    var driver = Driver()
    @Published var prefs = Preferences() {
        didSet {
            if started { preferencesChanged(oldValue) }
        }
    }
    @Published var section = SectionID.watch
    @Published var selection = 12
    @Published var caution = ""
    @Published var lastToast = ""
    var started = false
    var sky = Light(hour:10)
    var now: Double { ProcessInfo.processInfo.systemUptime }
    var lastFrame = 0.0
    var lastDisplayCheck = 0.0
    var lastLoadCheck = 0.0
    var lastPanelRefresh = 0.0
    var lastSave = 0.0
    var renewal: Renewal?
    var spellEchoes: [SpellEcho] = []
    var bell: Chime?
    var passingMeeting: (key:Meeting,began:Double,wind:Bool)?
    var occasion: (ceremony:Ceremony, began:Double, tile:Int)?
    var crisisBegan: (tick:Int, seconds:Double)?
    var lastAutoEvent = -500.0
    var passingPointer = PassingPointer()
    var hoverStart = 0.0
    var hoverOrigin = NSPoint.zero
    var pendingImpact: Cast?
    var impactAt = Double.infinity
    var savedLaunch = false
    var currentFlight: Flight?
    var targeting: Targeting?
    @Published var lensAim: Aim? {
        didSet { if let cameraView { inspector?.invalidateCursorRects(for:cameraView) } }
    }
    var stardust: (x:Double,start:Double)?
    var presentation = PresentationPositions()
    var sample = WindowSample()
    var load = LoadSensor()
    var status: NSStatusItem!
    var menu = NSMenu()
    var panel: GlassPanel!
    var ground: GroundView!
    var layout: DisplayLayout!
    let dockTracker = DockTracker()
    var strip = Strip()
    var input = SceneInput()
    var streetMusic = StreetMusic()
    @Published var duet: Duet?
    var shortcut = Shortcuts()
    var timer: Timer?
    var frameRate = 0
    var helpPanel: GlassPanel?
    var inspector: NSWindow?
    weak var cameraView: LensView?
    weak var miniMap: LensView?
    var detailStrip = Strip()
    var presentDayStrip = Strip()
    let timeDivider = TimeDivider()
    @Published var comparing = false {
        didSet {
            if comparing { timeDivider.fraction = 0.5 }
            else { presentDayStrip = Strip() }
        }
    }
    var overviewStrip = Strip()
    var camera = 0.5
    @Published var guiding = false
    var tour = RiverTour()
    var skipScene = false
    @Published var followTrain = false {
        didSet { if followTrain { endTour() } }
    }
    @Published var subject: WatchSubject? {
        didSet { if subject != nil { endTour() } }
    }
    var selectedResident: Int? {
        get {
            if case .resident(let id) = subject { return id }
            return nil
        }
        set { subject = newValue.map(WatchSubject.resident) }
    }
    var selectedAnimal: PastureAnimal? {
        if case .animal(let key) = subject { return key }
        return nil
    }
    var selectedBird: Int? {
        if case .bird(let index) = subject { return index }
        return nil
    }
    @Published var zoom: Double = 3
    @Published var momentary: MomentaryPace?
    @Published var journalID: Int?
    @Published var screening: Screening?
    @Published var album: FamilyAlbum?
    @Published var albumIndex = 0
    @Published var journalTile: Int?
    @Published var storyEpoch: Int?
    @Published var cabinetItem: Keepsake?
    @Published var readingMeeting: ReadingMeeting?
    @Published var studySelection: Technology?
    @Published var journalFilter = 0
    @Published var journalQuery = ""
    @Published var legendID = 0
    @Published var legendEra = Era.camp
    @Published var preferencesPage = 0
    @Published var handbookChapter = HandbookChapter.arrival
    @Published var confirmRollback = false
    var rollbackSlot = SaveStore.Slot.beforeImpact
    @Published var labRoute = Route.fields
    @Published var labRoof = false
    @Published var labLoad = false
    @Published var labMusic = false
    @Published var previewStoryBranch = false
    var previewWorld: World?
    var retelling: Retelling?
    var previewCamera = 0.5
    let reel = MemoryReel()
    let filmExport = FilmExport()
    private var waitingForEncoder = false
    var previewStart = 0.0 { didSet { reel.reset() } }
    var previewHour = 12.0
    var trialEnds = 0.0
    var previousDrag: Double?
    var locked = false
    var sessionAway = false
    var asleep = false
    var displaySleeping = false
    var suspendedAt: Date?
    var localMonitor: Any?
    var quitting = false
    var slowMode = false
    var guideProbe = false
    var panelVisible: Bool {
        inspector?.isMiniaturized == false && (inspector?.isVisible == true || guideProbe)
    }
    var inactive: Bool { asleep || locked || sessionAway || displaySleeping }
    var reduced: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    var emphasizeEdges: Bool { prefs.emphasizeEdges ?? NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast }
    var presenting: Bool {
        guard !inactive, !sample.fullScreen else { return false }
        let manual = targeting != nil || trialEnds > 0 || pendingImpact != nil || currentFlight != nil
        return manual || (!prefs.hidden && !(prefs.desktopOnly && sample.fullyCovered))
    }
    var showTestMenu: Bool { options.lab && !options.has("public-ui") }
    var test: DesktopChecks?
    var journey: Journey?
    var lightSample = 0.0
    var sensorWeather: Weather?
    var sensorSolar: Double?
    var environment: WeatherFeed?
    let audio = SoundBox()
    var stat = RuntimeStats()
    var diagnosticsOnly = false
    var suppressTestEffects = false
    var diagnosticStart = 0.0
    var alpha: Double { diagnosticsOnly ? 0 : prefs.opacity }

    override init() {
        library = BayLibrary(folder:options.dataFolder)
        super.init()
    }

    // A second, windowless host exercises disk failures in a disposable folder.
    init(diagnosticsAt folder: URL) {
        library = BayLibrary(folder:folder)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !NSScreen.screens.isEmpty else { NSApp.terminate(nil); return }
        // A process may be launched while the screen is already locked, before
        // it can receive the first workspace notification. Diagnostics use isolated fixtures.
        if !options.has("smoke") && !options.has("profile") && !options.has("render-ui") {
            let session = CGSessionCopyCurrentDictionary() as? [String:Any]
            locked = session?["CGSSessionScreenIsLocked"] as? Bool == true
            sessionAway = session?[kCGSessionOnConsoleKey as String] as? Bool == false
        }
        diagnosticsOnly = options.longRun || options.has("render-ui")
        if options.launchCheck {
            // A LaunchServices probe has the app's own file permissions. It
            // must neither touch the player's slot nor prompt for a removable drive.
            prefs.firstRun = false
        } else { loadGame() }
        if locked { suspendedAt = max(savedThrough,Date()) }
        configureDesktop()
        registerNotifications()
        if !diagnosticsOnly {
            installCommands()
            installStatus()
            setupShortcuts()
        }
        started = true
        if world.tick < 15 && world.era == .camp { scheduleBell(delay:3.5) }
        lastFrame = now
        diagnosticStart = lastFrame
        lastSave = now
        if options.has("smoke") || options.has("render-ui") { test = DesktopChecks(self) }
        if options.longRun && options.has("probe") && options.has("radio") {
            if options.has("fresh") { world = World.nightPreview(seed:world.seed) }
            guard let expedition = world.listening else { print("FAIL missing expedition"); exit(1) }
            radioBaseline = (expedition.elapsed,world.tick)
        }
        if let signal = world.listening { relayScreen.reset(at:signal.elapsed) }
        guideProbe = options.longRun && options.has("guide")
        if guideProbe {
            open(.watch)
            inspector?.contentView?.layoutSubtreeIfNeeded()
            if world.listening == nil { startTour() }
        }
        if options.has("journey") && options.has("profile") && options.has("data") {
            journey = Journey(self)
        }
        if !inactive && world.listening == nil && prefs.firstRun && !options.has("probe") && test == nil { showTrial() }
        if !inactive && options.has("inspect") { open(.watch) }
        if !inactive && options.has("lab-window") { open(.lab) }
        if options.has("probe") || test != nil {
            print("READY pid=\(ProcessInfo.processInfo.processIdentifier) window=\(panel.windowNumber) frame=\(panel.frame) key=\(panel.isKeyWindow) active=\(NSApp.isActive) passthrough=\(panel.ignoresMouseEvents) era=\(world.title)")
        }
        if !inactive {
            refreshEnvironment()
            updates.schedule(for:self)
        }
        clockTick()
        test?.run()
        if options.launchCheck {
            guard status?.button != nil && panel.ignoresMouseEvents && !panel.isKeyWindow &&
                    (!inactive || (!panel.isVisible && timer == nil)) else { exit(1) }
        }
        if let limit = options.value("duration").flatMap(Double.init), limit > 0 {
            DispatchQueue.main.asyncAfter(deadline:.now()+limit) { [weak self] in
                if let self, self.diagnosticsOnly { self.finishRun(limit) }
                NSApp.terminate(nil)
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        open(.watch)
        return true
    }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if updates.committing { return .terminateCancel }
        guard let job = filmExport.task else { return .terminateNow }
        if !waitingForEncoder {
            waitingForEncoder = true
            filmExport.cancel()
            Task { @MainActor in
                await job.value
                sender.reply(toApplicationShouldTerminate:true)
            }
        }
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard started else { return }
        quitting = true
        updates.suspend()
        updates.cancel()
        filmExport.cancel()
        timer?.invalidate()
        disarm()
        clearFlight(settle:true)
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        NotificationCenter.default.removeObserver(self)
        DistributedNotificationCenter.default().removeObserver(self)
        shortcut.stop()
        audio.stop()
        environment?.stop()
        persist(sync:true)
        panel?.orderOut(nil)
        if let status { NSStatusBar.system.removeStatusItem(status) }
    }

    func loadGame() {
        do {
            let restore = !options.has("fixture") && !options.has("smoke") && !options.has("fresh")
            if restore { bays = try library.read() }
            if restore, var file = try store.restore() {
                let count = settleAbsence(&file,at:Date())
                world = file.world
                prefs = file.preferences
                timetable = file.timetable
                savedThrough = file.savedAt
                savedLaunch = file.savedLaunch
                if count > 0 { lastToast = "离开期间，河湾走过了 \(count / 450) 日。" }
            } else if restore && !bays.items.isEmpty {
                throw BayIssue.missing
            } else {
                let seed = options.value("seed").flatMap(UInt64.init) ?? UInt64.random(in:1...UInt64.max)
                world = World(seed:seed)
            }
        } catch {
            // Never overwrite an unreadable or newer file with a blank world.
            storeHealthy = false
            caution = "存档没有读入，已暂停写入。\(error.localizedDescription)"
        }
        if let text = options.value("fixture"), let value = Int(text), let era = Era(rawValue:value-1) {
            world = World.showcase(era,seed:options.value("seed").flatMap(UInt64.init) ?? 1206, population:options.value("population").flatMap(Int.init))
            prefs.firstRun = false
            prefs.pace = .normal
        }
        if options.has("render-ui"), let day = options.value("life-day").flatMap(Int.init) {
            world = World(seed:options.value("seed").flatMap(UInt64.init) ?? 1206)
            for _ in 0..<((min(750,max(1,day))-1)*World.ticksPerDay) { world.step() }
            prefs.pause = true
            prefs.firstRun = false
        }
        if options.lab && options.has("crisp") { prefs.emphasizeEdges = true }
        if let text = options.value("band"), let h = Int(text) { prefs.band = h }
        if let text = options.value("hour"), let t = Double(text) { prefs.clock = .still; prefs.fixedHour = t }
        if let pace = options.value("pace") {
            prefs.pace = ["0.5":.half,"1":.normal, "4":.four, "16":.sixteen, "tour":.tour][pace] ?? .normal
        }
        if options.has("probe") || options.has("smoke") { prefs.firstRun = false }
        if options.has("peaceful") { prefs.crisisRate = .peaceful }
        if options.has("storms") { prefs.crisisRate = .frequent }
        prefs.sanitize()
    }

    func archive() -> GameFile {
        GameFile(world:world,preferences:prefs,timetable:timetable,date:max(Date(),savedThrough),
                 pendingImpact:pendingImpact,savedLaunch:savedLaunch)
    }
    func preferencesChanged(_ old: Preferences) {
        if old.width != prefs.width || old.screenWidth != prefs.screenWidth || old.band != prefs.band || old.baseline != prefs.baseline || old.displayID != prefs.displayID {
            configureDesktop()
        }
        if old.crises != prefs.crises { world.setCrisisRate(prefs.crises); updateStatusIcon() }
        if old.clock != prefs.clock {
            if prefs.clock == .accelerated || prefs.clock == .demo { timetable.animatedHour = sky.hour }
        }
        if prefs.quiet || prefs.hidden || old.effects != prefs.effects {
            if currentFlight?.action == .launch { savedLaunch = true }
            clearFlight(settle:true)
        }
        if old.hidden != prefs.hidden || old.quiet != prefs.quiet { disarm() }
        if old.hotKey != prefs.hotKey && !shortcut.configure(prefs.hotKey) { caution = "这个快捷键已被占用，请换一个组合。" }
        if old.weatherMode != prefs.weatherMode || old.city != prefs.city || (old.clock == .solar) != (prefs.clock == .solar) { refreshEnvironment() }
        if old.sound != prefs.sound || prefs.quiet { audio.stopEffects() }
        if prefs.quiet { audio.stopMusic() }
        if old.senseLoad && !prefs.senseLoad { load = LoadSensor() }
        panel?.alphaValue = alpha
        if old.desktopOnly != prefs.desktopOnly || old.hidden != prefs.hidden { updateGroundOrder() }
        lastDisplayCheck = 0
        updateStatusIcon()
        scheduleNextSave()
    }

    private var saveTask: Task<Void,Never>?
    func scheduleNextSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for:.milliseconds(650))
            if !Task.isCancelled { self?.persist() }
        }
    }

    func setupShortcuts() {
        shortcut.pressed = { [weak self] in self?.toggleCast() }
        shortcut.escape = { [weak self] in self?.disarm() }
        shortcut.configure(prefs.hotKey)
        localMonitor = NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.leftMouseDown,.rightMouseDown]) { [weak self] event in
            let consumed = MainActor.assumeIsolated {
                guard let self else { return false }
                if self.duetKey(event) { return true }
                if event.type == .keyDown && event.keyCode == 53 &&
                   (self.targeting != nil || self.lensAim != nil || self.momentary != nil || self.duet != nil) { self.disarm(); return true }
                guard let session = self.targeting else { return false }
                if event.type != .keyDown && event.window != session.panel && event.window != self.helpPanel {
                    self.disarm()
                }
                return false
            }
            return consumed ? nil : event
        }
    }

    /// Under ordinary windows, the system compositor handles live occlusion.
    /// A deliberate cast or alignment trial can temporarily show the whole
    /// strip. Neither changing level nor changing visibility can take focus.
    func updateGroundOrder() {
        guard let panel else { return }
        let behind = prefs.desktopOnly && targeting == nil && trialEnds == 0
        let target = behind ? NSWindow.Level(rawValue:NSWindow.Level.normal.rawValue-1) : .floating
        if panel.level != target { panel.level = target }
        if presenting {
            if !panel.isVisible { panel.orderFrontRegardless() }
        } else if panel.isVisible { panel.orderOut(nil) }
    }

    func fitDock() {
        dockTracker.reset()
        var settings = prefs
        settings.screenWidth = false
        settings.width = 1
        settings.baseline = 0
        prefs = settings
        configureDesktop()
    }

    func configureDesktop() {
        guard let chosen = NSScreen.screens.first(where:{ $0.displayID == prefs.displayID }) ?? NSScreen.screens.first else { return }
        let dock = dockTracker.shelf(for:chosen,live:!inactive && !diagnosticsOnly && targeting == nil,now:now)
        let next = DisplayLayout(screen:chosen.frame,visible:chosen.visibleFrame,scale:chosen.backingScaleFactor,
                                 id:chosen.displayID,settings:prefs,dock:dock)
        guard next != layout else { return }
        disarm(keepTrial:true)
        clearFlight(settle:true)
        layout = next
        passingPointer = PassingPointer()
        if panel == nil {
            panel = GlassPanel(frame:next.world)
            ground = GroundView(frame:NSRect(origin:.zero,size:next.world.size))
            panel.contentView = ground
        }
        panel.setFrame(next.world,display:true)
        if let helpPanel, trialEnds > 0 {
            helpPanel.setFrame(next.pad(width:helpPanel.frame.width,height:helpPanel.frame.height),display:true)
        }
        panel.alphaValue = alpha
        panel.ignoresMouseEvents = true
        sample = diagnosticsOnly ? WindowSample() : WindowSample.read(next,roofs:prefs.senseWindows)
        updateGroundOrder()
    }
}
