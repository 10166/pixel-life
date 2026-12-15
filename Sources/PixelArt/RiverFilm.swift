import CoreGraphics
import CoreText
import Foundation
import WorldCore

/// An illustrated edition of one player's chronicle. The film is drawn in
/// its own coordinate system, never by capturing a screen or moving a window.
public struct RiverFilm: PixelMovie {
    public let sceneLengths: [Int]
    private let story: RiverStory
    private let archive: World
    private let stamp: CGImage
    private var stage: Retelling?
    private var lastIndex = -1
    private var canvas = Strip()
    private let map = Viewport(artWidth:2280,sky:38)

    public init(_ act: RiverStory, archive: World) {
        self.story = act
        self.archive = archive
        sceneLengths = act.pages.map { Int(($0.duration*Double(FilmEncoder.rate)).rounded()) }
        stamp = Raster.keepsake(act.act.mark).image()
    }

    public func pcm() -> [Int16] {
        var track = FilmSound(frames:sceneLengths.reduce(0,+))
        let melody: [Int]
        switch story.act {
        case .rain: melody = [62,69,71,74,69,66,64,69]
        case .lightning: melody = [59,66,62,69,66,73,71,66]
        case .stars: melody = [64,71,76,78,71,76,69,66]
        }
        var time = 0.0
        for (i,page) in story.pages.enumerated() {
            let event = page.entry
            let span = Double(sceneLengths[i])/Double(FilmEncoder.rate)
            defer { time += span }
            if event.kind == .extinction {
                track.place(Score.spell(.wind),at:time+0.28,volume:1.0)
                if let cause = event.calamity {
                    if cause == .flood { track.place(Score.spell(.rain),at:time+1.2,volume:0.86) }
                    for (k,pitch) in [55,50,43,38].enumerated() {
                        track.note(pitch,at:time+1.17+Double(k)*0.42,duration:2.44,gain:0.08,held:true)
                    }
                } else { track.place(Score.spell(.meteor),at:time+1.2,volume:0.96) }
                for (index,delay) in [8.25,9.5,11.0,11.75].enumerated() {
                    track.note(melody[index],at:time+delay,duration:2.7,gain:0.04,held:false)
                }
                continue
            }
            if let spell = event.cast?.spell { track.place(Score.spell(spell),at:time+0.06,volume:0.88) }
            if event.ceremony == .grid && event.cast == nil { track.place(Score.spell(.bolt),at:time+0.1,volume:0.75) }
            if event.kind == .launch {
                track.place(Score.spell(.wind),at:time+0.6,volume:0.95)
                track.place(Score.spell(.wind),at:time+1.15,volume:0.75)
            }
            let gap: Double = switch event.ceremony {
            case .firstStar: 2.2
            case .reception: 2.05
            case .grid: 1.2
            case .ribbon: 3.75
            default: event.kind == .launch ? 3.72 : (event.meeting == .star ? 4.65 : 0.64)
            }
            let oldVoice = event.kind == .signal || event.ceremony == .firstStar || event.meeting == .star
            let wind = oldVoice && (archive.firstSignalWind == true)
            if oldVoice || event.kind == .launch || event.kind == .origin || event.kind == .era || event.ceremony != nil {
                track.place(Score.chime(oldVoice ? .orbital : event.era,alternative:wind),at:time+gap,volume:0.8)
            }
            let base = melody[(i*2)%8]-24
            track.note(base,at:time,duration:span+0.38,gain:0.042,held:true)
            track.note(base+7,at:time+0.2,duration:span+0.1,gain:0.022,held:true)
            for j in 0..<8 {
                let sec = Double(j)*span/8+0.05
                if abs(sec-gap)<0.54 { continue }
                let pitch = melody[(i*2+j)%8] - (j%3 == 0 ? 12 : 0)
                track.note(pitch,at:time+sec,duration:2.36,gain:j%3 == 0 ? 0.067 : 0.043,held:false)
            }
        }
        return track.pcm()
    }

