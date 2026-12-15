import AppKit
import WorldCore
import PixelArt

extension NSScreen {
    var displayID: UInt32 { (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0 }
}

struct DisplayLayout: Equatable {
    var baseline: NSRect
    var world: NSRect
    var usable: NSRect
    var screen: NSRect
    var scale: Double
    var id: UInt32

    var restingOnDock: Bool
    var effectBounds: NSRect { usable.union(world) }

    init(screen: NSRect, visible: NSRect, scale: Double, id: UInt32, settings: Preferences, dock: DockShelf? = nil) {
        func align(_ v: CGFloat) -> CGFloat { (v*scale).rounded()/scale }
        let bottom = visible.minY-screen.minY >= 16
        let shelf = settings.screenWidth == true ? nil : dock
        let left = (max(visible.minX,shelf?.left ?? visible.minX)*scale).rounded(.up)/scale
        let right = (min(visible.maxX,shelf?.right ?? visible.maxX)*scale).rounded(.down)/scale
        let span = max(1,right-left)
        let width = min(span,max(1,align(span*settings.width)))
        let base = bottom ? dock?.top ?? visible.minY : visible.minY+2
        let lowerLimit = bottom ? max(screen.minY+2,base-10) : base
        let y = align(min(visible.maxY-64,max(lowerLimit,base+settings.baseline)))
        restingOnDock = shelf != nil
        baseline = NSRect(x:align(left+(span-width)/2), y:y, width:width, height:Double(settings.band))
        world = NSRect(x:baseline.minX,y:y,width:width,height:baseline.height+14)
        usable = visible
        self.screen = screen
        self.scale = scale
        self.id = id
    }
    var viewport: Viewport { Viewport(width:world.width, band:Int(baseline.height)) }
    func fraction(_ point: NSPoint) -> Double { min(1, max(0,(point.x-world.minX)/world.width)) }
    func target(_ tile: Int) -> NSPoint {
        NSPoint(x:world.minX + world.width * World.center(tile), y:world.minY)
    }
    func pad(width: CGFloat, height: CGFloat, shift: Double = 0) -> NSRect {
        let w = min(usable.width,width), h = min(usable.height,height)
        let x = max(usable.minX,min(usable.maxX-w,(world.midX-w/2+shift).rounded()))
        let above = world.maxY+6, below = world.minY-6-h
        let y = above+h <= usable.maxY ? above : max(usable.minY,min(usable.maxY-h,below))
        return NSRect(x:x,y:y,width:w,height:h)
    }
}

@MainActor
final class ClickSurface: NSView {
    var down: ((NSEvent) -> Void)?
    var moved: ((NSEvent) -> Void)?
    var dragged: ((NSEvent) -> Void)?
    var released: ((NSEvent) -> Void)?
    var cancel: (() -> Void)?
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var acceptsFirstResponder: Bool { false }
    override func mouseDown(with event: NSEvent) { down?(event) }
    override func mouseMoved(with event: NSEvent) { moved?(event) }
    override func mouseDragged(with event: NSEvent) { dragged?(event) }
    override func mouseUp(with event: NSEvent) { released?(event) }
    override func rightMouseDown(with event: NSEvent) { cancel?() }
    override func otherMouseDown(with event: NSEvent) { cancel?() }
    override func cancelOperation(_ sender: Any?) { cancel?() }
}

@MainActor
final class Targeting {
    let aim: Aim
    var onMiss: ((Int) -> Void)?
    var onComplete: ((Cast) -> Void)?
    var onCancel: (() -> Void)?
    private let layout: DisplayLayout
    let panel: GlassPanel
    private let surface: ClickSurface
    private var monitor: Any?

    init(spell: Spell, layout: DisplayLayout, now: Double) {
        self.layout = layout
        aim = Aim(spell,x:layout.fraction(NSEvent.mouseLocation),now:now)
        panel = GlassPanel(frame:layout.baseline)
        panel.ignoresMouseEvents = false
        // WindowServer skips perfectly transparent pixels on some displays.
        // Only this armed hit surface has a one-alpha-unit fill.
        panel.backgroundColor = NSColor(white:0.5,alpha:1.0/255)
        panel.acceptsMouseMovedEvents = true
        panel.level = NSWindow.Level(rawValue:NSWindow.Level.floating.rawValue + 2)
        surface = ClickSurface(frame:NSRect(origin:.zero,size:layout.baseline.size))
        panel.contentView = surface
        surface.down = { [weak self] event in self?.begin(event) }
        surface.moved = { [weak self] event in self?.update(event) }
        surface.dragged = { [weak self] event in self?.update(event) }
        surface.released = { [weak self] event in self?.finish(event) }
        surface.cancel = { [weak self] in self?.onCancel?() }
        // No global keys or mouse coordinates are recorded. Outside clicks cancel;
        // only the explicitly armed 20/28/36 pt surface receives drag events.
        monitor = NSEvent.addGlobalMonitorForEvents(matching:[.leftMouseDown,.rightMouseDown,.otherMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.onCancel?() }
        }
        panel.orderFrontRegardless()
    }

    func begin(_ event: NSEvent) {
        let p = event.locationInWindow
        aim.begin(p,x:p.x/surface.bounds.width,option:event.modifierFlags.contains(.option),
                  time:ProcessInfo.processInfo.systemUptime)
        update(event)
    }

    func update(_ event: NSEvent) {
        let p = event.locationInWindow
        let bounds = surface.bounds
        if !aim.move(p,in:bounds,x:p.x/bounds.width,span:bounds.width) { onCancel?() }
    }

    func finish(_ event: NSEvent) {
        guard aim.startTile != nil else { return }
        update(event)
        guard panel.isVisible else { return }
        if let cast = aim.resolve(at:ProcessInfo.processInfo.systemUptime) { onComplete?(cast) }
        else {
            if aim.gesture { onMiss?(aim.tile) }
            onCancel?()
        }
    }

    func check(now: Double, pointer: NSPoint) {
        if now >= aim.expires { onCancel?(); return }
        if aim.entered && !aim.gesture && !layout.baseline.insetBy(dx:-3,dy:-3).contains(pointer) { onCancel?() }
    }

    func dismiss() {
        if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
        panel.ignoresMouseEvents = true
        panel.orderOut(nil)
        panel.close()
    }
}
