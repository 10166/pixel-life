import Foundation
import Testing
import WorldCore
import PixelArt

func testFolder() -> URL {
    URL(fileURLWithPath:#filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent(".build/Checks/"+UUID().uuidString)
}

@Suite("苇湾的三只钟")
struct ClockTests {
    @Test("日月相隔半圈，首尾经线相接", arguments:[0.0, 5.5, 6, 12, 17.5, 18, 23.999, 24])
    func horizon(_ hour: Double) {
        let light = Light(hour:hour)
        #expect(abs(abs(light.sun - light.moon) - 0.5) < 0.0001)
        #expect(abs(light.local(at:0) - light.local(at:1)) < 0.0001)
        #expect(light.daylight(at:light.sun) > 0.99)
        #expect(light.daylight(at:light.moon) < 0.01)
    }

    @Test("按显示帧分割时间不会改变结果")
    func frameRate() {
        var a = World(seed:31)
        var b = a
        var fast = Driver(), slow = Driver()
        for _ in 0..<750 { fast.advance(&a,elapsed:0.04,pace:.four) }
        for _ in 0..<150 { slow.advance(&b,elapsed:0.2,pace:.four) }
        #expect(a == b)
    }

    @Test("离线结算封顶，不因时钟回拨重复发放")
    func clockRollback() {
        var game = GameFile(world:World(seed:89),date:Date(timeIntervalSince1970:10_000))
        game.preferences.offline = true
        #expect(game.resume(at:Date(timeIntervalSince1970:20_000)) == 36_000)
        #expect(game.resume(at:Date(timeIntervalSince1970:18_000)) == 0)
        #expect(game.resume(at:Date(timeIntervalSince1970:20_000)) == 0)
    }
}

@Suite("文明与记忆")
struct LineageTests {
    @Test("雨水改变选址，两个开局都能安家")
    func routes() {
        var a = World(seed:1206)
        var b = a
        a.perform(Cast(.rain,tile:8))
        b.perform(Cast(.rain,tile:2))
        for _ in 0..<2_700 { a.step(); b.step() }
        #expect(a.route == .fields)
        #expect(b.route == .pasture)
        #expect(b.ribbon)
        #expect(a.era == .village && b.era == .village)
    }

    @Test("六章、卫星、蓄力阈值、重生与回放", arguments:[UInt64(0), 89, 1206])
    func cycle(_ seed: UInt64) {
        var world = World(seed:seed)
        for _ in 0..<215_000 where !world.hasLaunched { world.step() }
        #expect(world.hasLaunched)
        #expect(world.journal.filter { $0.story == 0 }.count == 6)
        let before = world
        for e in world.journal { _ = world.recalling(e) }
        #expect(world == before)
        world.perform(Cast(.meteor,tile:14,held:1.499))
        #expect(world.disaster == nil)
        world.perform(Cast(.meteor,tile:14,held:1.5))
        #expect(world.people.isEmpty)
        #expect(world.tiles.allSatisfy { $0.site == nil })
        for _ in 0..<Disaster.recovery { world.step() }
        #expect(world.isConsistent && world.epoch == 2)
        #expect(world.satellites == [1])
        #expect(world.people.contains { $0.child && $0.job == .observe })
    }

    @Test("同尺寸和同修改时间的文件也会逐字节核对，损坏的文件不会顶掉备份")
    func revalidateReplacement() throws {
        let folder = testFolder()
        defer { try? FileManager.default.removeItem(at:folder) }
        let store = SaveStore(folder:folder)
        let first = GameFile(world:World(seed:26))
        let second = GameFile(world:World(seed:27))
        let third = GameFile(world:World(seed:28))
        try store.write(first)
        try store.write(second)
        let path = store.url(.current)
        let date = try #require(FileManager.default.attributesOfItem(atPath:path.path)[.modificationDate] as? Date)
        var broken = try Data(contentsOf:path)
        broken[0] ^= 0xff
        try broken.write(to:path,options:.atomic)
        try FileManager.default.setAttributes([.modificationDate:date],ofItemAtPath:path.path)
        try store.write(third)
        #expect(try store.read(.backup) == first)
        #expect(try store.read(.current) == third)
        // An independent valid replacement must be archived, even with
        // the first writer retaining a different valid generation.
        try SaveStore(folder:folder).write(second)
        try store.write(first)
        #expect(try store.read(.backup) == second)
        #expect(try store.restore() == first)
    }

    @Test("损坏的主存档使用上一份有效快照")
    func fallback() throws {
        let folder = testFolder()
        let store = SaveStore(folder:folder)
        defer { try? FileManager.default.removeItem(at:folder) }
        let game = GameFile(world:World(seed:26))
        try store.write(game)
        try store.write(GameFile(world:World(seed:27)))
        try Data("broken".utf8).write(to:store.url(.current))
        let recovered = try store.restore()
        #expect(recovered == game)
    }
}

@Suite("像素地面")
struct CanvasTests {
    @Test("常规精灵不在天空留下像素", arguments:Era.allCases)
    func alpha(_ era: Era) {
        var renderer = Strip()
        let world = World.showcase(era)
        var input = SceneInput(time:2.6)
        input.showSun = false
        input.showMoon = false
        for h in [20,28,36] {
            let port = Viewport(width:1440,band:h)
            let frame = renderer.paint(world,in:port,input:input)
            #expect(frame.pixels.prefix(port.width*port.sky).allSatisfy { $0 == 0 })
        }
    }

    @Test("六个时代的建筑不能串代", arguments:Era.allCases)
    func identities(_ era: Era) {
        for route in [Route.fields,.pasture] {
            let world = World.showcase(era,route:route)
            let sites = world.tiles.compactMap { Structure.resolve($0,era:era,route:route) }
            #expect(!sites.isEmpty)
            #expect(sites.allSatisfy { $0.era == era })
        }
    }
}

@Suite("临时控制与独立进度")
struct PlayerControlTests {
    @Test("拖动城心时刻后恢复原来的昼夜模式", arguments:[SkyClock.demo,.solar,.desktop,.accelerated])
    func clockMode(_ mode: SkyClock) {
        var prefs = Preferences()
        prefs.clock = mode
        let time = Timetable(hour:10)
        prefs.preview(hour:22.5)
        prefs.preview(hour:6.5)
        #expect(prefs.fixedHour == 6.5 && prefs.clock == .still)
        #expect(time.light(prefs,desktopHour:17).hour == 6.5)
        prefs.continueCycle()
        #expect(prefs.clock == mode)
        let expected = mode == .desktop ? 17.0 : (mode == .solar ? 12.0 : 10.0)
        #expect(abs(time.light(prefs,desktopHour:17,solarHour:12).hour-expected)<0.000001)
    }

    @Test("时间环暂停后没有欠下的进度，释放后恢复一倍速度")
    func dial() {
        var world = World(seed:916)
        var other = world
        var driver = Driver()
        let held = driver.advance(&world,elapsed:0.5,pace:.normal,momentary:MomentaryPace(drag:-20))
        #expect(held == 0 && driver.pending == 0 && world == other)
        let fast = driver.advance(&world,elapsed:0.5,pace:.normal,momentary:MomentaryPace(drag:87))
        #expect(fast == 240)
        for _ in 0..<fast { other.step() }
        #expect(world == other)
        let returned = driver.advance(&world,elapsed:0.2,pace:.normal)
        #expect(returned == 1 && world.tick == 241)
    }

    @Test("两个存档落下不同的雨，可以原样切回")
    func twoBays() throws {
        let path = testFolder()
        let library = BayLibrary(folder:path)
        defer { try? FileManager.default.removeItem(at:path) }
        let source = GameFile(world:World(seed:1206))
        var (catalog, second) = try library.switchTo(.fork(name:"另一条河"),index:BayIndex(),current:source)
        second.world.perform(Cast(.rain,tile:2))
        for _ in 0..<1900 { second.world.step() }
        let (first,home) = try library.switchTo(.resume(0),index:catalog,current:second)
        #expect(home.world == source.world)
        var sibling = home
        sibling.world.perform(Cast(.rain,tile:8))
        for _ in 0..<1900 { sibling.world.step() }
        #expect(sibling.world.route == .fields && second.world.route == .pasture)
        (catalog,second) = try library.switchTo(.resume(1),index:first,current:sibling)
        #expect(catalog.active == 1 && second.world.route == .pasture)
        #expect(try library.read() == catalog)
    }

    @Test("孩子成长，旧影保留原来的名字，河岸一直存在")
    func ages() {
        var w = World(seed:43)
        let first = w.journal[0]
        let child = w.people[5]
        let flora = w.riverbank
        for _ in 0..<202*World.ticksPerDay { w.step() }
        #expect(w.people[5].generation >= 2)
        #expect(w.people[5].family?.mentor == child.name)
        #expect(w.recalling(first).people[5] == child)
        #expect(w.riverbank == flora)
    }
}
@Suite("河湾近景与记忆")
struct VisitTests {
    @Test("选中庇护范围的中心，重生时才寻回旧物")
    func relic() throws {
        var world = World(seed:1206)
        let story = world.localLegend
        world.perform(Cast(.shield,tile:3))
        world.perform(Cast(.meteor,tile:16,held:1.5))
        #expect(world.collection.isEmpty)
        #expect(world.relic?.tile == 3)
        for _ in 0..<600 { world.step() }
        let find = try #require(world.collection.first)
        #expect(find.id.tale?.id == story)
        #expect(world.chapter(of:find.id)?.epoch == 1)
        let decoded = try SaveStore.decode(PropertyListEncoder().encode(GameFile(world:world)))
        #expect(decoded.world == world)
        #expect(decoded.world.find(find.id) == find)
    }

    @Test("窄屏里可以跟到最后一只羊",arguments:[445,1600,2880,5120])
    func pasture(_ width: Int) throws {
        var w = World(seed:1206)
        w.perform(Cast(.rain,tile:2))
        for _ in 0..<16000 { w.step() }
        let dog = try #require(w.dog)
        #expect(dog.broughtHome > 0)
        let subjects: [PastureAnimal] = [.dog] + w.flock.indices.map { .sheep($0) }
        for animal in subjects {
            let layout = StreetLayout(w,width:width,animal:animal)
            let u = try #require(layout.position(of:animal))
            #expect(layout.animals.contains(animal))
            #expect(layout.nearestAnimal(to:Double(u)/Double(width)) == animal)
        }
    }

    @Test("裁切近景与完整渲染逐像素一致",arguments:Era.allCases)
    func camera(_ era: Era) {
        let current = World.showcase(era)
        var input = SceneInput(time:10.6,light:Light(hour:18))
        input.weather = .snow
        input.closeUp = true
        let view = Viewport(artWidth:2880,sky:14)
        var renderer = Strip()
        let full = renderer.paint(current,in:view,input:input)
        var widths = Set<Int>()
        for center in [0.0,0.074,0.54,0.605,0.811,1.0] {
            let lens = LensProjection(width:view.width,points:854,center:center,zoom:3)
            let actual = renderer.paintLens(current,in:view,input:input,camera:lens)
            widths.insert(actual.width)
            let required = full.slice(lens.columns)
            let exact = actual.pixels == required.pixels
            #expect(exact)
        }
        #expect(widths.count == 1)
    }

    @Test("自动取景等到站台交接后才离开",arguments:[Era.steam,.electric,.orbital])
    func station(_ era: Era) throws {
        let rail = try #require(Rail(era:era))
        let w = World.showcase(era)
        let frozen = w
        var tour = RiverTour()
        var sawStop = false
        for i in 0...650 {
            let t = Double(i)/10
            var input = SceneInput(time:t)
            input.trainTime = t
            tour.observe(w,input)
            if t >= rail.stationArrival && t < rail.stationArrival+rail.dwell {
                #expect(tour.shot?.subject == .station)
                sawStop = true
            }
        }
        #expect(sawStop)
        #expect(w == frozen)
    }

    @Test("增强轮廓保留镂空和透明背景")
    func outline() {
        var shape = Raster(width:27,height:15)
        shape.box(5,2,17,7,0x75ab98,0x264348)
        shape.rect(3,4,4,3,0xbdb72a)
        let output = shape.emphasized(width:27,height:15)
        #expect(shape.pixels != output.pixels)
        let preserved = shape.pixels.map { $0 == 0 } == output.pixels.map { $0 == 0 }
        #expect(preserved)
    }
}

@Suite("地方生活与安全恢复")
struct TownTests {
    @Test("互市靠第二次选择，存取档后仍按六日开市", arguments:[2,8])
    func exchange(_ first: Int) throws {
        var world = World(seed:1206)
        world.perform(Cast(.rain,tile:first))
        while world.era == .camp && world.day < 20 { world.step() }
        let site = try #require(world.marketSite)
        #expect(site == (first == 2 ? 9 : 2))
        #expect(world.economy.market == nil)
        world.perform(Cast(.rain,tile:site))
        let invitation = try #require(world.economy.market)
        #expect(!invitation.open)
        let bytes = try PropertyListEncoder().encode(GameFile(world:world))
        world = try SaveStore.decode(bytes).world
        while world.economy.market?.open == false && world.day < 35 { world.step(override:.clear) }
        let market = try #require(world.economy.market)
        let day = try #require(market.openDay)
        #expect(market.trading(on:day))
        #expect(market.untilTrade(day:day+2) == 4)
        #expect(world.journal.first(where:{ $0.id == market.opening })?.cause == invitation.rain)
        #expect(world.route == (first == 2 ? Route.pasture : .fields))
    }

    @Test("地名和节庆都从三次造访开始",arguments:Spell.allCases)
    func localMemory(_ spell: Spell) throws {
        let site = 10
        var world = World(seed:1206)
        for _ in 0..<2 { world.perform(Cast(spell,tile:site)) }
        #expect(world.naming(of:site) == nil)
        world.perform(Cast(spell,tile:site))
        let entry = try #require(world.naming(of:site))
        #expect(entry.text.contains(spell.custom.festival))
        #expect(entry.ceremony == .custom)
        let date = try #require(world.daysToFestival(at:site))
        #expect((0..<96).contains(date))
        let seen = world.recalling(entry)
        #expect(seen.tiles[site].custom == spell.custom)
        #expect(world.disaster == nil)
    }

    @Test("乐手有真实名字，停歌后散场，静音不影响模拟",arguments:Era.allCases)
    func player(_ era: Era) throws {
        let village = World.showcase(era,population:20)
        let original = village
        var music = StreetMusic()
        var performance: Concert?
        for n in 0...45 {
            performance = music.advance(village,seconds:0.06667,energy:n%9 == 0 ? 0.7 : 0,allowed:true)
        }
        let live = try #require(performance)
        #expect(live.progress == 1)
        #expect(live.dancers.count == 2)
        let street = StreetLayout(village,width:933,music:live)
        let x = Double(street.people[live.player])/933
        #expect(street.nearest(to:x) == live.player)
        #expect(!village.people[live.player].name.isEmpty)
        var reduced = music
        #expect(reduced.advance(village,seconds:0.12,energy:0.95,allowed:false) == nil)
        for _ in 0..<90 { performance = music.advance(village,seconds:0.06,energy:0,allowed:true) }
        #expect(performance == nil)
        #expect(village == original)
    }

    @Test("灾前状态与当前设置一起提交，保留回档前的备份")
    func restore() throws {
        let folder = testFolder()
        let store = SaveStore(folder:folder)
        defer { try? FileManager.default.removeItem(at:folder) }
        let start = World(seed:33)
        let point = GameFile(world:start,date:Date(timeIntervalSince1970:1200))
        try store.write(point,as:.beforeImpact)
        var live = point
        live.world.perform(Cast(.meteor,tile:12,held:1.5))
        live.savedAt = Date(timeIntervalSince1970:5000)
        live.preferences.band = 36
        live.preferences.offline = true
        try store.write(live)
        let restored = try store.rollback(from:live)
        #expect(restored.world == start)
        #expect(restored.savedAt == live.savedAt)
        #expect(restored.preferences == live.preferences)
        let latest = try store.restore()
        let fallback = try store.read(.backup)
        #expect(latest == restored)
        #expect(fallback == live)
        let different = GameFile(world:World(seed:34))
        #expect(throws:SaveFailure.self) { try store.rollback(from:different) }
        #expect(try store.restore() == restored)
    }
}

@Suite("苇湾的放映机")
struct RiverScreeningTests {
    @Test("自发定居不会被写成玩家施雨的结果")
    func testimony() {
        var town = World(seed:1206)
        #expect(RiverStory(.stars,in:town).pages.isEmpty)
        #expect(RiverStory(.lightning,in:town).pages.isEmpty)
        for _ in 0..<World.ticksPerDay*6 { town.step(override:.rain) }
        let story = RiverStory(.rain,in:town)
        #expect(story.note.contains("没有记下"))
        #expect(story.pages.allSatisfy { $0.entry.cast == nil })
        #expect(story.pages.contains { $0.entry.kind == .route })
    }

    @Test("同样的初始地形，两场雨的主角、日期和分支各自保留",arguments:[2,8])
    func branches(_ tile: Int) throws {
        var town = World(seed:1206)
        town.perform(Cast(.rain,tile:tile))
        for _ in 0..<World.ticksPerDay*7 { town.step() }
        let story = RiverStory(.rain,in:town)
        let route = try #require(story.pages.first { $0.entry.kind == .route })
        let rain = try #require(story.pages.first { $0.id == route.entry.cause })
        #expect(route.entry.route == (tile == 2 ? Route.pasture : Route.fields))
        #expect(rain.entry.tile == tile)
        #expect(rain.entry.day == 1)
        #expect(story.note.contains(town.name(at:rain.entry)))
        #expect(rain.entry.ceremony == (tile == 2 ? Ceremony.ribbon : nil))
        let time = Int((24*story.duration).rounded())
        let film = RiverFilm(story,archive:town)
        #expect(film.sceneLengths.reduce(0,+) == time)
        #expect(film.pcm().count == time*FilmEncoder.samplesPerFrame)
    }

    @Test("即使旧影已经散失，各档屏宽下旧星和孩子也要同框")
    func lostPhotograph() throws {
        var town = World.showcase(.orbital)
        while !town.hasLaunched && town.day < 440 { town.step() }
        #expect(town.hasLaunched)
        town.perform(Cast(.meteor,tile:12,held:1.5))
        for _ in 0..<Disaster.recovery { town.step() }
        let encoded = try PropertyListEncoder().encode(town)
        var raw = try #require(PropertyListSerialization.propertyList(from:encoded,format:nil) as? [String:Any])
        raw["memories"] = [Any]()
        let archive = try PropertyListSerialization.data(fromPropertyList:raw,format:.binary,options:0)
        let old = try PropertyListDecoder().decode(World.self,from:archive)
        let event = try #require(old.journal.last { $0.ceremony == .firstStar })
        #expect(!old.captured(event))
        for world in [town,old] {
            for width in [445,710,1440,2880,5120,7680] {
                var frame = Retelling(event,in:world,width:width)
                let (state,scene) = frame.frame(at:3.21,in:world,width:width)
                let street = StreetLayout(state,width:width,ceremony:scene.ceremony)
                let child = try #require(street.actor)
                #expect(state.people[child].child)
                #expect(state.economy.campTile == event.tile)
                #expect(state.tiles[event.tile].site == .home)
                let view = Viewport(artWidth:width,sky:19)
                let eye = LensProjection(width:width,points:534,center:frame.center,zoom:3)
                let actor = street.people[child]
                #expect(eye.columns.contains(actor))
                #expect(eye.columns.contains(actor+29))
                var brush = Strip()
                let full = brush.paint(state,in:view,input:scene)
                let crop = brush.paintLens(state,in:view,input:scene,camera:eye)
                #expect(crop.pixels == full.slice(eye.columns).pixels)
                let satellite = (actor+9...actor+29).reduce(0) { total,x in
                    total + (32...38).filter { full.read(x,$0) != 0 }.count
                }
                #expect(satellite >= 34)
                let hand = (actor-4...actor+6).reduce(0) { total,x in
                    total + (7...15).filter { full.read(x,$0) != 0 }.count
                }
                #expect(hand >= 25)
            }
        }
    }
}

@Suite("少一拍的歌")
struct EchoTests {
    @Test("每一毫秒的按下判定和灯光一致，每轮只有一次机会")
    func timing() {
        for ms in 0...8050 {
            var song = ValleySong()
            let t = Double(ms)/1000
            let bar = song.cue(at:t).bar
            let acceptable = abs(ms-(2550+bar*2400)) <= 265
            #expect(song.cue(at:t).accepting == acceptable)
            let accepted = song.tap(at:t)
            #expect(accepted == acceptable)
            #expect(!song.cue(at:t).accepting)
            #expect(song.count == (accepted ? 1 : 0))
            if (750..<7950).contains(ms) {
                let repeatHit = song.tap(at:ValleySong.fourth(bar))
                #expect(!repeatHit)
            }
        }
        var song = ValleySong()
        for invalid in [Double.nan,.infinity,-.infinity,1e300,-30,0.03,8.0] {
            let attempted = song.tap(at:invalid)
            #expect(!attempted)
        }
        #expect(song.attempts == 0)
    }

    @Test("七种回声都能在原拍重现，回放不会再记一笔",arguments:Array(UInt8(1)...UInt8(7)))
    func echo(_ mask: UInt8) throws {
        var world = World(seed:1206)
        var song = ValleySong()
        for bar in 0..<3 where mask & (1 << bar) != 0 { song.tap(at:ValleySong.fourth(bar)+0.18) }
        let before = world
        let heard = world.answer(song)
        #expect(heard)
        #expect(world.people == before.people)
        #expect(world.food == before.food)
        #expect(world.isConsistent)
        let data = try PropertyListEncoder().encode(world)
        let archive = try PropertyListDecoder().decode(World.self,from:data)
        #expect(archive == world)
        let event = try #require(archive.journal.last)
        #expect(event.song == mask)
        #expect(archive.captured(event))
        var film = Retelling(event,in:archive,width:1440)
        for bar in [2,0,1,2] {
            let t = ValleySong.fourth(bar)+0.01
            let scene = film.frame(at:t,in:archive,width:1440).1
            let expected = mask & (1 << bar) != 0
            #expect(scene.chorus == expected)
            #expect((scene.beat > 0.9) == expected)
            #expect(scene.music?.tile == ValleySong.tile)
            #expect(film.frame(at:t,in:archive,width:1440,reduced:true).1.music == nil)
        }
        let repeated = world.answer(song)
        #expect(!repeated)
        #expect(world == archive)
    }

    @Test("接拍改变传说，落雷不再误触发，遗物保留到下一纪")
    func origin() throws {
        var world = try #require((0..<200).lazy.map { World(seed:UInt64($0)) }.first { $0.localLegend == 9 })
        let clean = try PropertyListEncoder().encode(world)
        let previous = try PropertyListDecoder().decode(World.self,from:clean)
        #expect(previous.economy.chorus == nil)
        world.perform(Cast(.bolt,tile:19))
        #expect(!world.alternateLegend)
        var song = ValleySong()
        let silent = world.answer(song)
        #expect(!silent)
        for bar in 0..<3 {
            song.tap(at:ValleySong.fourth(bar))
            let improved = world.answer(song)
            #expect(improved)
            #expect(world.alternateLegend)
        }
        #expect(world.journal.filter { $0.song != nil }.count == 3)
        world.perform(Cast(.meteor,tile:12,held:1.5))
        let ruin = world.answer(song)
        #expect(!ruin)
        for _ in 0..<Disaster.recovery { world.step() }
        #expect(world.epoch == 2)
        #expect(world.economy.chorus == nil)
        #expect(world.relic?.story == 9)
        #expect(world.isConsistent)
    }
}
