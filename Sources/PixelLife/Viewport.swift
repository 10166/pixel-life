import SwiftUI
import AppKit
import PixelArt
import WorldCore

@MainActor
final class LensView: NSView {
    weak var host: Host?
    let content = CALayer()
    private let surfaces = FrameSurfaces()
    let focus = CALayer()
    struct Still: Equatable {
        let revision, width: Int
        let bounds: CGRect
    }
    var lastStill: Still?
    var overview = false
    var street: StreetLayout?
    var birds: [BirdFlight?] = []
    private struct Pick {
        let x: Double
        let subject: WatchSubject?
        let epoch: Int
    }
    private var pressed: Pick?
    var mapFrameTime = -Double.infinity
    var offset = 0.0
    var visible = 1.0
    var startX: Double?
    var dragging = false
    var xNorm = 0.5
    private var origin = 0.0
    private var tracking: NSTrackingArea?
    private var trackingSpell = false

    override init(frame: NSRect) {
        super.init(frame:frame)
        wantsLayer = true
        content.magnificationFilter = .nearest
        content.minificationFilter = .nearest
        layer?.masksToBounds = true
        layer?.addSublayer(content)
        focus.backgroundColor = NSColor.systemMint.withAlphaComponent(0.07).cgColor
        focus.borderColor = NSColor.systemMint.withAlphaComponent(0.92).cgColor
        focus.borderWidth = 1.5
        focus.cornerRadius = 4
        layer?.addSublayer(focus)
    }
    required init?(coder: NSCoder) { nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func display(_ image: Raster, camera: LensProjection) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        visible = camera.visible
        offset = camera.offset
        xNorm = offset+visible/2
        content.frame = CGRect(x:camera.layerX,y:0,width:Double(image.width)*camera.scale,height:Double(image.height)*camera.scale)
        surfaces.publish(image,to:content)
        focus.isHidden = true
        CATransaction.commit()
    }

    func moveFocus(to center: Double, width fraction: Double) {
        let left = min(1-fraction,max(0,center-fraction/2))
        xNorm = left+fraction/2
        offset = left
        visible = fraction
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        focus.frame = CGRect(x:left*bounds.width,y:0,width:max(12,visible*bounds.width),height:bounds.height)
        CATransaction.commit()
    }

