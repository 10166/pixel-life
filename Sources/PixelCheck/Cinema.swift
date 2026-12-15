import CoreGraphics
import CoreText
import Foundation
import PixelArt
import WorldCore

/// An in-engine short. Both the close-up and the thin map below it are
/// painted by Strip. No screen recording, pre-rendered sprite sheet or
/// separate animation asset is needed.
struct FilmShot: Sendable {
    let title: String
    let caption: String
    let label: String
    let frames: Int
    let background: Ink
    let light: Bool
    let cue: Era?
    let beat: Double

    init(_ title: String, _ caption: String, _ label: String, _ seconds: Double,
         _ background: Ink, light: Bool = false, cue: Era? = nil, beat: Double = 0) {
        self.title = title
        self.caption = caption
        self.label = label
        self.frames = Int(seconds*Double(Cinema.rate))
        self.background = background
        self.light = light
        self.cue = cue
        self.beat = beat
    }
}

struct Cinema {
    static let width = 1536
    static let height = 864
    static let rate: Int32 = 24
    static let shots = [
        FilmShot("一枚铜铃","起雾时，六个人跟着两声叮当回了家。","游牧营地",5.0,0x19343e,cue:.camp,beat:1.0),
        FilmShot("第一场雨","羊群躲进树下。小满给老树系上了一条红布。","苇湾的春天",5.5,0xc3dad7,light:true),
        FilmShot("谷仓的铃声","领头羊老了。孩子把铃挂上谷仓，麻雀一落就响。","农耕聚落",4.0,0xf4dfb9,light:true,cue:.village,beat:1.0),
        FilmShot("城钟的尾音","铸钟匠把旧铃熔进了城钟。听，还是那两声。","封建王朝",4.5,0x233748,cue:.kingdom,beat:1.1),
        FilmShot("两声汽笛","试车那天，司机听见城钟，也拉了两下汽笛。","蒸汽时代",5.0,0xd1e3e0,light:true,cue:.steam,beat:1.5),
        FilmShot("末班高铁","修表师的孙女把北门站的报站音，调成了旧羊铃的声音。","电气都市",5.0,0x142b3b,cue:.electric,beat:2.4),
        FilmShot("出发的清晨","快线滑过北门。七星台上，最后一块整流罩已合拢。","航天时代",4.5,0xd5e4ee,light:true),
        FilmShot("从轨道捎来的问候","第一颗卫星掠过故乡，接收机里传来两声清脆的羊铃。","卫星入轨",5.5,0x152736,cue:.orbital,beat:3.7),
        FilmShot("星落","灯一盏盏熄灭。河水仍在流。","第一纪的最后一夜",5.0,0x453241),
        FilmShot("第二次仰望","草木往回长，飞鸟和羊群沿着旧河岸回来了。","苇湾复绿",4.0,0xb8d4cd,light:true),
        FilmShot("不落星","一个孩子指向那颗会走的星。它还记得第一枚铜铃。","第二纪 · 游牧营地",6.0,0x142d38,cue:.orbital,beat:1.9)
    ]
    static var frameCount: Int { shots.reduce(0) { $0+$1.frames } }
    private let width = 1920
    private let zoom = 6
    private let emblem = Raster.emblem().image()
    private var close = Strip()
    private var miniature = Strip()
    private var worlds: [World]
    private var after: [World] = []
    private var live: World
    private var shotIndex = -1

    init() {
        let initial = World(seed:1)
        var w = initial
        while w.day < 3 { w.step(override:.clear) }
        w.perform(Cast(.rain,tile:2))
        let spring = w
        while w.era == .camp { w.step(override:.clear) }
        let village = w
        while w.era != .kingdom { w.step(override:.clear) }
        let kingdom = w
        while w.era != .steam { w.step(override:.clear) }
        let steam = w
        while w.era != .electric { w.step(override:.clear) }
        let city = w
        while !w.launchReady { w.step(override:.clear,allowLaunch:false) }
        let pad = w
        w.launch()
        let launch = w
        w.perform(Cast(.meteor,tile:13,held:1.6))
        for _ in 0...600 {
            after.append(w)
            w.step(override:.clear)
        }
        worlds = [initial,spring,village,kingdom,steam,city,pad,launch,launch,after[158],after[600]]
        live = initial
    }

