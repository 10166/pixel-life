import Foundation
import Testing
@testable import WorldCore
@testable import PixelArt

private func reloadRadio(_ world: World) throws -> World {
    let encoder = PropertyListEncoder()
    encoder.outputFormat = .binary
    return try SaveStore.decode(encoder.encode(GameFile(world:world))).world
}

private func reach(_ phase: LastLight.Phase, in w: inout World) throws {
    for _ in 0..<2_200 {
        if w.listening?.phase == phase { return }
        w.step(crises:.frequent)
    }
    throw SaveFailure.invalid
}

@Suite("末日 · 余灯")
struct LastLightTests {
    @Test("复明后即便列车停在北门，两种结局的灯和船旗仍在前景",arguments:SafeHaven.allCases)
    func platform(_ ending: SafeHaven) throws {
        var w = World.nightPreview(seed:2046,homeland:.jiangnan,era:.orbital)
        try reach(.decision,in:&w)
        #expect(w.radio(.finish(ending)) == true)
        #expect(w.radio(.rebuild) == true)
        for _ in 0..<LastLight.restoreTicks { w.step() }
        let loaded = try reloadRadio(w)
        #expect(loaded.nightMemory?.ending == ending)
        var strip = Strip()
        for width in [320,1_248,2_644] {
            let view = Viewport(artWidth:width,sky:0)
            let x = Corridor(width:view.width).center(World.stationTile)
            var scene = SceneInput(time:0,light:Light(hour:13))
            scene.reduced = true
            scene.weather = .clear
            scene.vehicle = World.center(World.stationTile)
            let picture = strip.paint(loaded,in:view,input:scene)
            if ending == .passage {
                #expect(picture.read(x-28,38) == 0xff000000 | Patina.white)
                #expect(picture.read(x-23,31) == 0xff000000 | Patina.white)
            } else {
                for u in [x-23,x+23] {
                    let flame = picture.read(u,25)
                    #expect(flame >> 16 & 255 > 240 && flame >> 8 & 255 > 180)
                }
            }
        }
    }

    @Test("不能单独开启，只有成熟城镇的湿站才会过载",arguments:Era.allCases)
    func manual(_ era: Era) throws {
        var w = World.showcase(era,seed:640,population:24)
        let original = w
        for order in [RadioOrder.answer,.depart(.tram),.pause,.speed,.automatic,.tune(155),.rebuild,.finish(.lights)] {
            #expect(w.radio(order) == false)
        }
        #expect(w == original)
        let station = World.stationTile
        w.perform(Cast(.bolt,tile:station))
        #expect(w.threat == nil)
        w.perform(Cast(.rain,tile:station))
        #expect(w.stationVulnerable == (era >= .electric))
        w.perform(Cast(.bolt,tile:station+1))
        #expect(w.threat == nil)
        w.perform(Cast(.bolt,tile:station))
        guard era >= .electric else {
            #expect(w.threat == nil && w.lastLight == nil)
            return
        }
        #expect(w.nightWarning && w.warningTicks == 125)
        #expect(w.threat?.induced == true && w.listening == nil)
        var defended = w
        defended.perform(Cast(.shield,tile:station))
        #expect(!defended.nightWarning)
        for _ in 0..<125 {
            w.step(crises:.peaceful)
            defended.step(crises:.peaceful)
        }
        #expect(defended.lastLight == nil && defended.crisisTrace?.consequence == .saved)
        let origin = try #require(w.listening?.origin)
        #expect(origin.names == origin.crew.map { w.people[$0].name })
        #expect(origin.day == w.day && origin.epoch == w.epoch && origin.tick == w.tick)
        #expect(w.people.count == original.people.count)
        #expect(w.radio(.answer) == true)
        #expect(w.radio(.depart(.tram)) == true)
        #expect(w.radio(.depart(.garden)) == false)
        for _ in 0..<15 { w.step() }
        #expect(w.radio(.pause) == true)
        let snapshot = w
        for _ in 0..<730 { w.step(commands:[Cast(.meteor,tile:13,held:2)],crises:.frequent) }
        w.perform(Cast(.bolt,tile:11))
        w.chooseHomeland(w.homeland == .pacific ? .jiangnan : .pacific)
        #expect(w.gatherAtHome() == nil)
        #expect(w == snapshot)
        #expect(w.offline(seconds:18_200) == 0)
        var file = GameFile(world:w)
        file.preferences.offline = true
        #expect(file.resume(at:file.savedAt.addingTimeInterval(5_400)) == 0)
        #expect(file.world == snapshot)
        w = try reloadRadio(w)
        #expect(w == snapshot)
        #expect(w.radio(.pause) == true)
        try reach(.searching,in:&w)
        #expect(w.listening?.position() == Double(Refuge.tram.position))
        #expect(w.tick == origin.tick + (w.listening?.elapsed ?? 0))
        #expect(w.tick > snapshot.tick && w.epoch == snapshot.epoch)
        #expect(w.weather == snapshot.weather && w.dice == snapshot.dice)
        #expect(w.people == snapshot.people && w.tiles == snapshot.tiles)
        #expect(w.economy == snapshot.economy && w.food == snapshot.food)
        #expect(w.flock == snapshot.flock && w.satellites == snapshot.satellites)
    }