    func displayMap(_ image: Raster, at center: Double, focusWidth: Double) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        content.frame = CGRect(x:0,y:1,width:bounds.width,height:bounds.height-3)
        surfaces.publish(image,to:content)
        moveFocus(to:center,width:focusWidth)
        CATransaction.commit()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        guard !overview else { return }
        let area = NSTrackingArea(rect:.zero,options:[.activeInKeyWindow,.inVisibleRect,.mouseMoved,.mouseEnteredAndExited],
                                  owner:self,userInfo:nil)
        tracking = area
        addTrackingArea(area)
    }
    override func resetCursorRects() {
        super.resetCursorRects()
        if !overview && host?.lensAim != nil { addCursorRect(bounds,cursor:.crosshair) }
    }
    override func mouseExited(with event: NSEvent) {
        if !overview, let aim = host?.lensAim, aim.entered && !aim.gesture { host?.disarm() }
    }
    override func mouseMoved(with event: NSEvent) { moveAim(event) }
    override func rightMouseDown(with event: NSEvent) {
        if host?.lensAim != nil { host?.disarm() }
        else { super.rightMouseDown(with:event) }
    }
    private func moveAim(_ event: NSEvent) {
        guard !overview, let host, let aim = host.lensAim, bounds.width > 0, visible > 0 else { return }
        let p = convert(event.locationInWindow,from:nil)
        let x = offset + p.x*visible/bounds.width
        if !aim.move(p,in:bounds,x:x,span:bounds.width/visible) { host.disarm() }
    }

    // Capture at mouse-down. The camera and residents can travel a dozen
    // pixels before release. Only a click (never a drag) follows the subject.
    private func pick(_ point: NSPoint) -> Pick? {
        guard let host, host.section == .watch || host.section == .lab, bounds.width > 0 else { return nil }
        let fraction = point.x / bounds.width
        let x = max(0,min(1,overview ? fraction : offset + visible*fraction))
        let epoch = host.world.epoch
        if !overview, let street {
            let v = point.y/host.zoom
            let u = x*Double(street.width)
            var nearest: Int?, gap = 9.0
            for (i,bird) in birds.enumerated() {
                guard let bird else { continue }
                let distance = hypot(Double(bird.x)-u,(Double(bird.y)-v)*1.4)
                if distance < gap { nearest = i; gap = distance }
            }
            if let nearest { return Pick(x:x,subject:.bird(nearest),epoch:epoch) }
            if v >= 4 && v < 18, let key = street.nearestAnimal(to:x), let at = street.position(of:key) {
                return Pick(x:Double(at)/Double(street.width),subject:.animal(key),epoch:epoch)
            }
            if v >= 1 && v < 23, let id = street.nearest(to:x), host.world.people.indices.contains(id) {
                return Pick(x:Double(street.people[id])/Double(street.width),subject:.resident(id),epoch:epoch)
            }
        }
        return Pick(x:x,subject:nil,epoch:epoch)
    }

    private func select(_ hit: Pick) {
        guard let host, hit.epoch == host.world.epoch, host.lensAim == nil,
              host.section == .watch || host.section == .lab else { return }
        host.endTour()
        host.followTrain = false
        switch hit.subject {
        case .animal(let key): host.follow(key)
        case .bird(let index): host.followBird(index)
        case .resident(let id):
            host.selectedResident = host.world.people.indices.contains(id) ? id : nil
        case nil:
            if overview { host.camera = hit.x }
            host.subject = nil
        }
        host.selection = World.tile(at:hit.x)
        host.objectWillChange.send()
    }

    func tap(_ point: NSPoint) {
        if let item = pick(point) { select(item) }
    }

    override func mouseDown(with event: NSEvent) {
        if let host, host.duet != nil {
            startX = nil
            pressed = nil
            trackingSpell = false
            if !overview { host.respond(at:event.timestamp) }
            return
        }
        let p = convert(event.locationInWindow,from:nil)
        pressed = nil
        trackingSpell = !overview && host?.lensAim != nil
        if trackingSpell, let host, let aim = host.lensAim {
            aim.begin(p,x:offset+p.x*visible/bounds.width,option:event.modifierFlags.contains(.option),time:host.now)
            moveAim(event)
            return
        }
        if overview && host?.lensAim != nil { host?.disarm() }
        startX = p.x
        dragging = false
        origin = xNorm
        if overview { tap(p) }
        else { pressed = pick(p) }
    }
    override func mouseDragged(with event: NSEvent) {
        if host?.duet != nil { return }
        if trackingSpell { moveAim(event); return }
        let p = convert(event.locationInWindow,from:nil)
        guard let startX,abs(startX-p.x)>2,let host,
              host.section == .watch || host.section == .lab else { return }
        dragging = true
        host.endTour()
        if overview { tap(p); return }
        host.followTrain = false
        host.camera = min(1,max(0,origin + (startX-p.x)*visible/bounds.width))
        host.selection = World.tile(at:host.camera)
        host.selectedResident = nil
    }
    override func mouseUp(with event:NSEvent) {
        if trackingSpell {
            trackingSpell = false
            moveAim(event)
            if let host, let aim = host.lensAim { host.finishInLens(aim) }
            return
        }
        if !dragging && !overview, let pressed { select(pressed) }
        pressed = nil
        startX = nil
    }
    override func scrollWheel(with event: NSEvent) {
        guard let host, host.duet == nil, host.lensAim == nil, host.section == .watch || host.section == .lab else { return }
        host.endTour()
        host.followTrain = false
        host.camera = min(1,max(0,host.camera - (event.scrollingDeltaX + event.scrollingDeltaY)*visible/bounds.width))
        host.selection = World.tile(at:host.camera)
        host.selectedResident = nil
    }
}

struct Lens: NSViewRepresentable {
    let host: Host
    var map = false
    func makeNSView(context: Context) -> LensView {
        let view = LensView(frame:.zero)
        view.host = host
        view.overview = map
        if map { host.miniMap = view } else { host.cameraView = view }
        return view
    }
    func updateNSView(_ view: LensView, context: Context) {}
}

@MainActor
extension Host: NSWindowDelegate {
    func open(_ page: SectionID) {
        disarm()
        choosePage(page)
        if inspector == nil {
            let size = NSSize(width:854,height:590)
            let window = NSWindow(contentRect:NSRect(origin:.zero,size:size),
                                  styleMask:[.titled,.closable,.miniaturizable,.fullSizeContentView],
                                  backing:.buffered,defer:false)
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.title = "一寸文明 · " + bays.activeName
            window.isReleasedWhenClosed = false
            window.isMovableByWindowBackground = true
            window.isRestorable = false
            window.acceptsMouseMovedEvents = true
            window.colorSpace = .sRGB
            window.backgroundColor = .windowBackgroundColor
            let hosting = NSHostingView(rootView:Observatory(host:self))
            hosting.safeAreaRegions = []
            window.contentView = hosting
            window.setContentSize(size)
            window.delegate = self
            window.center()
            inspector = window
            if world.era == .camp {
                selection = world.economy.campTile
                camera = Double(selection+1)/24
            } else if world.era >= .kingdom { frameTile(World.stationTile) }
        }
        if options.has("render-ui") || guideProbe { return }
        NSApp.activate(ignoringOtherApps:true)
        if inspector?.isMiniaturized == true { inspector?.deminiaturize(nil) }
        inspector?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        guard notification.object as? NSWindow === inspector else { return }
        disarm()
        endTour()
        inspector?.contentView = nil
        inspector = nil
        cameraView = nil
        reel.reset()
        miniMap = nil
        previewWorld = nil
        retelling = nil
        album = nil
        screening = nil
        if comparing { comparing = false }
        detailStrip = Strip()
        overviewStrip = Strip()
        audio.stopEffects()
    }

