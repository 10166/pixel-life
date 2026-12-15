import AppKit
import WorldCore
import PixelArt
import UniformTypeIdentifiers

@MainActor
enum Postcard {
    struct Comparison {
        let world: World
        let scene: SceneInput
        let exact: Bool
    }

    static func png(world: World, scene: SceneInput, center: Double, quote: String,
                    item: Keepsake? = nil, find: Find? = nil, bird: Int? = nil,
                    present: Comparison? = nil, heading: String? = nil, imprint: String? = nil,
                    illustration: Bool = false, receiver: Int? = nil) -> Data? {
        let size = CGSize(width:1600,height:940)
        guard let paper = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:Int(size.width),pixelsHigh:Int(size.height),
            bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0),
              let context = NSGraphicsContext(bitmapImageRep:paper) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        defer { NSGraphicsContext.restoreGraphicsState() }
        let g = context.cgContext
        g.interpolationQuality = .none
        func color(_ n: UInt32) -> NSColor {
            NSColor(srgbRed:Double((n >> 16)&255)/255,green:Double((n >> 8)&255)/255,blue:Double(n&255)/255,alpha:1)
        }
        func fill(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ c:UInt32) {
            g.setFillColor(color(c).cgColor)
            g.fill(CGRect(x:x,y:y,width:w,height:h))
        }
        func text(_ string:String, _ x:Double,_ y:Double,_ w:Double,_ h:Double,_ pt:Double,_ c:UInt32,
                  bold:Bool = false, mono:Bool = false) {
            let font: NSFont = mono ? .monospacedSystemFont(ofSize:pt,weight:.medium) :
                .systemFont(ofSize:pt,weight:bold ? .semibold : .regular)
            let style = NSMutableParagraphStyle()
            style.lineSpacing = 9
            style.lineBreakMode = h >= 140 ? .byWordWrapping : .byTruncatingTail
            NSString(string:string).draw(with:NSRect(x:x,y:y,width:w,height:h),
                                          options:[.usesLineFragmentOrigin,.truncatesLastVisibleLine],
                                          attributes:[.font:font,.foregroundColor:color(c),.paragraphStyle:style])
        }
        if let signal = world.listening, present == nil {
            var city = LastLightCinema()
            let photo = city.frame(signal,time:scene.time,fraction:scene.radioFraction,
                                   center:receiver,reduced:scene.reduced)
            fill(0,0,1600,940,0x102021)
            let day = signal.ending == nil ? 1096 : 1097
            text("余 灯   /   "+signal.region.locality,54,815,840,83,48,0xffe9bc,bold:true)
            text("北门 07    ·    断电第 \(day) 天",1056,821,520,65,30,0xffc87c)
            g.draw(photo.image(),in:CGRect(x:53,y:275,width:1494,height:518))
            fill(53,267,1494,4,0xf2b461)
            text(heading ?? signal.title,55,173,1460,73,43,0xfff0cf,bold:true)
            text(heading == nil ? signal.detail : quote,55,57,1460,106,29,0xc2dac8)
            text("一 寸 文 明      /      P I X E L   L I F E",56,15,1490,48,19,0x92aea1,bold:true)
            g.flush()
            return paper.representation(using:.png,properties:[:])
        }
        fill(0,0,1600,940,0xf9f5e9)
        if let present {
            let tileID = World.tile(at:center)
            let today = present.world.tiles[tileID].name, original = world.tiles[tileID].name
            let title = today == original ? original + "的今昔" : "从" + original + "到" + today
            text(title,58,819,1088,92,60,0x1c3d43,bold:true)
            text("P I X E L   L I F E   /   " + String(format:"%02d",tileID+1),
                 1083,833,480,50,25,0x46706b,mono:true)
            // Two complete views, rather than two halves of a station. The
            // same crop coordinates and light apply to both eras.
            let map = Viewport(artWidth:1860,sky:0)
            let left = min(map.width-379,max(0,Int(Double(map.width)*center)-189))
            for row in 0...1 {
                let past = row == 0
                let settlement = past ? world : present.world
                var view = past ? scene : present.scene
                view.closeUp = true
                view.reduced = scene.reduced
                view.playback = nil
                view.launch = false
                view.showSun = false
                view.showMoon = false
                view.light = scene.light
                view.highlight = nil
                view.stroke = []
                let name = past ? (present.exact ? "往日" : "时代复原") : "今天"
                let floor = past ? 464.0 : 114.0
                let accent: UInt32 = past ? 0x87dcc9 : 0xffc46d
                fill(42,floor,1516,340,past ? 0x1b3542 : 0x102833)
                let place = settlement.tiles[tileID]
                let date = "\(name)　/　第 \(settlement.epoch) 纪 · 第 \(settlement.day) 日"
                text(date,82,floor+247,1100,55,31,accent,bold:true)
                text(settlement.title + "　·　" + place.name,84,floor+192,1100,52,27,0xfff7e3)
                let orb = Orb(sun:view.light.daylight(at:center)>0.35,view:map,light:view.light,
                              weather:view.weather ?? settlement.weather)
                g.draw(orb.image().image(),in:CGRect(x:1372,y:floor+191,width:104,height:104))
                var renderer = Strip()
                let picture = renderer.paint(settlement,in:map,input:view).slice(left..<(left+379))
                g.draw(picture.image(),in:CGRect(x:42,y:floor+4,width:1516,height:160))
                fill(42,floor,1516,4,accent)
            }
            text("一寸文明　·　苇湾的两次留影",60,34,900,52,29,0x2d5f5a,bold:true)
            text("同一地点　 /　 同一时刻的光",1112,34,442,48,27,0x5d746e)
            g.flush()
            return paper.representation(using:.png,properties:[:])
        }
        fill(42,324,1516,574,0x172f39)
        fill(42,322,1516,4,0xf7ba64)
        var caption = "第 \(world.epoch) 纪   /   第 \(world.day) 日   /   " + world.title + "   /   " + world.homeland.locality
        if illustration { caption = "故事插图   /   " + world.title }
        if item != nil {
            caption = find.map { "苇湾旧物   /   第 \($0.relic.epoch + 1) 纪在" + $0.place + "寻回" }
                ?? "苇湾旧物   /   图录预览"
        }
        let v = Viewport(width:800,band:20)
        let street = StreetLayout(world,width:v.width,selected:scene.resident,animal:scene.animal,
                                  ceremony:scene.ceremony,reduced:scene.reduced,music:scene.music,meeting:scene.meeting)
        var camera = center
        var title = heading ?? item?.name ?? "苇 湾"
        var stamp = Raster.person(era:world.era,pose:.looking,phase:1,job:.sheep,variant:1,close:true,homeland:world.homeland)
        var creditLine = imprint
        if scene.launch {
            stamp = Raster.rocket
        } else if let meeting = scene.meeting, let id = meeting.actor(in:world),world.people.indices.contains(id) {
            let p = world.people[id]
            stamp = Raster.person(era:world.era,pose:.looking,phase:1,job:.watch,variant:id,
                                  child:p.child,close:true,stage:p.stage,homeland:world.homeland)
        } else if let story = scene.vignette,let token = Keepsake.allCases.first(where:{ $0.tale?.id == story.id }) {
            stamp = Raster.keepsake(token)
        }
        if let id = scene.resident, world.people.indices.contains(id) {
            let p = world.people[id]
            title = p.name
            camera = Double(street.people[id])/Double(v.width)
            stamp = Raster.person(era:world.era,pose:.idle,phase:1,job:p.job,variant:id,
                                  child:p.child,close:true,stage:p.stage,homeland:world.homeland)
            creditLine = "苇湾手艺簿   /   " + p.craft + "   /   第 " + String(p.generation) + " 代"
        } else if let animal = scene.animal, let position = street.position(of:animal) {
            title = world.name(of:animal)
            camera = Double(position)/Double(v.width)
            switch animal {
            case .dog:
                stamp = Raster.dog(coat:world.dog?.coat ?? 0,phase:1,running:false,sitting:true,attentive:true)
            case .sheep(let index): stamp = Raster.sheep(phase:1,bell:index == 0 && world.era == .camp)
            }
            creditLine = "苇湾牧场   /   " + (animal == .dog ? "牧羊犬" : "羊群")
        } else if let bird, let flight = BirdFlight.position(bird,world:world,scene:scene,width:v.width) {
            title = flight.kind.rawValue
            camera = min(1,max(0,Double(flight.x)/Double(v.width)))
            stamp = Raster(width:22,height:18)
            stamp.bird(BirdFlight(kind:flight.kind,x:11,y:9,stroke:0,east:flight.east),close:true)
            creditLine = "苇湾飞鸟   /   " + (flight.east ? "向东飞" : "向西飞")
        }
        let titleSize = max(42,min(78,945.0/Double(max(1,title.count))))
        text(title,96,726,970,120,titleSize,0xfff4d7,bold:true)
        text(caption,101,675,1090,50,30,0x8fd7c6)
        text("P I X E L    L I F E     /     " + String(format:"%02d",(item?.rawValue ?? world.era.rawValue)+1),
             100,602,900,45,23,0xe1b574,mono:true)