    private mutating func scene(shot i: Int, frame: Int) -> (World,SceneInput,Double) {
        let shot = Self.shots[i]
        let seconds = Double(frame)/Double(Self.rate)
        let p = Double(frame)/Double(shot.frames)
        let glide = (1-cos(p*Double.pi))/2
        // Advance the same fixed-step simulation used on the desktop. Quantize
        // the display sample to the active shot's local time.
        let desired = Int(seconds*(i == 1 ? 14.0 : 5.0))
        if i != shotIndex || live.tick > worlds[i].tick+desired {
            live = worlds[i]
            shotIndex = i
        }
        while live.tick < worlds[i].tick+desired {
            live.step(override:.clear,allowLaunch:false)
        }
        var town = live
        var input = SceneInput(time:seconds)
        var center = 0.5
        var hour = 10.0
        input.showMoon = false
        input.showSun = false
        input.closeUp = true
        input.weather = .clear
        switch i {
        case 0:
            center = 0.308 + 0.018*glide
            hour = 6.1
            input.weather = .mist
            input.vignette = Vignette(0,world:town,time:seconds,preview:true)
        case 1:
            center = World.center(3)+0.005
            hour = 10
            input.ceremony = CeremonyFrame(.ribbon,age:seconds)
            input.spells = [SpellEcho(Cast(.rain,tile:2),at:0)]
        case 2:
            center = World.center(12)-0.008+0.022*glide
            hour = 15.7
            input.vignette = Vignette(0,world:town,time:seconds,preview:true)
        case 3:
            center = World.center(12)+0.041*glide
            hour = 19.8
            input.vignette = Vignette(0,world:town,time:seconds,preview:true)
        case 4:
            let pass = Rail.steam.journey(at:7.0+seconds)
            input.trainTime = 7.0+seconds
            center = 0.29+(pass.center-0.29)*0.58
            hour = 13.8
        case 5:
            input.trainTime = Rail.bullet.stationArrival-2.4+seconds
            center = World.center(14)-0.009*(1-glide)
            hour = 21.8
        case 6:
            let pass = Rail.maglev.journey(at:7.55+seconds)
            input.trainTime = 7.55+seconds
            center = pass.center+0.014*(1-glide)
            hour = 7.2
        case 7:
            center = World.center(World.launchTile) - 0.014*glide
            hour = 22.4
            input.playback = .launch(seconds)
            input.launch = true
        case 8:
            center = World.center(13)
            hour = 22.7
            input.playback = .impact(seconds,13)
            if seconds >= 1.2 {
                let collapse = min(148,Int((seconds-1.2)*18+pow(max(0,seconds-2.5),2)*13))
                town = after[collapse]
            }
        case 9:
            center = World.center(3)+0.017*(1-glide)
            hour = 8.2
            let k = Int(158+440*p)
            town = after[k]
            input.time = 53.3+seconds
        default:
            center = World.center(town.economy.campTile)+0.026-0.009*glide
            hour = 19.15
        }
        input.light = Light(hour:hour-12+24*center)
        if let cue = shot.cue, seconds >= shot.beat && seconds < shot.beat+2.2 {
            let focus: Double
            switch i {
            case 0: focus = town.flock.first?.x ?? center
            case 2: focus = World.center(12)+0.008
            case 3: focus = World.center(12)
            case 4: focus = Rail.steam.journey(at:7+seconds).center+0.031
            case 5: focus = World.center(14)
            default: focus = center
            }
            if i != 7 {
                input.bell = BellPulse(at:focus,age:seconds-shot.beat,orbital:cue == .orbital)
            }
        }
        return (town,input,center)
    }