    public mutating func draw(in g: CGContext,shot: Int,frame: Int) {
        guard story.pages.indices.contains(shot) else { return }
        let part = story.pages[shot],e = part.entry
        if lastIndex != shot {
            stage = Retelling(e,in:archive,width:map.width)
            lastIndex = shot
        }
        guard let center = stage?.center else { return }
        let time = Double(frame)/Double(FilmEncoder.rate)
        guard let (town,scene) = stage?.frame(at:time,in:archive,width:map.width) else { return }
        let lens = LensProjection(width:map.width,points:1536,center:center,zoom:6)
        let picture = canvas.paintLens(town,in:map,input:scene,camera:lens)
        let clip = scene.light.daylight(at:center)
        let bright = clip > 0.36 && e.kind != .extinction
        let paper: Ink = 0xf9f5e9, ink: Ink = 0x19383e
        let sky: Ink
        if !bright {
            sky = (e.kind == .extinction && time > 1.2) ? 0x282c3d : 0x122d3d
        } else {
            switch scene.weather ?? town.weather {
            case .rain,.storm: sky = 0xb7d6d3
            case .mist,.snow: sky = 0xd1e2de
            default: sky = e.era >= .electric ? 0xc8dee7 : 0xf1dfb9
            }
        }
        let title: Ink = bright ? ink : 0xfff6e3
        let accent: Ink = bright ? 0x236355 : 0x8adfca
        g.interpolationQuality = .none
        g.setShouldAntialias(true)
        g.paintRect(sky,x:0,y:0,w:1536,h:864)
        if !bright && e.kind != .launch {
            for j in 0..<36 {
                let n = fleck(j*79+15)
                let x = 38+n%1452, y = 492+fleck(n%3411)%197
                if (frame/24+j)%4 == 1 {
                    g.paintRect(0x90ced8,x:x,y:y,w:3,h:3)
                } else {
                    g.paintRect(0x517682,x:x,y:y,w:3,h:3)
                }
            }
        }
        // An integral six physical pixels per source pixel. The one-column
        // margin from LensProjection is clipped, just as it is in the lens.
        let y = 244
        g.draw(picture.image(),in:CGRect(x:lens.layerX,y:Double(y),width:Double(picture.width*6),height:Double(picture.height*6)))
        g.draw(stamp,in:CGRect(x:61,y:735,width:96,height:80))
        g.letter(story.act.name,x:177,y:750,size:54,color:title,face:"SongtiSC-Bold")
        g.letter("第 \(e.epoch) 纪　·　第 \(e.day) 日",x:1464,y:775,size:30,color:title,right:true)
        let mark = archive.captured(e) ? "" : "时代复原　/　"
        g.letter(mark + town.title + "　·　" + archive.name(at:e),x:1464,y:730,size:24,color:accent,right:true)
        g.paintRect(paper,x:0,y:0,w:1536,h:y)
        g.paintRect(0xd6cdb6,x:1250,y:52,w:2,h:146)
        g.letter(part.heading,x:70,y:162,size:46,color:ink,face:"SongtiSC-Bold")
        g.caption(e.text,x:73,y:100,width:1138,color:0x284b50)
        g.letter("一寸文明",x:1324,y:141,size:32,color:ink,face:"SongtiSC-Bold")
        g.letter("PIXEL LIFE",x:1324,y:107,size:19,color:0x508077,face:"Menlo")
        g.letter(String(format:"%02d / %02d",shot+1,story.pages.count),x:1324,y:61,
                 size:22,color:0x32665c,face:"Menlo")
        let all = sceneLengths.reduce(0,+)
        let grain = sceneLengths.prefix(shot).reduce(0,+)+frame+1
        g.paintRect(0xdde0cf,x:0,y:0,w:1536,h:7)
        g.paintRect(0x25836e,x:0,y:0,w:1536*grain/all,h:7)
        var cursor = 0
        for count in sceneLengths.dropLast() {
            cursor += count
            g.paintRect(paper,x:1536*cursor/all,y:0,w:5,h:7)
        }
    }
}

private extension CGContext {
    static func tone(_ c: Ink) -> CGColor {
        CGColor(srgbRed:Double(c >> 16 & 255)/255,green:Double(c >> 8 & 255)/255,
                blue:Double(c & 255)/255,alpha:1)
    }
    func paintRect(_ c: Ink,x: Int,y: Int,w: Int,h: Int) {
        setFillColor(Self.tone(c))
        fill(CGRect(x:x,y:y,width:w,height:h))
    }

    func letters(_ text: String,size: Double,color: Ink,face: String) -> NSAttributedString {
        NSAttributedString(string:text,attributes:[
            NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName(face as CFString,size,nil),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String):Self.tone(color)
        ])
    }

    func letter(_ text: String,x: Double,y: Double,size: Double,color: Ink,
                face: String = "PingFangSC-Semibold",right: Bool = false) {
        let line = CTLineCreateWithAttributedString(letters(text,size:size,color:color,face:face))
        let wide = CTLineGetTypographicBounds(line,nil,nil,nil)
        textPosition = CGPoint(x:right ? x-wide : x,y:y)
        CTLineDraw(line,self)
    }

    func caption(_ text: String,x: Double,y: Double,width: Double,color: Ink) {
        for size in [32.0,30,28,25,22] {
            let rich = letters(text,size:size,color:color,face:"PingFangSC-Regular")
            let setter = CTTypesetterCreateWithAttributedString(rich)
            var offset = 0
            var lines: [CTLine] = []
            while offset < rich.length && lines.count < 3 {
                let length = CTTypesetterSuggestLineBreak(setter,offset,width)
                guard length>0 else { break }
                lines.append(CTTypesetterCreateLine(setter,CFRange(location:offset,length:length)))
                offset += length
            }
            if lines.count > 2 && size > 25 { continue }
            if offset < rich.length && size > 22 { continue }
            for (i,line) in lines.enumerated() {
                textPosition = CGPoint(x:x,y:y-Double(i)*(size+10))
                CTLineDraw(line,self)
            }
            break
        }
    }
}