        var renderer = Strip()
        var input = scene
        input.street = street
        input.closeUp = true
        input.highlight = nil
        input.showSun = false
        input.showMoon = false
        let image = renderer.paint(world,in:v,input:input)
        let left = min(image.width - 379,max(0,Int(Double(image.width)*camera)-189))
        if let detail = image.image().cropping(to:CGRect(x:left,y:0,width:379,height:image.height)) {
            g.draw(detail,in:CGRect(x:42,y:328,width:1516,height:Double(image.height)*4))
        }
        if let item {
            g.draw(Raster.keepsake(item).image(),in:CGRect(x:1196,y:627,width:264,height:216))
        } else {
            let sun = Orb(sun:scene.light.daylight(at:camera)>0.35,view:v,light:scene.light,weather:scene.weather ?? world.weather)
            g.draw(sun.image().image(),in:CGRect(x:1252,y:657,width:143,height:143))
        }
        for i in 0..<22 {
            let x = Double(670+i*293%825), y = Double(567+i*107%272)
            if item == nil {
                if x>1225 && x<1400 && y>640 { continue }
            } else if (x > 1170 && x < 1480 && y > 602) || (x < 835 && y > 590) { continue }
            fill(x,y,4,4,i%4 == 0 ? 0xf5cf8b : 0x66878a)
            if i%6 == 0 { fill(x-4,y,12,3,0xf3ca8b); fill(x,y-4,3,12,0xf3ca8b) }
        }
        let lettering: Double = quote.count > 104 ? 24 : (quote.count > 85 ? 29 : 33)
        text(quote,94,102,1090,163,lettering,0x243c42,bold:true)
        let credit = creditLine ?? item.map { $0.tale.map { "旧物图录   /   《" + $0.title + "》" } ?? "苇湾的旧物图录" }
            ?? ("来自" + world.tiles[World.tile(at:camera)].name + "的明信片")
        text("一寸文明   ·   " + credit,96,45,1100,41,23,0x5c7d78)
        fill(1241,72,2,185,0xd6d0be)
        fill(1312,90,154,154,0xe7ddc8)
        fill(1321,99,136,136,0xf9f5e9)
        let scale = 130 / max(stamp.width,stamp.height)
        let sw = stamp.width*scale, sh = stamp.height*scale
        g.draw(stamp.illuminated().image(),in:CGRect(x:1389-sw/2,y:167-sh/2,width:sw,height:sh))
        g.flush()
        return paper.representation(using:.png,properties:[:])
    }
}