    func memoryFrame(at elapsed: Double? = nil, still: Bool = false) -> (World, SceneInput)? {
        guard let viewed = previewWorld else { return nil }
        let limited = self.reduced && !still && reel.cut == nil
        let time = max(0,elapsed ?? memoryTime)
        let width = layout.viewport.width
        if let photo = albumPhoto {
            var local = SceneInput(time:time,light:Light(hour:previewHour))
            local.closeUp = true
            local.reduced = limited
            local.showSun = prefs.sun
            local.showMoon = prefs.moon
            local.weather = viewed.weather
            local.trainTime = local.time
            local.resident = photo.person.id
            local.street = StreetLayout(viewed,width:width,selected:photo.person.id)
            return (viewed,local)
        }
        return retelling?.frame(at:time,in:screening?.archive ?? world,width:width,reduced:limited,sun:prefs.sun,moon:prefs.moon)
    }

    func detailFrame(_ shown: World, _ scene: SceneInput) {
        guard cameraView != nil || miniMap != nil else { return }
        if let cameraView {
            if reel.cut != nil && !comparing && (section == .journal || section == .legends) {
                let key = LensView.Still(revision:reel.revision,width:layout.viewport.width,bounds:cameraView.bounds)
                if key == cameraView.lastStill { return }
                cameraView.lastStill = key
            } else {
                cameraView.lastStill = nil
            }
        }
        var local = scene
        var viewed = shown
        var x = camera
        local.closeUp = true
        local.highlight = nil
        local.stroke = []
        local.charge = 0
        if section == .journal || section == .legends {
            guard let past = memoryFrame() else { return }
            viewed = past.0
            local = past.1
            x = previewCamera
        } else if section == .watch || section == .lab {
            if let lensAim { lensAim.decorate(&local,now:now,drawTrail:true) }
            let street = StreetLayout(viewed,width:layout.viewport.width,selected:selectedResident,
                                      animal:selectedAnimal,ceremony:local.ceremony,reduced:local.reduced,music:local.music,meeting:local.meeting)
            local.street = street
            local.resident = selectedResident
            local.animal = selectedAnimal
            if guiding { x = guideCamera(viewed,scene:&local,street:street) }
            let birds = (0..<3).map { BirdFlight.position($0,world:viewed,scene:local,width:street.width) }
            cameraView?.birds = birds
            var subjectX = selectedResident.flatMap { id in street.people.indices.contains(id) ? street.people[id] : nil }
                ?? selectedAnimal.flatMap { street.position(of:$0) }
            if let i = selectedBird, birds.indices.contains(i) {
                if let bird = birds[i], (0..<street.width).contains(bird.x) { subjectX = bird.x }
                else { subject = nil }
            }
            if let subjectX, lensAim == nil && !followTrain {
                x = Double(subjectX)/Double(street.width)
                camera = x
                let tile = World.tile(at:x)
                if selection != tile { selection = tile }
            }
            if followTrain, let rail = Rail(era:viewed.era), viewed.disaster == nil {
                let center = local.renewal?.oldNetwork == true ? local.renewal?.outbound ?? World.center(14)
                             : rail.journey(at:timetable.trainSeconds).center
                x = min(0.82,max(0.18,center))
                camera = x
                let tile = World.tile(at:x)
                if tile != selection { selection = tile }
            }
        } else { return }
        let z = (section == .journal || section == .legends) ? 3 : zoom
        let high = Int((cameraView?.bounds.height ?? 165)/z)
        let extent = Viewport(artWidth:layout.viewport.width,sky:max(0,high-40))
        if let cameraView, cameraView.bounds.width > 0 {
            let lens = LensProjection(width:extent.width,points:cameraView.bounds.width,center:x,zoom:z)
            var image = detailStrip.paintLens(viewed,in:extent,input:local,camera:lens)
            if comparing && section == .journal && album == nil {
                let current = presentDayScene(scene,matching:local)
                let live = presentDayStrip.paintLens(shown,in:extent,input:current,camera:lens)
                let boundary = timeDivider.fraction*cameraView.bounds.width
                let cut = Int(((boundary-lens.layerX)/z).rounded())
                image.reveal(live,after:cut)
            }
            cameraView.street = local.street
            cameraView.display(image,camera:lens)
        }
        if let miniMap, miniMap.bounds.height > 4 {
            // The moving focus box updates at the full camera rate. The small
            // overview only needs a new image every three 24 Hz camera frames.
            if local.time >= miniMap.mapFrameTime && local.time-miniMap.mapFrameTime < 0.116 &&
               miniMap.content.contents != nil && !options.has("render-ui") {
                miniMap.moveFocus(to:x,width:cameraView?.visible ?? 1)
                return
            }
            miniMap.mapFrameTime = local.time
            let ratio = miniMap.bounds.width/(miniMap.bounds.height-3)
            let small = Viewport(artWidth:Int(ratio*59),sky:19)
            var map = local
            map.playback = nil
            let overview = overviewStrip.paint(viewed,in:small,input:map)
            miniMap.displayMap(overview,at:x,focusWidth:cameraView?.visible ?? 1)
        }
    }
}
