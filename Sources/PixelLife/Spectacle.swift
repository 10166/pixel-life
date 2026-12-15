import AppKit
import SpriteKit
import PixelArt
import WorldCore

enum Spectacle: Equatable {
    case launch
    case lightning(Int)
    case meteor(Cast)

    var tile: Int {
        switch self {
        case .launch: World.launchTile
        case .lightning(let i): i
        case .meteor(let cast): cast.end
        }
    }
    var duration: Double {
        switch self { case .launch: 4.8; case .lightning: 0.84; case .meteor: 2.3 }
    }
    var priority: Int {
        switch self { case .launch: 2; case .lightning: 1; case .meteor(let hit): hit.fatal ? 4 : 3 }
    }
}

/// A small SpriteKit surface exists only while an effect is visible. All coordinates
/// are relative to the same ground anchor that the strip uses.
@MainActor
final class Flight {
    let action: Spectacle
    let began: Double
    let panel: GlassPanel
    let scene: SKScene
    private let view: SKView
    private let origin: CGPoint
    private let height: Double
    private let drift: Double
    private let unit: Double
    private var body: SKSpriteNode?
    private var bolt: SKSpriteNode?
    private var fragments: [SKSpriteNode] = []
    private var satellite: SKSpriteNode?
    private var plume: SKSpriteNode?

    init(_ action: Spectacle, start: Double, layout: DisplayLayout, invisible: Bool = false,
         strike: LightningAnchor? = nil) {
        self.action = action
        began = start
        var anchor = layout.target(action.tile)
        if case .lightning = action, let strike {
            anchor.x = layout.world.minX + strike.fraction*layout.world.width
            anchor.y += max(0,Double(strike.y)*layout.baseline.height/40-5)
        }
        let available = layout.usable.maxY - anchor.y
        let rise: Double
        let travel: Double
        let margin: Double
        switch action {
        case .launch:
            rise = max(1,min(available*0.67, available-50))
            travel = min(layout.world.width*0.28, available*0.48)
            margin = 52
        case .lightning:
            rise = min(136,available*0.48)
            travel = 0
            margin = 37
        case .meteor(let cast):
            rise = min(available*(cast.fatal ? 0.8 : 0.31), available-48)
            travel = min(layout.world.width*0.31, rise*0.68)
            margin = cast.fatal ? 166 : 74
        }
        let direction = anchor.x >= layout.world.midX ? -1.0 : 1.0
        drift = travel*direction
        height = rise
        // Keep the panel pinned to the desktop baseline. A raised rod shifts
        // the lightning node inside it, without raising the bottom of the window.
        let lift = anchor.y-layout.world.minY
        let bounds = NSRect(x:anchor.x + min(0,drift)-margin,y:layout.world.minY,
                            width:abs(drift)+margin*2,height:rise+45+lift).integral.intersection(layout.effectBounds)
        origin = CGPoint(x:anchor.x-bounds.minX, y:anchor.y-bounds.minY)
        unit = layout.baseline.height/40
        panel = GlassPanel(frame:bounds)
        if invisible { panel.alphaValue = 0 }
        panel.level = NSWindow.Level(rawValue:NSWindow.Level.floating.rawValue+1)
        scene = SKScene(size:bounds.size)
        scene.backgroundColor = .clear
        scene.scaleMode = .resizeFill
        view = SKView(frame:NSRect(origin:.zero,size:bounds.size))
        view.allowsTransparency = true
        view.preferredFramesPerSecond = 30
        view.ignoresSiblingOrder = true
        view.shouldCullNonVisibleNodes = true
        panel.contentView = view
        prepare()
        update(at:start)
        view.presentScene(scene)
        panel.orderFrontRegardless()
    }

    private func sprite(_ art: Raster, scale: Double, layer: Double) -> SKSpriteNode {
        let texture = SKTexture(cgImage:art.image())
        texture.filteringMode = .nearest
        let node = SKSpriteNode(texture:texture,size:CGSize(width:Double(art.width)*scale,height:Double(art.height)*scale))
        node.zPosition = layer
        scene.addChild(node)
        return node
    }

    private func particle(_ color: NSColor, depth: Double) -> SKSpriteNode {
        let node = SKSpriteNode(color:color,size:CGSize(width:2,height:2))
        node.zPosition = depth
        scene.addChild(node)
        return node
    }