extension Host {
    func comparisonPostcard() -> Data? {
        guard section == .journal, comparing, let past = memoryFrame(), let entry = currentEntry else { return nil }
        let today = Postcard.Comparison(world:world,scene:presentDayScene(input,matching:past.1),exact:world.captured(entry))
        return Postcard.png(world:past.0,scene:past.1,center:previewCamera,quote:entry.text,present:today)
    }

    func keepsakePostcard(_ item: Keepsake) -> Data? {
        let find = world.find(item)
        let record = find.flatMap { record in world.journal.first { $0.id == record.event } }
        let epoch = find == nil ? item.origin ?? .camp : Era.camp
        let snapshot = record.map { world.recalling($0) } ??
            World.showcase(epoch,seed:world.seed,route:world.route == .pasture ? .pasture : .fields)
        let x = World.center(find?.relic.tile ?? item.tale?.location(in:snapshot,changed:false) ?? snapshot.economy.campTile)
        let daylight = Light(hour:16-12+24*x)
        return Postcard.png(world:snapshot,scene:SceneInput(time:2.75,light:daylight),
                            center:x,quote:item.trace,item:item,find:find)
    }

    func memoryPostcard() -> Data? {
        guard let (snapshot,scene) = memoryFrame() else { return nil }
        let title: String
        let quote: String
        let description: String
        let captured: Entry?
        if let photo = albumPhoto {
            return Postcard.png(world:snapshot,scene:scene,center:previewCamera,quote:photo.note)
        } else if section == .legends, let meeting = readingMeeting {
            title = meeting.key.title
            quote = meeting.words
            captured = meeting.entry
            description = "两段故事相逢时"
        } else if section == .legends {
            title = selectedTale.title
            quote = selectedTale.text(in:legendEra,changed:showingBranch)
            captured = previewStoryBranch ? nil : selectedChapter
            description = previewStoryBranch ? "另一种走向" : "苇湾故事集"
        } else if section == .journal, let entry = currentEntry {
            title = entry.title
            quote = entry.text
            captured = entry
            description = "苇湾编年史"
        } else { return nil }
        let archive = screening?.archive ?? world
        let witness = captured.map { archive.captured($0) ? archive.name(at:$0) : "时代复原" } ?? "故事插图"
        let text = description + "   /   " + witness
        return Postcard.png(world:snapshot,scene:scene,center:previewCamera,quote:quote,
                            heading:title,imprint:text,illustration:captured == nil)
    }

