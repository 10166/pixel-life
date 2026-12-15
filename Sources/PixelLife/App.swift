import AppKit
import PixelArt
import WorldCore

@main
enum PixelLifeApp {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = Host()
        do {
            if delegate.options.launchCheck {
                delegate.storeHealthy = false
            } else {
                delegate.lease = try WriterLease(delegate.library.folder)
            }
        } catch WriterLease.Issue.busy {
            FileHandle.standardError.write(Data("一寸文明已经在使用这份存档，请从菜单栏的小屋进入。\n".utf8))
            if delegate.options.has("probe") { exit(75) }
            return
        } catch {
            delegate.storeHealthy = false
            delegate.caution = "无法锁定存档，已进入只读模式。\(error.localizedDescription)"
        }
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class GlassPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(frame: NSRect) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        level = .floating
        backgroundColor = .clear
        isOpaque = false
        colorSpace = .sRGB
        hasShadow = false
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        isRestorable = false
        collectionBehavior = [.canJoinAllSpaces, .ignoresCycle, .fullScreenNone, .stationary]
        animationBehavior = .none
        isExcludedFromWindowsMenu = true
        isMovable = false
    }
}

@MainActor
final class GroundView: NSView {
    override var isOpaque: Bool { false }
    private let pixels = CALayer()
    private let frames = FrameSurfaces()
    private let lights = (0..<4).map { _ in CALayer() }
    private var last: [Orb?] = [nil, nil]
    private var priorBounds = NSRect.zero
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        pixels.magnificationFilter = .nearest
        pixels.minificationFilter = .nearest
        pixels.contentsGravity = .resize
        layer?.addSublayer(pixels)
        layer?.masksToBounds = true
        for light in lights {
            light.magnificationFilter = .nearest
            light.minificationFilter = .nearest
            layer?.addSublayer(light)
        }
    }
    required init?(coder: NSCoder) { nil }

    func draw(_ bitmap: Raster, view: Viewport, input: SceneInput, weather: Weather, emphasizeEdges: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let height = bounds.height-14
        let unit = height/Double(view.band)
        pixels.frame = CGRect(x:0,y:0,width:bounds.width,height:height)
        if emphasizeEdges {
            let scale = window?.backingScaleFactor ?? 2
            frames.publishEnhanced(bitmap,width:Int((bounds.width*scale).rounded()),
                                   height:Int((height*scale).rounded()),to:pixels)
        } else {
            frames.publish(bitmap,to:pixels)
        }
        for i in 0..<2 {
            let show = i == 0 ? input.showSun : input.showMoon
            let orb = Orb(sun:i == 0,view:view,light:input.light,weather:weather)
            let a = lights[2*i], b = lights[2*i+1]
            if !show { a.isHidden = true; b.isHidden = true; last[i] = nil; continue }
            if orb == last[i] && priorBounds == bounds { continue }
            if last[i]?.radius != orb.radius || last[i]?.dimmed != orb.dimmed {
                let bitmap = orb.image().image(display:true)
                a.contents = bitmap
                b.contents = bitmap
            }
            let side = Double(orb.size)*unit
            let scale = window?.backingScaleFactor ?? 2
            let x = (Double(orb.x-orb.size/2) * unit * scale).rounded()/scale
            let y = height + (Double(orb.y-orb.size/2) * unit * scale).rounded()/scale
            a.frame = CGRect(x:x,y:y,width:side,height:side)
            a.isHidden = false
            b.isHidden = x >= 0 && x + side <= bounds.width
            b.frame = a.frame.offsetBy(dx:x < 0 ? bounds.width : -bounds.width,dy:0)
            last[i] = orb
        }
        priorBounds = bounds
        CATransaction.commit()
    }
}