    private func prepare() {
        switch action {
        case .lightning(let target):
            var rng = Dice(seed:UInt64(target+13))
            var flash = Raster(width:67,height:Int(height))
            let top = flash.height-10
            var x = 33, y = 5
            while y < top {
                let u = y+19 >= top ? 33 : 24+rng.pick(18)
                let v = min(top,y + 6+rng.pick(11))
                for offset in [-2,-1,1,2] { flash.line(x+offset,y,u+offset,v,0x6d8cd3) }
                flash.line(x,y,u,v,0xf7ffff)
                flash.line(x+1,y,u+1,v,0xc5edff)
                if rng.pick(3) == 0 {
                    let dx = x < 33 ? -1 : 1
                    flash.line(u,v,u+dx*12,v-6,0xd5ecff)
                    flash.line(u+dx*12,v-6,u+dx*16,v-17,0x96bbf9)
                }
                x = u; y = v
            }
            bolt = sprite(flash,scale:1,layer:2)
            bolt?.position = CGPoint(x:origin.x,y:origin.y+height/2)
            var cloud = Raster(width:54,height:23)
            for (u,v,r) in [(10,8,7),(20,12,9),(32,10,9),(43,7,6)] {
                cloud.circle(u,v,r,0x344263)
                cloud.circle(u-1,v+1,r-2,0x7b90ad)
                cloud.rect(u-3,v+r-2,5,1,0xc1d5e6)
            }
            cloud.rect(7,1,37,7,0x46557b)
            cloud.rect(11,1,29,1,0x98c3ec)
            body = sprite(cloud,scale:1,layer:3)
            body?.position = CGPoint(x:origin.x,y:origin.y+height)
        case .launch:
            body = sprite(.rocket,scale:unit,layer:4)
            body?.anchorPoint = CGPoint(x:0.5,y:0)
            var flame = Raster(width:9,height:18)
            for i in 0..<18 {
                let w = 1 + i/5
                flame.rect(4-w,i,2*w+1,1,0xff6c2b)
                flame.rect(5-w,i,2*w-1,1,i<10 ? 0xffb63e : 0xffffab)
            }
            plume = sprite(flame,scale:unit,layer:3)
            plume?.anchorPoint = CGPoint(x:0.5,y:1)
            var metal = Raster(width:36,height:14)
            for u in [0,24] {
                metal.box(u,3,12,8,0x33519f,0x152349)
                for i in [3,6,9] { metal.rect(u+i,4,1,6,0x70bdee) }
                metal.rect(u+1,7,10,1,0x588cdb)
            }
            metal.rect(11,6,14,2,0xa5bbd4)
            metal.box(14,1,8,12,0xf5c46c,0x354263)
            metal.rect(15,9,5,2,0xffedd0)
            satellite = sprite(metal,scale:1,layer:5)
        case .meteor:
            var art = Raster(width:27,height:27)
            for (radius, color) in [(13,Ink(0xff722f)),(11,0xffc14a),(9,0xfff3a9),(7,0x75394a),(5,0x432a41)] {
                art.circle(13,13,radius,color)
            }
            art.blob(10,15,3,2,0x9d4850)
            art.blob(15,10,2,2,0x6b3343)
            body = sprite(art,scale:1,layer:4)
        }
        let count = action.priority == 1 ? 12 : 48
        for i in 0..<count {
            let cold = action == .launch || action.priority == 1
            let tint: NSColor
            if cold {
                tint = NSColor(srgbRed:0.76+Double(i%4)*0.07,green:0.89,blue:1,alpha:1)
            } else {
                tint = NSColor(srgbRed:1,green:0.34+Double(i%5)*0.12,blue:0.18,alpha:1)
            }
            fragments.append(particle(tint,depth:1))
        }
    }

    private func trajectory(_ u: Double) -> CGPoint {
        let t = min(1,max(0,u))
        return CGPoint(x:origin.x+drift*pow(t,3.7), y:origin.y+10*unit+height*(t*t*(2-t)))
    }