    func exportPostcard() {
        let memory = section == .journal || section == .legends
        let snapshot = memory ? (previewWorld ?? world) : world
        var quote = snapshot.journal.last?.text
        let save = NSSavePanel()
        save.allowedContentTypes = [.png]
        save.nameFieldStringValue = "苇湾-第\(snapshot.epoch)纪-\(snapshot.title).png"
        let x = memory ? previewCamera : camera
        var state = input
        state.stroke = []
        state.playback = nil
        state.launch = false
        var bird: Int?
        if section == .watch && !guiding && !followTrain {
            state.resident = selectedResident
            state.animal = selectedAnimal
            if let id = selectedResident, let p = FamilyAlbum(snapshot,household:id)?.pages.last {
                quote = p.note
                save.nameFieldStringValue = "苇湾-" + p.person.name + ".png"
            } else if let animal = selectedAnimal {
                quote = snapshot.flockDescription(animal)
                save.nameFieldStringValue = "苇湾-" + snapshot.name(of:animal) + ".png"
            } else if let index = selectedBird, let flight = self.bird(at:index) {
                bird = index
                quote = flight.kind.mark
                save.nameFieldStringValue = "苇湾-" + flight.kind.rawValue + ".png"
            }
        }
        let art: Data?
        if let signal = world.listening {
            save.nameFieldStringValue = "余灯-" + signal.region.locality + "-" + signal.title + ".png"
            art = Postcard.png(world:world,scene:input,center:0.5,quote:signal.detail,receiver:relayScreen.focus)
        } else if comparing, let entry = currentEntry, section == .journal {
            save.nameFieldStringValue = "苇湾-" + world.name(at:entry) + "的今昔.png"
            art = comparisonPostcard()
        } else if let item = cabinetItem {
            save.nameFieldStringValue = "苇湾-旧物图录-" + item.name + ".png"
            art = keepsakePostcard(item)
        } else if let screening,screening.page == nil {
            let town = screening.archive
            art = Postcard.png(world:town,scene:memoryFrame()?.1 ?? input,center:x,
                               quote:town.journal.last?.text ?? "河面漂来一盏灯。")
        } else if memory {
            if let photo = albumPhoto { save.nameFieldStringValue = "苇湾-" + photo.person.name + "的手艺簿.png" }
            else if let readingMeeting { save.nameFieldStringValue = "苇湾-" + readingMeeting.key.title + ".png" }
            art = memoryPostcard()
        } else {
            art = Postcard.png(world:snapshot,scene:state,center:x,quote:quote ?? "河面漂来一盏灯。",bird:bird)
        }
        guard let data = art else {
            caution = "无法绘制明信片。"
            return
        }
        guard save.runModal() == .OK, let url = save.url else { return }
        do { try data.write(to:url,options:.atomic) }
        catch { caution = error.localizedDescription }
    }
}