    @Test("三种断电灾因进入同一座城的长夜，庇护、其他灾害和灭世不会触发")
    func event() throws {
        for kind in Calamity.allCases {
            for outcome in Consequence.allCases {
                var w = World.showcase(.orbital,seed:177)
                w.resolveCrisis(kind,at:14,result:outcome,cause:nil)
                let expected = [.blackout,.solar,.runawayAI].contains(kind) &&
                    outcome != .saved && outcome != .extinction
                #expect((w.listening != nil) == expected)
                #expect(try reloadRadio(w) == w)
                if expected {
                    #expect(w.listening?.cause == kind)
                    #expect(w.listening?.origin?.prior == .orbital)
                    let tick = w.tick
                    let damaged = w.era
                    for _ in 0..<2_075 { w.step() }
                    #expect(w.listening == nil && w.nightMemory?.ending == .lights)
                    #expect(w.tick == tick+2_075 && w.era == damaged)
                    #expect(w.tiles[World.stationTile].shield == World.ticksPerDay)
                    #expect(w.isConsistent)
                    if w.era >= .electric {
                        w.resolveCrisis(.blackout,at:14,result:.damage,cause:nil)
                        #expect(w.listening == nil)
                    }
                }
            }
        }
        var danger = World.showcase(.orbital,seed:79)
        for _ in 0..<1_529 { danger.step(crises:.frequent) }
        #expect(danger.nightWarning && danger.expectsCrisis && danger.listening == nil)
        danger.step(crises:.frequent)
        #expect(danger.listening?.cause == .runawayAI && danger.era == .electric)
        #expect(danger.beforeNight(danger.listening!).era == .orbital)
        #expect(danger.journal.last?.cause == danger.journal.dropLast().last?.id)
    }