    func update(at now: Double) {
        let elapsed = max(0,now-began)
        switch action {
        case .lightning:
            body?.alpha = min(1,elapsed*15) * min(1,max(0,(0.84-elapsed)*3.8))
            bolt?.isHidden = elapsed < 0.065 || elapsed > 0.54 || (elapsed > 0.22 && elapsed < 0.29)
            bolt?.alpha = elapsed < 0.34 ? 1 : max(0,(0.54-elapsed)*5)
            scatter(time:elapsed-0.09, extent:26, lifetime:0.59)
        case .launch:
            let t = (elapsed - 0.63) / 2.98
            let p = trajectory(t)
            let q = trajectory(min(1,t+0.01))
            let angle = -atan2(q.x-p.x, max(0.5,q.y-p.y))
            body?.position = p
            body?.zRotation = angle
            body?.isHidden = t >= 0.996
            plume?.position = p
            plume?.zRotation = angle
            plume?.yScale = 0.9+0.25*sin(elapsed*31)
            plume?.isHidden = t < -0.04 || t > 0.94
            satellite?.position = p
            satellite?.isHidden = t < 0.996
            satellite?.xScale = min(1,0.24+max(0,t-1)*4)
            satellite?.alpha = max(0,min(1,(4.8-elapsed)*2.5))
            for (i,node) in fragments.enumerated() {
                let age = Double(i)/48
                let past = t-age*0.31
                if elapsed < 1.6 && i > 21 {
                    let f = elapsed*0.86+age*0.6
                    let sg = i%2 == 0 ? 1.0 : -1.0
                    node.position = CGPoint(x:origin.x+sg*f*Double(8+i%27),y:origin.y+f*Double(2+i%13))
                    node.setScale(1+f*Double(2+i%4))
                    node.alpha = max(0,0.92-f*0.65)
                } else {
                    let xy = trajectory(past)
                    node.position = CGPoint(x:xy.x+sin(Double(i))*age*9,y:xy.y)
                    node.alpha = past > 0 && past < 0.95 ? (1-age)*0.76 : 0
                    node.setScale(0.9+age*3)
                }
            }
        case .meteor(let cast):
            let t = min(1,elapsed/1.2)
            let u = 1-t*t
            let scale = cast.fatal ? 1.18 : 0.56
            body?.position = CGPoint(x:origin.x+drift*u,y:origin.y+height*u+4*unit)
            body?.setScale(scale*(0.2+0.8*t*t))
            body?.zRotation = -t*5
            body?.isHidden = elapsed >= 1.2
            if elapsed < 1.2 {
                for (i,node) in fragments.enumerated() {
                    let f = Double(i)/48
                    let p = u+f*min(0.23,140/height)
                    node.position = CGPoint(x:origin.x+drift*p+sin(Double(i)*7)*f*12,y:origin.y+height*p)
                    node.alpha = p < 1 ? (1-f) : 0
                    node.setScale(scale*(2+6*t)*(1-f))
                }
            } else { scatter(time:elapsed-1.2, extent:cast.fatal ? 151 : 61, lifetime:1.08) }
        }
    }

    private func scatter(time: Double, extent: Double, lifetime: Double) {
        let progress = time / lifetime
        for (i,node) in fragments.enumerated() {
            let f = Double((i*37)%47)/47
            let u = progress*(1+f*0.66)
            let sign = i%2 == 0 ? 1.0 : -1.0
            let y = (i%5 == 0 ? 0 : extent*(0.45+f)*u*(1-u))
            node.position = CGPoint(x:origin.x+sign*extent*(1-0.6*f)*u,y:origin.y+5+y)
            node.alpha = (u > 0 && u < 1) ? min(1,(1-u)*3) : 0
            node.setScale(0.6+1.8*f)
        }
    }

    /// Diagnostic rendering reads this app's own node tree only. It does not
    /// capture the desktop, depend on screen-recording access, or synthesize input.
    var strikePoint: CGPoint {
        CGPoint(x:panel.frame.minX+origin.x,y:panel.frame.minY+origin.y+5)
    }

    func snapshot() -> CGImage? {
        view.texture(from:scene,crop:CGRect(origin:.zero,size:scene.size))?.cgImage()
    }

    func dismiss() {
        view.isPaused = true
        scene.removeAllChildren()
        view.presentScene(nil)
        panel.orderOut(nil)
        panel.contentView = nil
        panel.close()
    }
}