    mutating func draw(in g: CGContext, shot: Int, frame: Int) {
        let spec = Self.shots[shot]
        let (town,input,center) = scene(shot:shot,frame:frame)
        let size = Self.width/zoom
        let full = close.paint(town,in:Viewport(artWidth:width,sky:22),input:input)
        let origin = Int((Double(width)*center).rounded())-size/2
        let detail = full.crop(origin,0,size,62).image()
        var smallScene = input
        smallScene.closeUp = false
        smallScene.playback = nil
        smallScene.showMoon = true
        smallScene.showSun = true
        let strip = miniature.paint(town,in:Viewport(artWidth:Self.width,sky:21),input:smallScene).image()
        let fg: Ink = spec.light ? 0x193038 : 0xfff5da
        let shade: Ink = spec.light ? 0x304e53 : 0xb9d6d3
        let accent: Ink = spec.light ? 0x126854 : 0x8edde0
        g.interpolationQuality = .none
        g.setShouldAntialias(true)
        g.fillColor(spec.background,x:0,y:0,w:Self.width,h:Self.height)
        g.fillColor(0x0e222c,x:0,y:0,w:Self.width,h:174)
        g.draw(detail,in:CGRect(x:0,y:174,width:Self.width,height:62*zoom))
        g.draw(emblem,in:CGRect(x:65,y:750,width:64,height:64))
        g.write("一寸文明",x:145,y:773,pt:32,ink:fg,font:"PingFangSC-Semibold")
        g.write("P I X E L   L I F E",x:294,y:776,pt:20,ink:shade,font:"Menlo")
        g.write(spec.label,x:1460,y:771,pt:28,ink:accent,font:"PingFangSC-Semibold",right:true)
        let edge = min(frame,spec.frames-frame)
        g.saveGState()
        g.setAlpha(min(1,Double(edge)/6))
        g.write(spec.title,x:74,y:637,pt:78,ink:fg,font:"SongtiSC-Bold")
        g.write(spec.caption,x:78,y:565,pt:33,ink:shade,font:"PingFangSC-Regular")
        g.restoreGState()
        g.draw(strip,in:CGRect(x:0,y:38,width:Self.width,height:61))
        let focus = Int(Double(Self.width)*center)
        let span = size*Self.width/width
        g.setLineWidth(2)
        g.setStrokeColor(CGColor.ink(0x77d2c3))
        g.stroke(CGRect(x:focus-span/2,y:31,width:span,height:76))
        g.write("苇湾",x:66,y:122,pt:22,ink:0x92d2c5,font:"PingFangSC-Medium")
        g.write("·   全景",x:123,y:122,pt:21,ink:0x85a5ac,font:"PingFangSC-Regular")
        g.write(String(format:"%02d  /  %02d",shot+1,Self.shots.count),x:1465,y:122,pt:19,
                ink:0x9db7bd,font:"Menlo",right:true)
        let filled = Int((Double(shot)+Double(frame+1)/Double(spec.frames))*Double(Self.width)/Double(Self.shots.count))
        g.fillColor(0x7dd6bd,x:0,y:0,w:filled,h:4)
    }
}

private extension CGColor {
    static func ink(_ rgb: Ink) -> CGColor {
        CGColor(srgbRed:Double((rgb>>16)&255)/255,green:Double((rgb>>8)&255)/255,
                blue:Double(rgb&255)/255,alpha:1)
    }
}

private extension CGContext {
    func fillColor(_ ink: Ink, x: Int, y: Int, w: Int, h: Int) {
        setFillColor(CGColor.ink(ink))
        fill(CGRect(x:x,y:y,width:w,height:h))
    }
    func write(_ text: String, x: Double, y: Double, pt: Double, ink: Ink, font: String, right: Bool = false) {
        let face = CTFontCreateWithName(font as CFString,pt,nil)
        let attr = NSAttributedString(string:text,attributes:[
            NSAttributedString.Key(kCTFontAttributeName as String):face,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String):CGColor.ink(ink)
        ])
        let line = CTLineCreateWithAttributedString(attr)
        let length = CTLineGetTypographicBounds(line,nil,nil,nil)
        textPosition = CGPoint(x:right ? x-length : x,y:y)
        CTLineDraw(line,self)
    }
}