    @Test("进入、途中、调频、返程、最后一度电和结局均可存取，三地都有两种结局",arguments:Homeland.allCases)
    func play(_ region: Homeland) throws {
        var w = World.nightPreview(seed:815,homeland:region)
        #expect(w.radio(.rebuild) == false)
        #expect(w.radio(.finish(.passage)) == false)
        #expect(w.radio(.tune(480)) == false)
        #expect(try reloadRadio(w) == w)
        try reach(.home,in:&w)
        #expect(w.radio(.automatic) == true)
        for _ in 0..<600 { w.step() }
        #expect(w.listening?.phase == .home)
        for site in [Refuge.garden,.relay,.tram] {
            #expect(w.radio(.depart(site)) == true)
            #expect(try reloadRadio(w) == w)
            var x = w.listening!.position()
            for _ in 0..<240 where w.listening?.phase == .outbound {
                w.step()
                let next = w.listening!.position()
                #expect(abs(next-x) <= 3.00001)
                x = next
            }
            let tuning = try #require(w.listening)
            #expect(tuning.phase == .searching)
            #expect(w.radio(.tune(tuning.frequency-36)) == true)
            for _ in 0..<3 { w.step() }
            #expect(w.listening?.tuned == 3)
            #expect(w.radio(.tune(tuning.frequency+37)) == true)
            #expect(w.listening?.tuned == 0)
            #expect(w.radio(.tune(Int.max)) == false)
            #expect(w.radio(.tune(tuning.frequency)) == true)
            for _ in 0..<3 { w.step() }
            w = try reloadRadio(w)
            w.step()
            #expect(w.listening?.phase == .escort)
            #expect(w.listening?.heard.last == site)
            #expect(w.listening?.position() == Double(site.position))
            #expect(try reloadRadio(w) == w)
            try reach(site == .tram ? .decision : .home,in:&w)
            #expect(w.listening?.rescued.last == site)
            #expect(w.radio(.depart(site)) == false)
        }
        #expect(w.listening?.atHome == 8)
        #expect(w.listening?.heard.count == 3)
        #expect(try reloadRadio(w) == w)
        for end in SafeHaven.allCases {
            var finished = w
            #expect(finished.radio(.finish(end)) == true)
            #expect(finished.radio(.finish(end)) == false)
            #expect(finished.listening?.ending == end)
            #expect(try reloadRadio(finished) == finished)
            let journal = finished.journal.filter { $0.radio != nil }
            #expect(journal.count == 5)
            let record = try #require(journal.last)
            #expect(record.title.contains(end.title))
            let supplies = finished.food
            let people = finished.people.count
            #expect(finished.radio(.rebuild) == true)
            #expect(finished.radio(.rebuild) == false)
            finished = try reloadRadio(finished)
            for _ in 0..<LastLight.restoreTicks { finished.step() }
            #expect(finished.listening == nil && finished.nightMemory?.ending == end)
            #expect(finished.people.count == people)
            #expect(finished.food == supplies+(end == .passage ? people+6 : 0))
            #expect(finished.tiles[World.stationTile].shield == (end == .lights ? 450 : 0))
            let origin = try #require(finished.nightMemory?.origin)
            #expect(origin.crew.allSatisfy { finished.people[$0].job == .repair })
            #expect(finished.journal.last?.cause == record.id)
            finished.chooseHomeland(region == .pacific ? .jiangnan : .pacific)
            for entry in journal {
                #expect(finished.recalling(entry).listening == entry.radio)
                #expect(finished.recalling(entry).listening?.region == region)
                let scene = try #require(entry.radio)
                let untouched = finished
                for width in [360,2_644,7_000] {
                    var replay = Retelling(entry,in:finished,width:width)
                    let aim = LastLight.bank(scene.position())
                    #expect(abs(replay.center-aim) < 1e-7)
                    let later = replay.frame(at:22,in:finished,width:width)
                    let at = try #require(later.0.listening)
                    #expect(abs(LastLight.bank(at.position())-aim)*Double(width) < 80)
                    #expect(!later.1.showSun && !later.1.showMoon)
                    let start = replay.frame(at:0,in:finished,width:width)
                    #expect(start.0.listening == scene)
                }
                #expect(finished == untouched)
            }
            finished.memories.removeAll()
            #expect(finished.recalling(record).listening?.ending == end)
            #expect(finished.radio(.answer) == false)
            #expect(finished.radio(.rebuild) == false)
            #expect(finished.recalling(record).listening?.ending == end)
            #expect(try reloadRadio(finished) == finished)
        }
    }

    @Test("未调频也能找到所有人，快走不会缩短收听留言的 35 秒")
    func clock() throws {
        var w = World.nightPreview(seed:79)
        #expect(w.radio(.answer) == true)
        #expect(w.radio(.speed) == true)
        var driver = Driver()
        for _ in 0..<60 where w.listening?.phase != .searching {
            driver.advance(&w,elapsed:0.5,pace:.tour,momentary:.ninetySix)
        }
        #expect(w.listening?.phase == .searching)
        #expect(w.listening?.age == 0)
        for _ in 0..<69 { driver.advance(&w,elapsed:0.5,pace:.tour,momentary:.ninetySix) }
        #expect(w.listening?.phase == .searching)
        driver.advance(&w,elapsed:0.5,pace:.tour,momentary:.ninetySix)
        #expect(w.listening?.phase == .escort)
        try reach(.decision,in:&w)
        #expect(w.listening?.atHome == 8)
        #expect(w.listening?.heard.isEmpty == true)
        let before = w.tick
        for _ in 0..<299 { w.step() }
        #expect(w.listening?.phase == .decision)
        w.step()
        #expect(w.listening?.ending == .lights)
        for _ in 0..<230 { w.step() }
        #expect(w.tick == before+530 && w.nightMemory?.ending == .lights)
        #expect(try reloadRadio(w) == w)
    }

    @Test("短片复述玩家的路线、错过的留言和清晨，无法提前导出",arguments:SafeHaven.allCases)
    func film(_ ending: SafeHaven) throws {
        var world = World.nightPreview(seed:3108,homeland:.pacific)
        let start = try #require(world.listening)
        #expect(LastLightFilm(start) == nil)
        world.radio(.answer)
        for site in [Refuge.relay,.tram,.garden] {
            #expect(world.radio(.depart(site)) == true)
            try reach(.searching,in:&world)
            if site != .tram, let dial = world.listening?.frequency { world.radio(.tune(dial)) }
            try reach(site == .garden ? .decision : .home,in:&world)
        }
        world.radio(.finish(ending))
        let record = try #require(world.listening)
        let film = try #require(LastLightFilm(record))
        #expect(film.sceneLengths.reduce(0,+) == 38*24)
        #expect(film.captions[2] == Refuge.relay.whisper)
        #expect(film.captions[3] == Refuge.relay.reply)
        #expect(film.captions[4] == Refuge.tram.whisper)
        #expect(!film.captions.contains(Refuge.tram.reply))
        #expect(film.captions[7] == Refuge.garden.reply)
        #expect(film.captions.last == ending.story)
        world.radio(.rebuild)
        for _ in 0..<30 { world.step() }
        #expect(film.captions.last == ending.story)
        #expect(world.listening?.ending == nil)
    }

    @Test("磁盘恢复后仍在同一条路上，回滚到灾前可以阻止长夜")
    func branch() throws {
        let folder = testFolder()
        defer { try? FileManager.default.removeItem(at:folder) }
        let disk = SaveStore(folder:folder)
        var source = World.showcase(.orbital,seed:79)
        for _ in 0..<1_529 { source.step(crises:.frequent) }
        let prior = GameFile(world:source)
        try disk.write(prior)
        source.step(crises:.frequent)
        try disk.write(GameFile(world:source),beforeCrisis:prior)
        source.radio(.answer)
        source.radio(.depart(.relay))
        for _ in 0..<19 { source.step() }
        try disk.write(GameFile(world:source))
        let a = try disk.read(.current)
        let b = try disk.read(.backup)
        #expect(a.world == source)
        #expect(b.world.listening?.phase == .incoming)
        #expect(b.world.dice == a.world.dice)
        #expect(b.world.tick+19 == a.world.tick)
        var resumed = try #require(try disk.restore())
        resumed.world.step()
        #expect(resumed.world.listening?.age == 20)
        #expect(resumed.world.radio(.pause) == true)
        try disk.write(resumed)
        #expect(try disk.read(.backup).world == source)
        #expect(try disk.restore()?.world == resumed.world)
        var rollback = try disk.rollback(from:resumed,slot:.beforeCrisis)
        rollback.world.step(crises:.frequent)
        #expect(rollback.world.listening == nil && rollback.world.era == .orbital)
        #expect(rollback.world.crisisTrace?.consequence == .saved)
    }

    @Test("损坏的指针、进度、站点或历史场景无法通过解码")
    func reject() throws {
        var w = World.nightPreview(seed:772)
        w.radio(.answer)
        w.radio(.depart(.garden))
        let good = try PropertyListEncoder().encode(GameFile(world:w))
        let state = try #require(PropertyListSerialization.propertyList(from:good,format:nil) as? [String:Any])
        let fields = try #require(state["world"] as? [String:Any])
        let scene = try #require(fields["lastLight"] as? [String:Any])
        let errors: [(String,Any)] = [
            ("age",10_000),("dial",-1),("elapsed",-1),("tuning",101),("previous",999_999),
            ("previous",0),("cause",Calamity.quake.rawValue),
            ("rescued",["天台菜园"]),("heard",["海岬电台"]),("phase","dawn"),("tuned",1)
        ]
        for (key,value) in errors {
            var file = state, current = fields, modified = scene
            modified[key] = value
            current["lastLight"] = modified
            file["world"] = current
            let data = try PropertyListSerialization.data(fromPropertyList:file,format:.binary,options:0)
            #expect(throws:(any Error).self) { _ = try SaveStore.decode(data) }
        }
        var journal = try #require(fields["journal"] as? [[String:Any]])
        var modified = scene, current = fields, file = state
        modified["dial"] = 9_000
        journal[journal.count-1]["radio"] = modified
        current["journal"] = journal
        file["world"] = current
        let data = try PropertyListSerialization.data(fromPropertyList:file,format:.binary,options:0)
        #expect(throws:(any Error).self) { _ = try SaveStore.decode(data) }
    }

    @Test("末日街道在窄 Dock 和宽 Dock 上都只占地面，三种地区、昼夜与减弱动态可重绘")
    func art() throws {
        var cinema = LastLightCinema()
        var strip = Strip()
        var pictures = Set<[Ink]>()
        for region in Homeland.allCases {
            var w = World.nightPreview(seed:101,homeland:region)
            w.radio(.answer)
            let place = try #require(w.listening)
            for width in [320,399,540,812,1_024,2_644,5_120] {
                let view = Viewport(artWidth:width,sky:28)
                let first = strip.paint(w,in:view,light:Light(hour:14),time:0)
                let move = strip.paint(w,in:view,light:Light(hour:14),time:0.7)
                #expect(first.pixels != move.pixels)
                #expect(move.pixels.prefix(width*28).allSatisfy { $0 == 0 })
                #expect(move.pixels.suffix(width).allSatisfy { $0 != 0 })
                var still = SceneInput(time:1.5)
                still.reduced = true
                still.groundOnly = true
                let layer = strip.paint(w,in:view,input:still)
                #expect(layer.height == 40 && layer.width == width)
                #expect(first.pixels.suffix(width*40).elementsEqual(layer.pixels))
            }
            let poster = cinema.frame(place,time:0)
            #expect(pictures.insert(poster.pixels).inserted)
            #expect(poster.pixels.allSatisfy({ $0 != 0 }))
            #expect(cinema.frame(place,time:1).pixels != poster.pixels)
            #expect(cinema.frame(place,time:2,reduced:true).pixels == cinema.frame(place,time:7,reduced:true).pixels)
            try reach(.decision,in:&w)
            var dawns = Set<[Ink]>()
            for end in SafeHaven.allCases {
                var fork = w
                fork.radio(.finish(end))
                let sun = cinema.frame(try #require(fork.listening),time:0)
                #expect(dawns.insert(sun.pixels).inserted)
                #expect(sun.pixels != poster.pixels)
            }
        }
        #expect(Score.radio(reply:true) != Score.radio(reply:false))
    }
}

extension LastLightTests {
    @Test("1.2 的中途搜救只在下一次真实停电时接续，原档逐字节保留",arguments:[true,false])
    func legacyRoute(_ wasConnected: Bool) throws {
        let folder = testFolder()
        defer { try? FileManager.default.removeItem(at:folder) }
        let store = SaveStore(folder:folder)
        var old = World.showcase(.electric,seed:618,homeland:.pacific)
        old.lastLight = LastLight(region:.jiangnan,caller:"旧报务员",cause:nil,tuning:61)
        #expect(old.radio(.answer) && old.radio(.depart(.relay)))
        try reach(.searching,in:&old)
        let target = try #require(old.listening?.frequency)
        #expect(old.radio(.tune(target)) == true)
        old.step()
        old.step()
        let raw = try PropertyListEncoder().encode(GameFile(world:old))
        var file = try #require(PropertyListSerialization.propertyList(from:raw,format:nil) as? [String:Any])
        var fields = try #require(file["world"] as? [String:Any])
        var scene = try #require(fields["lastLight"] as? [String:Any])
        scene["connected"] = wasConnected
        fields["lastLight"] = scene
        file["world"] = fields
        file["version"] = 2
        let legacy = try PropertyListSerialization.data(fromPropertyList:file,format:.binary,options:0)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        try legacy.write(to:store.url(.current))
        var loaded = try store.read(.current)
        #expect(loaded.version == 3 && loaded.world.listening == nil && loaded.world.tick == old.tick)
        #expect(loaded.world.interruptedSearch?.tuned == 2)
        try store.write(loaded)
        let copy = try Data(contentsOf:folder.appendingPathComponent("Archive-v2/bay.plist"))
        #expect(copy == legacy)
        loaded = try store.read(.current)
        var w = loaded.world
        #expect(w.radio(.answer) == false)
        w.perform(Cast(.rain,tile:World.stationTile))
        w.perform(Cast(.bolt,tile:World.stationTile))
        for _ in 0..<125 { w.step(crises:.peaceful) }
        #expect(w.listening?.phase == .incoming)
        let start = w.tick
        if wasConnected { w.radio(.answer) }
        else { for _ in 0..<45 { w.step() } }
        #expect(w.listening?.phase == .searching && w.listening?.tuned == 2)
        #expect(w.listening?.frequency == target && w.listening?.region == .pacific)
        #expect(w.interruptedSearch == nil)
        w = try reloadRadio(w)
        w.step()
        w.step()
        #expect(w.listening?.phase == .escort && w.listening?.heard == [.relay])
        #expect(w.tick == start+(wasConnected ? 2 : 47))
        #expect(try reloadRadio(w) == w)
    }

    @Test("同一座车站在灾前、停电、复明后保持坐标，三种真实灾因都有自己的画面")
    func streets() throws {
        let profile: [(UInt64,Calamity)] = [(5,.runawayAI),(8,.blackout),(15,.solar)]
        let view = Viewport(artWidth:983,sky:23)
        var input = SceneInput(time:3.25,light:Light(hour:16))
        input.groundOnly = true
        var plates = Set<[Ink]>()
        for (seed,cause) in profile {
            var w = World.showcase(.orbital,seed:seed,homeland:.jiangnan)
            for _ in 0..<4_500 where !w.expectsCrisis { w.step(crises:.frequent) }
            var strip = Strip()
            let prior = strip.paint(w,in:view,input:input)
            let initial = w
            w.step(crises:.frequent)
            let signal = try #require(w.listening)
            #expect(signal.cause == cause && signal.region == initial.homeland && w.era == .electric)
            #expect(signal.origin?.stages == signal.origin?.crew.map { initial.people[$0].stage })
            #expect(LastLight.bank(Double(LastLight.shelter)) == World.center(World.stationTile))
            #expect(LastLight.bank(Double(Refuge.tram.position)) == World.center(World.fordTile))
            #expect(strip.paint(w,in:view,input:input).pixels == prior.pixels)
            for _ in 0..<22 { w.step() }
            let middle = strip.paint(w,in:view,input:input)
            #expect(middle.pixels != prior.pixels)
            for _ in 0..<23 { w.step() }
            let dark = strip.paint(w,in:view,input:input)
            #expect(dark.pixels != middle.pixels)
            let scene = try #require(w.listening)
            var camera = LastLightCinema()
            let near = camera.frame(scene,time:3.25,town:w)
            #expect(plates.insert(near.pixels).inserted)
            #expect(near.pixels.allSatisfy { $0 != 0 })
            try reach(.dawn,in:&w)
            w.radio(.rebuild)
            for _ in 0..<29 { w.step() }
            let morning = strip.paint(w,in:view,input:input)
            #expect(morning.pixels != prior.pixels && morning.pixels != dark.pixels)
            w.step()
            #expect(w.era == .electric && w.nightMemory?.ending == .lights)
            #expect(w.journal.last?.kind == .rescue && w.isConsistent)
        }
    }

    @Test("坏档不能把任意搜救插入不相关的河湾")
    func forgedOrigin() throws {
        let w = World.nightPreview(seed:8)
        let good = try PropertyListEncoder().encode(GameFile(world:w))
        let original = try #require(PropertyListSerialization.propertyList(from:good,format:nil) as? [String:Any])
        let fields = try #require(original["world"] as? [String:Any])
        let signal = try #require(fields["lastLight"] as? [String:Any])
        let origin = try #require(signal["origin"] as? [String:Any])
        let changes: [(String,Any)] = [
            ("tick",20),("crew",[0,0,1,2,3,4,5,6]),("names",Array(repeating:"陌生人",count:8)),
            ("stages",["居民"]),("fault",8),("epoch",999),("seed",99),("blocks",[-1,0]),
            ("recovered",90),("ground",[0,1,2,3])
        ]
        for (key,value) in changes {
            var page = original, town = fields, rescue = signal, facts = origin
            facts[key] = value
            rescue["origin"] = facts
            town["lastLight"] = rescue
            page["world"] = town
            let bad = try PropertyListSerialization.data(fromPropertyList:page,format:.binary,options:0)
            #expect(throws:SaveFailure.self) { _ = try SaveStore.decode(bad) }
        }
    }
}
